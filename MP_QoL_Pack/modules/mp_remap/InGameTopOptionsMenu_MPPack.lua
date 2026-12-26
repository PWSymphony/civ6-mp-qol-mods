-- ===========================================================================
--  MP_QoL_Pack: InGameTopOptionsMenu Lightweight Hook (Multiplayer Quick Remap)
--  Unlocks the native RestartButton in Network Multiplayer for the host only,
--  routing clicks to MPPack_RemapPanel without replacing InGameTopOptionsMenu.xml.
--  Single-player, Hotseat, Play By Cloud, and non-host clients remain untouched.
-- ===========================================================================

local files = {
    "InGameTopOptionsMenu_Expansion2.lua",
    "InGameTopOptionsMenu_Expansion1.lua",
    "InGameTopOptionsMenu.lua",
};

for _, file in ipairs(files) do
    include(file);
    if SetupButtons then
        print("MPPack Remap: Loaded base " .. file);
        break;
    end
end

local BASE_SetupButtons = SetupButtons;

local function IsMPPackRemapAllowed()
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
    local localID = Network.GetLocalPlayerID();
    local hostID  = Network.GetGameHostPlayerID();
    return localID ~= nil and hostID ~= nil and localID >= 0 and localID == hostID;
end

local function OnMPPackRemapButtonClicked()
    if OnReturn ~= nil then
        OnReturn();
    elseif Close ~= nil then
        Close();
    elseif CloseImmediately ~= nil then
        CloseImmediately();
    end
    LuaEvents.MPPack_OpenRemapPopup();
end

function SetupButtons()
    if BASE_SetupButtons ~= nil then
        BASE_SetupButtons();
    end

    if Controls.RestartButton ~= nil and IsMPPackRemapAllowed() then
        Controls.RestartButton:SetHide(false);
        Controls.RestartButton:SetDisabled(false);
        Controls.RestartButton:SetText(Locale.Lookup("LOC_MPPACK_REMAP_MENU_BUTTON"));
        Controls.RestartButton:SetToolTipString(Locale.Lookup("LOC_MPPACK_REMAP_MENU_TOOLTIP"));
        Controls.RestartButton:ClearCallback(Mouse.eLClick);
        Controls.RestartButton:RegisterCallback(Mouse.eLClick, OnMPPackRemapButtonClicked);

        if Controls.MainStack ~= nil then
            Controls.MainStack:CalculateSize();
        end
        if Controls.PauseWindow ~= nil then
            Controls.PauseWindow:ReprocessAnchoring();
        end
    end
end
