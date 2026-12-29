-- ===========================================================================
-- MP_QoL_Pack: Vampire Selected-Unit Status Dock (Pure UI)
--
-- Displays absorbed combat strength (+N), remaining build charges (M/3),
-- and empire-shared charge recovery progress (castle turns + combat kills)
-- docked flush beside the bottom-right UnitPanel stats box whenever a local
-- player's UNIT_VAMPIRE is selected.
--
-- Zero full-file UnitPanel.xml override, zero gameplay writes, full shutdown
-- cleanup and LocalPlayerChanged handling (MP Red Lines #1-#6).
-- ===========================================================================

local VAMPIRE_UNIT_INFO       = GameInfo and GameInfo.Units and GameInfo.Units["UNIT_VAMPIRE"] or nil;
local VAMPIRE_UNIT_INDEX      = VAMPIRE_UNIT_INFO and VAMPIRE_UNIT_INFO.Index or nil;

local VAMPIRE_STRENGTH_PROP   = "COMBAT_STRENGTH_FOR_VAMPIRISM";
local PROP_CASTLE_TURNS       = "PROP_MPPACK_VAMP_CASTLE_TURNS";
local PROP_KILLS              = "PROP_MPPACK_VAMP_KILLS";

local MAX_VAMPIRE_CHARGES     = 3;
local BASE_CASTLE_TURNS       = 10;
local REQUIRED_KILLS          = 5;
local PANEL_DEFAULT_WIDTH     = 250;
local PANEL_FALLBACK_RIGHT_X  = 470;
local PANEL_FALLBACK_BOTTOM_Y = 14;

local m_Initialized           = false;

local function GetRequiredCastleTurns()
    local speedType = GameConfiguration and GameConfiguration.GetGameSpeedType and GameConfiguration.GetGameSpeedType() or nil;
    local speedInfo = (speedType ~= nil and GameInfo and GameInfo.GameSpeeds) and GameInfo.GameSpeeds[speedType] or nil;
    local mult = (speedInfo ~= nil and tonumber(speedInfo.CostMultiplier)) or 100;
    return math.max(1, math.floor(BASE_CASTLE_TURNS * mult / 100 + 0.5));
end

local function PlayerHasEligibleVampire(pPlayer)
    if pPlayer == nil or VAMPIRE_UNIT_INDEX == nil then
        return false;
    end
    local pUnits = pPlayer:GetUnits();
    if pUnits == nil then
        return false;
    end
    for _, pUnit in pUnits:Members() do
        if pUnit ~= nil and pUnit:GetUnitType() == VAMPIRE_UNIT_INDEX then
            local charges = (pUnit.GetBuildCharges ~= nil) and (tonumber(pUnit:GetBuildCharges()) or 0) or 0;
            if charges < MAX_VAMPIRE_CHARGES then
                return true;
            end
        end
    end
    return false;
end

local function HidePanel()
    if Controls and Controls.VampireStatusPanel then
        Controls.VampireStatusPanel:SetHide(true);
    end
end

local function PositionBesideUnitPanel()
    local panel = Controls and Controls.VampireStatusPanel or nil;
    if panel == nil then
        return;
    end
    if Controls.VampireStatusStack then
        Controls.VampireStatusStack:CalculateSize();
    end
    panel:DoAutoSize();

    local panelW = panel:GetSizeX();
    local panelH = panel:GetSizeY();
    if panelW == nil or panelW <= 0 then panelW = PANEL_DEFAULT_WIDTH; end
    if panelH == nil or panelH <= 0 then panelH = 88; end

    local screenW, screenH = UIManager:GetScreenSizeVal();
    local anchorCtrl = ContextPtr:LookUpControl("/InGame/UnitPanel/UnitPanelBaseContainer")
                    or ContextPtr:LookUpControl("/InGame/UnitPanel/UnitPanelSlide");

    if anchorCtrl ~= nil and anchorCtrl.GetScreenOffset ~= nil then
        local bx, by = anchorCtrl:GetScreenOffset();
        local bw = anchorCtrl:GetSizeX() or 0;
        local bh = anchorCtrl:GetSizeY() or 0;
        if bw > 40 and bh > 40 and bx ~= nil and by ~= nil then
            local targetX = math.floor(bx - panelW - 8);
            local targetY = math.floor(by + bh - panelH - 8);
            if targetX >= 8 and targetY >= 8 and (targetY + panelH) <= screenH then
                panel:SetOffsetVal(targetX, targetY);
                return;
            end
        end
    end

    -- Graceful fallback beside default bottom-right UnitPanel footprint
    local fallbackX = math.max(8, math.floor(screenW - PANEL_FALLBACK_RIGHT_X - panelW));
    local fallbackY = math.max(8, math.floor(screenH - PANEL_FALLBACK_BOTTOM_Y - panelH));
    panel:SetOffsetVal(fallbackX, fallbackY);
end

local function Refresh()
    if VAMPIRE_UNIT_INDEX == nil or Controls == nil or Controls.VampireStatusPanel == nil then
        return;
    end

    local localPlayerID = Game.GetLocalPlayer();
    if localPlayerID == nil or localPlayerID == PlayerTypes.NONE or localPlayerID < 0 then
        HidePanel();
        return;
    end

    local pUnit = UI.GetHeadSelectedUnit();
    if pUnit == nil or pUnit:GetOwner() ~= localPlayerID or pUnit:GetUnitType() ~= VAMPIRE_UNIT_INDEX then
        HidePanel();
        return;
    end

    local pPlayer = Players[localPlayerID];
    if pPlayer == nil then
        HidePanel();
        return;
    end

    local stacks = math.max(0, math.floor(tonumber(pUnit:GetProperty(VAMPIRE_STRENGTH_PROP)) or 0));
    local charges = math.max(0, math.floor(tonumber(pUnit:GetBuildCharges()) or 0));
    local castleTurns = math.max(0, math.floor(tonumber(pPlayer:GetProperty(PROP_CASTLE_TURNS)) or 0));
    local kills = math.max(0, math.floor(tonumber(pPlayer:GetProperty(PROP_KILLS)) or 0));
    local reqTurns = GetRequiredCastleTurns();
    local allFull = not PlayerHasEligibleVampire(pPlayer);

    Controls.VampireStrengthLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_STRENGTH", stacks));
    Controls.VampireChargesLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_CHARGES", charges, MAX_VAMPIRE_CHARGES));

    if allFull then
        Controls.VampireProgressLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_PROGRESS_FULL", castleTurns, reqTurns, kills, REQUIRED_KILLS));
    else
        Controls.VampireProgressLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_PROGRESS", castleTurns, reqTurns, kills, REQUIRED_KILLS));
    end

    Controls.VampireStatusPanel:SetHide(false);
    PositionBesideUnitPanel();
end

local function OnTurnOrPlayerChanged()
    Refresh();
end

local function OnLocalPlayerTurnEnd()
    HidePanel();
end

local function Initialize()
    if m_Initialized then return; end
    if VAMPIRE_UNIT_INDEX == nil then
        HidePanel();
        return;
    end
    m_Initialized = true;

    Events.UnitSelectionChanged.Add(Refresh);
    Events.CitySelectionChanged.Add(Refresh);
    Events.UnitChargesChanged.Add(Refresh);
    Events.UnitMoveComplete.Add(Refresh);
    Events.UnitKilledInCombat.Add(Refresh);
    Events.UnitRemovedFromMap.Add(Refresh);
    Events.Combat.Add(Refresh);
    Events.LocalPlayerTurnBegin.Add(OnTurnOrPlayerChanged);
    Events.LocalPlayerTurnEnd.Add(OnLocalPlayerTurnEnd);
    Events.LocalPlayerChanged.Add(OnTurnOrPlayerChanged);

    Refresh();
end

local function OnShutdown()
    if m_Initialized then
        m_Initialized = false;
        Events.UnitSelectionChanged.Remove(Refresh);
        Events.CitySelectionChanged.Remove(Refresh);
        Events.UnitChargesChanged.Remove(Refresh);
        Events.UnitMoveComplete.Remove(Refresh);
        Events.UnitKilledInCombat.Remove(Refresh);
        Events.UnitRemovedFromMap.Remove(Refresh);
        Events.Combat.Remove(Refresh);
        Events.LocalPlayerTurnBegin.Remove(OnTurnOrPlayerChanged);
        Events.LocalPlayerTurnEnd.Remove(OnLocalPlayerTurnEnd);
        Events.LocalPlayerChanged.Remove(OnTurnOrPlayerChanged);
    end
    Events.LoadGameViewStateDone.Remove(Initialize);
    HidePanel();
end

local function OnInit(isReload)
    if isReload then
        Initialize();
    end
end

ContextPtr:SetInitHandler(OnInit);
ContextPtr:SetShutdown(OnShutdown);
Events.LoadGameViewStateDone.Add(Initialize);
