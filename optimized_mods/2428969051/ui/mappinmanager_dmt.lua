-- =================================================================================
-- Import base file
-- =================================================================================
local files = {
    "mappinmanager_cqui.lua",
    "mappinmanager.lua",
};
for _, file in ipairs(files) do
    include(file);
    if Initialize then
        print("DMT_MapPinManager Loading " .. file .. " as base file");
        break;
    end
end
include("PopupDialog");
include("dmt_mappinsubjectmanager");

-- Pure local UI auto-delete preference (nil => NOT_SET, 0 => NO, 1 => YES).
-- Never stored in PlayerConfigurations so we never trigger Network.BroadcastPlayerInfo for UI settings.
local m_AutoDeletePref = nil;
local m_IsShiftDown = false;
local m_RememberChoice = true;

local m_AddMapTackId:number = Input.GetActionId("AddMapTack");
local m_DeleteMapTackId:number = Input.GetActionId("DeleteMapTack");
local m_ToggleMapTackVisibilityId:number = Input.GetActionId("ToggleMapTackVisibility");

local m_MapPinListBtn = nil;
local m_MapPinFlags = nil;

-- Track active MapPinFlag instances for zero-network instant local refresh.
local m_TrackedPinFlags = {};

-- =================================================================================
-- Cache base functions
-- =================================================================================
BASE_MapPinFlag_Refresh = MapPinFlag.Refresh;
BASE_OnInputHandler = OnInputHandler;
BASE_OnShutdown = OnShutdown;

-- =================================================================================
-- Overrides
-- =================================================================================
function MapPinFlag.Refresh(self)
    BASE_MapPinFlag_Refresh(self);
    local pMapPin = self:GetMapPin();
    if pMapPin ~= nil then
        local flagKey = tostring(pMapPin:GetPlayerID()) .. "_" .. tostring(pMapPin:GetID());
        m_TrackedPinFlags[flagKey] = self;
    end
    UpdateYields(self);
    UpdateCanPlace(self);
end

function UpdateYields(pMapPinFlag)
    if pMapPinFlag == nil or pMapPinFlag.m_Instance == nil then return; end
    local pMapPin = pMapPinFlag:GetMapPin();

    if pMapPin ~= nil then
        local mapPinSubject = GetMapPinSubject(pMapPin:GetPlayerID(), pMapPin:GetHexX(), pMapPin:GetHexY());
        if mapPinSubject then
            local yieldString = mapPinSubject.YieldString;
            local yieldToolTip = mapPinSubject.YieldToolTip;
            if yieldString ~= nil and yieldString ~= "" then
                pMapPinFlag.m_Instance.YieldText:SetText(yieldString);
                if yieldToolTip ~= nil and yieldToolTip ~= "" then
                    pMapPinFlag.m_Instance.YieldText:SetToolTipString(yieldToolTip);
                else
                    pMapPinFlag.m_Instance.YieldText:SetToolTipString("");
                end
                pMapPinFlag.m_Instance.YieldContainer:SetHide(false);
                return;
            end
        end
    end

    pMapPinFlag.m_Instance.YieldText:SetText("");
    pMapPinFlag.m_Instance.YieldContainer:SetHide(true);
end

function UpdateCanPlace(pMapPinFlag)
    if pMapPinFlag == nil or pMapPinFlag.m_Instance == nil then return; end
    local pMapPin = pMapPinFlag:GetMapPin();

    if pMapPin ~= nil then
        local mapPinSubject = GetMapPinSubject(pMapPin:GetPlayerID(), pMapPin:GetHexX(), pMapPin:GetHexY());
        if mapPinSubject then
            local canPlace = mapPinSubject.CanPlace;
            local canPlaceToolTip = mapPinSubject.CanPlaceToolTip;
            pMapPinFlag.m_Instance.CanPlaceIcon:SetHide(canPlace);
            pMapPinFlag.m_Instance.CanPlaceIcon:SetToolTipString(canPlaceToolTip or "");
            return;
        end
    end

    pMapPinFlag.m_Instance.CanPlaceIcon:SetHide(true);
    pMapPinFlag.m_Instance.CanPlaceIcon:SetToolTipString("");
end

-- Instant local UI refresh called by dmt_yieldcalculator (zero network traffic).
function OnDMT_RefreshMapPins(targetPlayerID:number)
    local staleKeys = {};
    for key, pFlag in pairs(m_TrackedPinFlags) do
        local pMapPin = pFlag and pFlag.GetMapPin and pFlag:GetMapPin() or nil;
        if pMapPin == nil then
            table.insert(staleKeys, key);
        elseif targetPlayerID == nil or pMapPin:GetPlayerID() == targetPlayerID then
            UpdateYields(pFlag);
            UpdateCanPlace(pFlag);
        end
    end
    for _, key in ipairs(staleKeys) do
        m_TrackedPinFlags[key] = nil;
    end
end

function OnMapPinFlagRightClick(playerID:number, pinID:number)
    if m_IsShiftDown and playerID == Game.GetLocalPlayer() then
        local pPlayer = Players[playerID];
        if GameConfiguration.IsAnyMultiplayer() and (pPlayer == nil or not pPlayer:IsTurnActive()) then
            return;
        end
        local playerCfg = PlayerConfigurations[playerID];
        if playerCfg then
            local pinCfg = playerCfg:GetMapPinID(pinID);
            if pinCfg then
                LuaEvents.DMT_MapPinRemoved(pinCfg);
            end
            playerCfg:DeleteMapPin(pinID);
            Network.BroadcastPlayerInfo();
            UI.PlaySound("Map_Pin_Remove");
        end
    end
end

function ToggleMapPinVisibility()
    if m_MapPinListBtn == nil then
        m_MapPinListBtn = ContextPtr:LookUpControl("/InGame/MinimapPanel/MapPinListButton");
    end
    if m_MapPinListBtn and not m_MapPinListBtn:IsSelected() then
        if m_MapPinFlags == nil then
            m_MapPinFlags = ContextPtr:LookUpControl("/InGame/MapPinManager/MapPinFlags");
        end
        if m_MapPinFlags then
            m_MapPinFlags:SetHide(not m_MapPinFlags:IsHidden());
        end
    end
end

function ShowMapPins()
    if m_MapPinFlags == nil then
        m_MapPinFlags = ContextPtr:LookUpControl("/InGame/MapPinManager/MapPinFlags");
    end
    if m_MapPinFlags then
        m_MapPinFlags:SetHide(false);
    end
end

function AddMapPin()
    ShowMapPins();
    local plotX, plotY = UI.GetCursorPlotCoord();
    LuaEvents.MapPinPopup_RequestMapPin(plotX, plotY);
end

function DeleteMapPin()
    if m_MapPinFlags == nil then
        m_MapPinFlags = ContextPtr:LookUpControl("/InGame/MapPinManager/MapPinFlags");
    end
    if m_MapPinFlags and not m_MapPinFlags:IsHidden() then
        local plotX, plotY = UI.GetCursorPlotCoord();
        DeleteMapPinAtPlot(Game.GetLocalPlayer(), plotX, plotY);
    end
end

function DeleteMapPinAtPlot(playerID, plotX, plotY)
    local pPlayer = Players[playerID];
    -- MP safety: never call DeleteMapPin + BroadcastPlayerInfo outside the local player's active turn.
    if GameConfiguration.IsAnyMultiplayer() and (pPlayer == nil or not pPlayer:IsTurnActive()) then
        return;
    end
    local playerCfg = PlayerConfigurations[playerID];
    local mapPin = playerCfg and playerCfg:GetMapPin(plotX, plotY);
    if mapPin then
        LuaEvents.DMT_MapPinRemoved(mapPin);
        playerCfg:DeleteMapPin(mapPin:GetID());
        Network.BroadcastPlayerInfo();
        UI.PlaySound("Map_Pin_Remove");
    end
end

function OnDeleteMapPinRequest(playerID, plotX, plotY)
    local pPlayer = Players[playerID];
    if GameConfiguration.IsAnyMultiplayer() and (pPlayer == nil or not pPlayer:IsTurnActive()) then
        return;
    end
    if m_AutoDeletePref == 0 then
        -- Don't auto delete.
    elseif m_AutoDeletePref == 1 then
        DeleteMapPinAtPlot(playerID, plotX, plotY);
    else
        local popupDialog = PopupDialog:new("DMT_AutoDelete_PopupDialog");
        popupDialog:AddTitle("");
        popupDialog:AddText(Locale.Lookup("LOC_DMT_AUTO_DELETE_MAP_TACK_HINT"));
        popupDialog:AddCheckBox(Locale.Lookup("LOC_REMEMBER_MY_CHOICE"), m_RememberChoice, OnAutoDeleteRememberChoice);
        popupDialog:AddButton(Locale.Lookup("LOC_YES"), function() OnAutoDeleteChooseYes(playerID, plotX, plotY); end);
        popupDialog:AddButton(Locale.Lookup("LOC_NO"), function() OnAutoDeleteChooseNo(playerID, plotX, plotY); end);
        popupDialog:Open();
    end
end

function OnAutoDeleteRememberChoice(checked)
    m_RememberChoice = checked;
end

function OnAutoDeleteChooseYes(playerID, plotX, plotY)
    if m_RememberChoice then
        m_AutoDeletePref = 1;
    end
    DeleteMapPinAtPlot(playerID, plotX, plotY);
end

function OnAutoDeleteChooseNo(playerID, plotX, plotY)
    if m_RememberChoice then
        m_AutoDeletePref = 0;
    end
end

function OnInputHandler(pInputStruct:table)
    if BASE_OnInputHandler then
        BASE_OnInputHandler(pInputStruct);
    end
    if pInputStruct:GetKey() == Keys.VK_SHIFT then
        m_IsShiftDown = pInputStruct:GetMessageType() == KeyEvents.KeyDown;
    end
    return false;
end

function OnInterfaceModeChanged(eNewMode:number)
    if UI.GetInterfaceMode() == InterfaceModeTypes.PLACE_MAP_PIN then
        ShowMapPins();
    end
end

function OnInputActionTriggered(actionId:number)
    if actionId == m_AddMapTackId then
        AddMapPin();
    elseif actionId == m_DeleteMapTackId then
        DeleteMapPin();
    elseif actionId == m_ToggleMapTackVisibilityId then
        ToggleMapPinVisibility();
    end
end

function OnShutdown()
    m_TrackedPinFlags = {};
    LuaEvents.DMT_DeleteMapPinRequest.Remove(OnDeleteMapPinRequest);
    LuaEvents.DMT_RefreshMapPins.Remove(OnDMT_RefreshMapPins);
    Events.InterfaceModeChanged.Remove(OnInterfaceModeChanged);
    Events.InputActionTriggered.Remove(OnInputActionTriggered);
    if BASE_OnShutdown then
        BASE_OnShutdown();
    end
end

function DMT_Initialize()
    ContextPtr:SetInputHandler(OnInputHandler, true);
    ContextPtr:SetShutdown(OnShutdown);

    LuaEvents.DMT_DeleteMapPinRequest.Add(OnDeleteMapPinRequest);
    LuaEvents.DMT_RefreshMapPins.Add(OnDMT_RefreshMapPins);
    Events.InterfaceModeChanged.Add(OnInterfaceModeChanged);
    Events.InputActionTriggered.Add(OnInputActionTriggered);
end
DMT_Initialize();
