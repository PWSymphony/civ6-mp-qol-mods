-- ===========================================================================
-- MP_QoL_Pack: Vampire Selected-Unit Status Dock (Pure UI)
--
-- Displays absorbed combat strength (+N), remaining build charges (M/max),
-- and empire-shared charge recovery progress docked flush beside the bottom-
-- right UnitPanel stats box whenever a local player's UNIT_VAMPIRE is selected.
--
-- Anchored R,B using static UnitPanelBaseContainer dimensions (immune to
-- UnitPanelSlide animation offset drift), automatically hides when UnitPanel
-- is hidden or on fullscreen screens, and cleans up fully on OnShutdown.
-- ===========================================================================

local VAMPIRE_UNIT_INFO       = GameInfo and GameInfo.Units and GameInfo.Units["UNIT_VAMPIRE"] or nil;
local VAMPIRE_UNIT_INDEX      = VAMPIRE_UNIT_INFO and VAMPIRE_UNIT_INFO.Index or nil;

local VAMPIRE_STRENGTH_PROP   = "COMBAT_STRENGTH_FOR_VAMPIRISM";
local PROP_CASTLE_UNLOCKED    = "PROP_MPPACK_VAMP_CASTLE_UNLOCKED";
local PROP_CASTLE_TURNS       = "PROP_MPPACK_VAMP_CASTLE_TURNS";
local PROP_KILLS              = "PROP_MPPACK_VAMP_KILLS";

local MAX_VAMPIRE_CHARGES     = 3;
local BASE_CASTLE_TURNS       = 10;
local REQUIRED_KILLS          = 5;
local PANEL_FALLBACK_RIGHT_X  = 470;
local PANEL_FALLBACK_BOTTOM_Y = 14;

local m_Initialized           = false;

local function GetRequiredCastleTurns()
    local speedType = GameConfiguration and GameConfiguration.GetGameSpeedType and GameConfiguration.GetGameSpeedType() or nil;
    local speedInfo = (speedType ~= nil and GameInfo and GameInfo.GameSpeeds) and GameInfo.GameSpeeds[speedType] or nil;
    local mult = (speedInfo ~= nil and tonumber(speedInfo.CostMultiplier)) or 100;
    return math.max(1, math.floor(BASE_CASTLE_TURNS * mult / 100 + 0.5));
end

local function InspectPlayerVampires(pPlayer)
    local hasUnlocked = (pPlayer ~= nil and (tonumber(pPlayer:GetProperty(PROP_CASTLE_UNLOCKED)) or 0) > 0);
    local hasEligible = false;
    if pPlayer ~= nil and VAMPIRE_UNIT_INDEX ~= nil then
        local pUnits = pPlayer:GetUnits();
        if pUnits ~= nil then
            for _, pUnit in pUnits:Members() do
                if pUnit ~= nil and pUnit:GetUnitType() == VAMPIRE_UNIT_INDEX then
                    local c = (pUnit.GetBuildCharges ~= nil) and (tonumber(pUnit:GetBuildCharges()) or 0) or 0;
                    if c > 0 then
                        hasUnlocked = true;
                    end
                    if c < MAX_VAMPIRE_CHARGES then
                        hasEligible = true;
                    end
                end
            end
        end
    end
    return hasUnlocked, hasEligible;
end

local function HidePanel()
    if Controls and Controls.VampireStatusPanel then
        Controls.VampireStatusPanel:SetHide(true);
    end
end

local function IsUnitPanelVisible()
    local unitPanelRoot = ContextPtr:LookUpControl("/InGame/UnitPanel");
    if unitPanelRoot ~= nil and unitPanelRoot.IsHidden ~= nil and unitPanelRoot:IsHidden() then
        return false;
    end
    local baseContainer = ContextPtr:LookUpControl("/InGame/UnitPanel/UnitPanelBaseContainer");
    if baseContainer ~= nil and baseContainer.IsHidden ~= nil and baseContainer:IsHidden() then
        return false;
    end
    return true;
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

    -- Use static Right/Bottom offsets from UnitPanelBaseContainer rather than
    -- GetScreenOffset() so UnitPanelSlide animation never captures a mid-slide Y.
    local rightOffset = PANEL_FALLBACK_RIGHT_X;
    local bottomOffset = PANEL_FALLBACK_BOTTOM_Y;

    local baseContainer = ContextPtr:LookUpControl("/InGame/UnitPanel/UnitPanelBaseContainer");
    if baseContainer ~= nil then
        local bw = (baseContainer.GetSizeX ~= nil) and (baseContainer:GetSizeX() or 0) or 0;
        local bx = (baseContainer.GetOffsetX ~= nil) and (baseContainer:GetOffsetX() or 0) or 0;
        local by = (baseContainer.GetOffsetY ~= nil) and (baseContainer:GetOffsetY() or 0) or 0;
        if bw > 100 then
            local computedRight = math.floor(math.max(0, bx) + bw + 8);
            if computedRight >= 260 and computedRight <= 900 then
                rightOffset = computedRight;
            end
            if by >= 0 and by <= 80 then
                bottomOffset = math.floor(by + 10);
            end
        end
    end

    panel:SetOffsetVal(rightOffset, bottomOffset);
    panel:ReprocessAnchoring();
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

    if not IsUnitPanelVisible() then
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
    local displayMax = math.max(MAX_VAMPIRE_CHARGES, charges);
    local castleTurns = math.max(0, math.floor(tonumber(pPlayer:GetProperty(PROP_CASTLE_TURNS)) or 0));
    local kills = math.max(0, math.floor(tonumber(pPlayer:GetProperty(PROP_KILLS)) or 0));
    local reqTurns = GetRequiredCastleTurns();
    local hasUnlocked, hasEligible = InspectPlayerVampires(pPlayer);

    Controls.VampireStrengthLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_STRENGTH", stacks));
    Controls.VampireChargesLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_CHARGES", charges, displayMax));

    if not hasUnlocked then
        Controls.VampireProgressLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_PROGRESS_LOCKED"));
    elseif not hasEligible then
        Controls.VampireProgressLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_PROGRESS_FULL", castleTurns, reqTurns, kills, REQUIRED_KILLS));
    else
        Controls.VampireProgressLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_PROGRESS", castleTurns, reqTurns, kills, REQUIRED_KILLS));
    end

    Controls.VampireStatusPanel:SetHide(false);
    PositionBesideUnitPanel();
end

local function OnSystemUpdateUI(type)
    if SystemUpdateUI ~= nil and type == SystemUpdateUI.ScreenResize then
        if Controls and Controls.VampireStatusPanel and not Controls.VampireStatusPanel:IsHidden() then
            PositionBesideUnitPanel();
        end
    end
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
    Events.InterfaceModeChanged.Add(Refresh);
    Events.SystemUpdateUI.Add(OnSystemUpdateUI);
    Events.LocalPlayerTurnBegin.Add(Refresh);
    Events.LocalPlayerTurnEnd.Add(OnLocalPlayerTurnEnd);
    Events.LocalPlayerChanged.Add(Refresh);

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
        Events.InterfaceModeChanged.Remove(Refresh);
        Events.SystemUpdateUI.Remove(OnSystemUpdateUI);
        Events.LocalPlayerTurnBegin.Remove(Refresh);
        Events.LocalPlayerTurnEnd.Remove(OnLocalPlayerTurnEnd);
        Events.LocalPlayerChanged.Remove(Refresh);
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
