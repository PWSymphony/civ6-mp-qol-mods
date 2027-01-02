-- ===========================================================================
--  MP_QoL_Pack: Multiplayer Quick Remap (Host-Only Streamlined Edition)
--
--  Two-phase MP-safe remap protocol (inspired by MPH):
--    Phase 1 (Host): Update Map & Game RNG seeds, write one-shot pending flag
--            to GameConfiguration, broadcast config, pause (optional), and
--            call Network.RestartGame() locally on the host.
--    Phase 2 (Host post-load -> Clients): Once the host finishes loading Turn 1
--            of the new map, clear the pending flag, broadcast config, and send
--            a hidden chat command (.mppack_remap_snap). Clients validate the
--            sender is the host and call Network.RequestSnapshot() to pull the
--            new Turn 1 map without leaving the multiplayer room.
--
--  Zero idle polling, zero GameplayScript, zero Game.GetRandNum calls.
-- ===========================================================================

local CONFIG_REMAP_PENDING_KEY = "MPPACK_HOST_REMAP_PENDING";
local CMD_REQUEST_SNAPSHOT     = ".mppack_remap_snap";
local CHAT_TARGET_ALL          = (ChatTargetTypes and ChatTargetTypes.CHATTARGET_ALL) or -2;
local NO_PLAYER_TARGET         = -1;
local SNAPSHOT_COOLDOWN_SEC    = 3.0;
local INT32_MIN                = -2147483648;
local INT32_MAX                = 2147483647;

local m_PendingSnapshotBroadcast = false;
local m_LoadEventsRegistered     = false;
local m_SnapDelayToken           = 0;
local m_SnapFallbackToken        = 0;
local m_LastSnapshotRequestTime  = nil;
local m_SaltCounter              = 0;
local OnHostLoadReady;

-- Civ 6 Lua sandbox omits standard `os`; prefer Automation.GetTime() when available.
local function GetMonotonicTime()
    if Automation ~= nil and Automation.GetTime ~= nil then
        local t = Automation.GetTime();
        if type(t) == "number" then
            return t;
        end
    end
    if os ~= nil and os.clock ~= nil then
        local c = os.clock();
        if type(c) == "number" then
            return c;
        end
    end
    return nil;
end

-- ===========================================================================
--  Environment & Permission Checks
-- ===========================================================================
local function IsNetworkMultiplayerSession()
    if GameConfiguration == nil or Network == nil then
        return false;
    end
    if not GameConfiguration.IsNetworkMultiplayer() then
        return false;
    end
    if GameConfiguration.IsPlayByCloud and GameConfiguration.IsPlayByCloud() then
        return false;
    end
    if WorldBuilder and WorldBuilder:IsActive() then
        return false;
    end
    if Automation and Automation.IsActive() then
        return false;
    end
    return true;
end

local function IsLocalPlayerHost()
    if not IsNetworkMultiplayerSession() then
        return false;
    end
    local localID = Network.GetLocalPlayerID();
    local hostID  = Network.GetGameHostPlayerID();
    return localID ~= nil and hostID ~= nil and localID >= 0 and localID == hostID;
end

-- ===========================================================================
--  Seed Parsing & Pure-Lua Random Generation (Never touches Game.GetRandNum)
-- ===========================================================================
local function ParseOptionalSeed(rawText)
    if rawText == nil then
        return nil, true;
    end
    local trimmed = tostring(rawText):match("^%s*(.-)%s*$");
    if trimmed == nil or trimmed == "" then
        return nil, true;
    end
    if not trimmed:match("^%-?%d+$") then
        return nil, false;
    end
    local num = tonumber(trimmed);
    if num == nil or num < INT32_MIN or num > INT32_MAX then
        return nil, false;
    end
    return math.floor(num), true;
end

local function GenerateFreshSeed(oldSeed, avoidSeed, salt)
    m_SaltCounter = m_SaltCounter + 1;
    local oldNum   = tonumber(oldSeed) or 0;
    local avoidNum = tonumber(avoidSeed) or 0;

    local mono = GetMonotonicTime();
    local monoMicro = mono and math.floor(mono * 1000000) or 0;
    local wallTime  = (os and os.time and os.time()) or 0;
    local turn      = (Game and Game.GetCurrentGameTurn and Game.GetCurrentGameTurn()) or 0;
    local cursorId  = (UI and UI.GetCursorPlotID and UI.GetCursorPlotID()) or 0;
    local plotCount = (Map and Map.GetPlotCount and Map.GetPlotCount()) or 0;

    local entropy = (monoMicro % 1000000007) * 1664525
                  + (wallTime % 1000000007) * 1013904223
                  + ((salt or 1) + m_SaltCounter * 31 + turn * 131 + math.abs(cursorId) * 17 + plotCount) * 2654435761
                  + math.abs(oldNum);
    local candidate = math.floor(math.abs(entropy) % (INT32_MAX - 1)) + 1;

    if math and math.randomseed and math.random then
        math.randomseed(candidate);
        math.random();
        math.random();
        candidate = math.random(1, INT32_MAX - 1);
    end

    local guard = 0;
    while (candidate == oldNum or candidate == avoidNum or candidate == 0) and guard < 10 do
        candidate = ((candidate + 104729 + (salt or 1) * 7919) % (INT32_MAX - 1)) + 1;
        guard = guard + 1;
    end
    return math.floor(candidate);
end

-- ===========================================================================
--  Tokenized One-Shot Timers (Zero Polling)
-- ===========================================================================
local function CancelSnapDelayTimer()
    m_SnapDelayToken = m_SnapDelayToken + 1;
    if Controls.SnapDelayTimer ~= nil then
        Controls.SnapDelayTimer:Stop();
        Controls.SnapDelayTimer:ClearEndCallback();
    end
end

local function StartSnapDelayTimer(callback)
    CancelSnapDelayTimer();
    if Controls.SnapDelayTimer == nil then
        if callback ~= nil then
            callback();
        end
        return;
    end
    local token = m_SnapDelayToken;
    Controls.SnapDelayTimer:SetHide(false);
    Controls.SnapDelayTimer:SetToBeginning();
    Controls.SnapDelayTimer:RegisterEndCallback(function()
        if token ~= m_SnapDelayToken then
            return;
        end
        m_SnapDelayToken = m_SnapDelayToken + 1;
        Controls.SnapDelayTimer:ClearEndCallback();
        if callback ~= nil then
            callback();
        end
    end);
    Controls.SnapDelayTimer:Play();
end

local function CancelSnapFallbackTimer()
    m_SnapFallbackToken = m_SnapFallbackToken + 1;
    if Controls.SnapFallbackTimer ~= nil then
        Controls.SnapFallbackTimer:Stop();
        Controls.SnapFallbackTimer:ClearEndCallback();
    end
end

local function StartSnapFallbackTimer(callback)
    CancelSnapFallbackTimer();
    if Controls.SnapFallbackTimer == nil then
        return;
    end
    local token = m_SnapFallbackToken;
    Controls.SnapFallbackTimer:SetHide(false);
    Controls.SnapFallbackTimer:SetToBeginning();
    Controls.SnapFallbackTimer:RegisterEndCallback(function()
        if token ~= m_SnapFallbackToken then
            return;
        end
        m_SnapFallbackToken = m_SnapFallbackToken + 1;
        Controls.SnapFallbackTimer:ClearEndCallback();
        if callback ~= nil then
            callback();
        end
    end);
    Controls.SnapFallbackTimer:Play();
end

-- ===========================================================================
--  Popup UI Management
-- ===========================================================================
local function HideError()
    if Controls.ErrorLabel ~= nil then
        Controls.ErrorLabel:SetText("");
        Controls.ErrorLabel:SetHide(true);
    end
end

local function ShowError(text)
    if Controls.ErrorLabel ~= nil then
        Controls.ErrorLabel:SetText(text);
        Controls.ErrorLabel:SetHide(false);
    end
    if Controls.ContentStack ~= nil then
        Controls.ContentStack:CalculateSize();
    end
    if Controls.RemapWindow ~= nil then
        Controls.RemapWindow:ReprocessAnchoring();
    end
end

local function ClosePopup()
    HideError();
    if Controls.PopupRoot ~= nil then
        Controls.PopupRoot:SetHide(true);
    end
end

local function OpenPopup()
    if not IsLocalPlayerHost() then
        return;
    end

    local curMapSeed  = (MapConfiguration and MapConfiguration.GetValue("RANDOM_SEED")) or 0;
    local curGameSeed = (GameConfiguration and GameConfiguration.GetValue("GAME_SYNC_RANDOM_SEED")) or 0;

    if Controls.CurrentSeedsLabel ~= nil then
        Controls.CurrentSeedsLabel:SetText(
            Locale.Lookup("LOC_MPPACK_REMAP_CURRENT_SEEDS", tostring(curMapSeed), tostring(curGameSeed))
        );
    end
    if Controls.MapSeedEdit ~= nil then
        Controls.MapSeedEdit:ClearString();
    end
    if Controls.GameSeedEdit ~= nil then
        Controls.GameSeedEdit:ClearString();
    end
    if Controls.PauseAfterRemapCheck ~= nil then
        Controls.PauseAfterRemapCheck:SetCheck(true);
    end
    HideError();

    if Controls.ContentStack ~= nil then
        Controls.ContentStack:CalculateSize();
    end
    if Controls.PopupRoot ~= nil then
        Controls.PopupRoot:SetHide(false);
    end
    if Controls.RemapWindow ~= nil then
        Controls.RemapWindow:ReprocessAnchoring();
    end
    UI.PlaySound("UI_Screen_Open");
end

-- ===========================================================================
--  Phase 1: Host Triggers Remap
-- ===========================================================================
local function ApplyPausePreferenceBeforeRestart(hostID, wantPause)
    if GameConfiguration == nil or PlayerConfigurations == nil then
        return;
    end
    if GameConfiguration.IsPaused() then
        local pausePlayerID = GameConfiguration.GetPausePlayer();
        if pausePlayerID ~= nil and pausePlayerID ~= hostID then
            local otherCfg = PlayerConfigurations[pausePlayerID];
            if otherCfg ~= nil then
                otherCfg:SetWantsPause(false);
                Network.BroadcastPlayerInfo(pausePlayerID);
            end
        end
    end
    local hostCfg = PlayerConfigurations[hostID];
    if hostCfg ~= nil then
        hostCfg:SetWantsPause(wantPause and true or false);
    end
    Network.BroadcastPlayerInfo();
end

local function OnConfirmRemap()
    if not IsLocalPlayerHost() then
        ClosePopup();
        return;
    end

    local mapText  = (Controls.MapSeedEdit and Controls.MapSeedEdit:GetText()) or "";
    local gameText = (Controls.GameSeedEdit and Controls.GameSeedEdit:GetText()) or "";

    local parsedMapSeed, mapOk   = ParseOptionalSeed(mapText);
    local parsedGameSeed, gameOk = ParseOptionalSeed(gameText);
    if not mapOk or not gameOk then
        UI.PlaySound("Play_Mouse_Click_Negative");
        ShowError(Locale.Lookup("LOC_MPPACK_REMAP_ERR_INVALID_SEED"));
        return;
    end

    local oldMapSeed  = MapConfiguration.GetValue("RANDOM_SEED");
    local oldGameSeed = GameConfiguration.GetValue("GAME_SYNC_RANDOM_SEED");

    local newMapSeed  = parsedMapSeed  or GenerateFreshSeed(oldMapSeed, 0, 17);
    local newGameSeed = parsedGameSeed or GenerateFreshSeed(oldGameSeed, newMapSeed, 53);

    local wantPause = true;
    if Controls.PauseAfterRemapCheck ~= nil then
        wantPause = Controls.PauseAfterRemapCheck:IsChecked();
    end

    local hostID = Network.GetGameHostPlayerID();
    ClosePopup();
    UI.PlaySound("Confirm_Bed_Positive");

    -- Inform all connected players before host begins local map regeneration
    Network.SendChat(Locale.Lookup("LOC_MPPACK_REMAP_CHAT_STARTING"), CHAT_TARGET_ALL, NO_PLAYER_TARGET);

    -- Write new seeds & cross-restart pending flag, then broadcast config
    MapConfiguration.SetValue("RANDOM_SEED", newMapSeed);
    GameConfiguration.SetValue("GAME_SYNC_RANDOM_SEED", newGameSeed);
    GameConfiguration.SetValue(CONFIG_REMAP_PENDING_KEY, "Y");
    Network.BroadcastGameConfig();

    -- Normalize pause state so Turn 1 starts paused while clients pull the snapshot
    ApplyPausePreferenceBeforeRestart(hostID, wantPause);

    print("MPPack Remap: Host restarting with MapSeed=" .. tostring(newMapSeed) .. ", GameSeed=" .. tostring(newGameSeed));
    Network.RestartGame();
end

local function OnCancelRemap()
    UI.PlaySound("UI_Screen_Close");
    ClosePopup();
end

-- ===========================================================================
--  Phase 2: Host Post-Load Broadcast & Client Snapshot Pull
-- ===========================================================================
local function UnregisterHostLoadEvents()
    if m_LoadEventsRegistered then
        m_LoadEventsRegistered = false;
        Events.LoadGameViewStateDone.Remove(OnHostLoadReady);
        Events.LoadScreenClose.Remove(OnHostLoadReady);
    end
end

local function BroadcastSnapshotToClients()
    if not m_PendingSnapshotBroadcast then
        return;
    end
    m_PendingSnapshotBroadcast = false;
    UnregisterHostLoadEvents();
    CancelSnapDelayTimer();
    CancelSnapFallbackTimer();

    if not IsLocalPlayerHost() then
        return;
    end

    -- Always clear the pending flag first so future loads/saves never re-trigger
    GameConfiguration.SetValue(CONFIG_REMAP_PENDING_KEY, "N");
    Network.BroadcastGameConfig();

    local curMapSeed  = (MapConfiguration and MapConfiguration.GetValue("RANDOM_SEED")) or 0;
    local curGameSeed = (GameConfiguration and GameConfiguration.GetValue("GAME_SYNC_RANDOM_SEED")) or 0;

    print("MPPack Remap: Host ready on Turn 1, broadcasting snapshot command to clients.");
    Network.SendChat(CMD_REQUEST_SNAPSHOT, CHAT_TARGET_ALL, NO_PLAYER_TARGET);
    Network.SendChat(
        Locale.Lookup("LOC_MPPACK_REMAP_CHAT_SYNCING", tostring(curMapSeed), tostring(curGameSeed)),
        CHAT_TARGET_ALL,
        NO_PLAYER_TARGET
    );
end

OnHostLoadReady = function()
    if not m_PendingSnapshotBroadcast then
        UnregisterHostLoadEvents();
        return;
    end
    UnregisterHostLoadEvents();
    CancelSnapFallbackTimer();
    StartSnapDelayTimer(BroadcastSnapshotToClients);
end

local function ArmPostRemapSnapshotBroadcast()
    m_PendingSnapshotBroadcast = true;
    if not m_LoadEventsRegistered then
        m_LoadEventsRegistered = true;
        Events.LoadGameViewStateDone.Add(OnHostLoadReady);
        Events.LoadScreenClose.Add(OnHostLoadReady);
    end
    -- Safety fallback in case load events already fired prior to context init
    StartSnapFallbackTimer(BroadcastSnapshotToClients);
end

local function OnMultiplayerChat(fromPlayer, toPlayer, text, eTargetType)
    if not IsNetworkMultiplayerSession() then
        return;
    end
    if type(text) ~= "string" then
        return;
    end
    if string.lower(text) ~= CMD_REQUEST_SNAPSHOT then
        return;
    end

    local hostID  = Network.GetGameHostPlayerID();
    local localID = Network.GetLocalPlayerID();
    if hostID == nil or localID == nil or localID < 0 then
        return;
    end
    -- Only accept the command from the genuine host, and only execute on non-host clients
    if fromPlayer ~= hostID or localID == hostID then
        return;
    end

    local now = GetMonotonicTime();
    if now ~= nil and m_LastSnapshotRequestTime ~= nil and (now - m_LastSnapshotRequestTime) < SNAPSHOT_COOLDOWN_SEC then
        return;
    end
    m_LastSnapshotRequestTime = now;

    print("MPPack Remap: Received host remap snapshot command; calling Network.RequestSnapshot().");
    Network.RequestSnapshot();
end

-- ===========================================================================
--  Input & Lifecycle Handlers
-- ===========================================================================
local function OnInputHandler(pInputStruct)
    if Controls.PopupRoot == nil or Controls.PopupRoot:IsHidden() then
        return false;
    end
    if pInputStruct:GetMessageType() == KeyEvents.KeyUp then
        local key = pInputStruct:GetKey();
        if key == Keys.VK_ESCAPE then
            OnCancelRemap();
            return true;
        end
    end
    return false;
end

local function OnLocalPlayerChanged()
    if Controls.PopupRoot ~= nil and not Controls.PopupRoot:IsHidden() then
        ClosePopup();
    end
end

local function OnShutdown()
    m_PendingSnapshotBroadcast = false;
    CancelSnapDelayTimer();
    CancelSnapFallbackTimer();
    UnregisterHostLoadEvents();

    Events.MultiplayerChat.Remove(OnMultiplayerChat);
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged);
    LuaEvents.MPPack_OpenRemapPopup.Remove(OpenPopup);

    if Controls.ConfirmRemapButton ~= nil then
        Controls.ConfirmRemapButton:ClearCallback(Mouse.eLClick);
        Controls.ConfirmRemapButton:ClearCallback(Mouse.eMouseEnter);
    end
    if Controls.CancelButton ~= nil then
        Controls.CancelButton:ClearCallback(Mouse.eLClick);
        Controls.CancelButton:ClearCallback(Mouse.eMouseEnter);
    end
    ClosePopup();
end

local function Initialize()
    ContextPtr:SetShutdown(OnShutdown);
    ContextPtr:SetInputHandler(OnInputHandler, true);
    ClosePopup();

    if Controls.ConfirmRemapButton ~= nil then
        Controls.ConfirmRemapButton:RegisterCallback(Mouse.eLClick, OnConfirmRemap);
        Controls.ConfirmRemapButton:RegisterCallback(Mouse.eMouseEnter, function() UI.PlaySound("Main_Menu_Mouse_Over"); end);
    end
    if Controls.CancelButton ~= nil then
        Controls.CancelButton:RegisterCallback(Mouse.eLClick, OnCancelRemap);
        Controls.CancelButton:RegisterCallback(Mouse.eMouseEnter, function() UI.PlaySound("Main_Menu_Mouse_Over"); end);
    end

    Events.MultiplayerChat.Add(OnMultiplayerChat);
    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged);
    LuaEvents.MPPack_OpenRemapPopup.Add(OpenPopup);

    -- Check if the host just finished restarting a multiplayer remap.
    -- Clear CONFIG_REMAP_PENDING_KEY immediately so AutoSave_0001 never bakes "Y",
    -- and skip saved games so reloading AutoSave_0001 cannot re-trigger a snapshot reload.
    if IsLocalPlayerHost() and GameConfiguration.GetValue(CONFIG_REMAP_PENDING_KEY) == "Y" then
        GameConfiguration.SetValue(CONFIG_REMAP_PENDING_KEY, "N");
        Network.BroadcastGameConfig();
        local isSavedGame = (GameConfiguration.IsSavedGame ~= nil and GameConfiguration.IsSavedGame());
        local startTurn = (GameConfiguration.GetStartTurn and GameConfiguration.GetStartTurn()) or 1;
        local curTurn   = (Game and Game.GetCurrentGameTurn and Game.GetCurrentGameTurn()) or startTurn;
        if not isSavedGame and curTurn <= startTurn then
            ArmPostRemapSnapshotBroadcast();
        else
            print("MPPack Remap: Cleared stale remap pending flag (saved=" .. tostring(isSavedGame) .. ", turn=" .. tostring(curTurn) .. ", startTurn=" .. tostring(startTurn) .. ").");
        end
    end
end

Initialize();
