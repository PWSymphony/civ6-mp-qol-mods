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

local VAMPIRE_STRENGTH_PROP        = "COMBAT_STRENGTH_FOR_VAMPIRISM";
local VAMPIRE_BARB_STRENGTH_PROP   = "COMBAT_STRENGTH_FOR_VAMPIRISM_BARB";
local VAMPIRE_BARB_STRENGTH_CAP    = 10;
local PROP_CASTLE_UNLOCKED         = "PROP_MPPACK_VAMP_CASTLE_UNLOCKED";
local PROP_CASTLE_UNLOCKED_LATCHED = "PROP_MPPACK_VAMP_CASTLE_UNLOCKED_LATCHED";
local PROP_CASTLE_CAP              = "PROP_MPPACK_VAMP_CASTLE_CAP";
local PROP_CASTLE_CAP_LATCHED      = "PROP_MPPACK_VAMP_CASTLE_CAP_LATCHED";
local PROP_CASTLE_OWNED            = "PROP_MPPACK_VAMP_CASTLE_OWNED";
local PROP_CASTLE_TURNS            = "PROP_MPPACK_VAMP_CASTLE_TURNS";
local PROP_KILLS                   = "PROP_MPPACK_VAMP_KILLS";

local MAX_VAMPIRE_CHARGES          = 3;
local BASE_CASTLE_TURNS            = 10;
local REQUIRED_KILLS               = 5;
local PANEL_FALLBACK_RIGHT_X       = 470;
local PANEL_FALLBACK_BOTTOM_Y      = 14;

local CASTLE_UNLOCK_PROMO_INDICES  = {};
local m_Initialized                = false;
local m_Mounted                    = false;

local function BuildCastleUnlockPromotions()
    CASTLE_UNLOCK_PROMO_INDICES = {};
    local seen = {};
    local function AddPromoByType(promoType)
        if promoType == nil or seen[promoType] then return; end
        local row = GameInfo and GameInfo.GovernorPromotions and GameInfo.GovernorPromotions[promoType] or nil;
        if row ~= nil and row.Index ~= nil then
            seen[promoType] = true;
            CASTLE_UNLOCK_PROMO_INDICES[#CASTLE_UNLOCK_PROMO_INDICES + 1] = row.Index;
        end
    end

    AddPromoByType("GOVERNOR_PROMOTION_SANGUINE_PACT_2");

    if GameInfo and GameInfo.ModifierArguments and GameInfo.GovernorPromotionModifiers then
        local directMods = {};
        for row in GameInfo.ModifierArguments() do
            if row.Value == "IMPROVEMENT_VAMPIRE_CASTLE" and row.ModifierId ~= nil then
                directMods[row.ModifierId] = true;
            end
        end
        local parentMods = {};
        for row in GameInfo.ModifierArguments() do
            if row.Name == "ModifierId" and row.Value ~= nil and directMods[row.Value] and row.ModifierId ~= nil then
                parentMods[row.ModifierId] = true;
            end
        end
        for row in GameInfo.GovernorPromotionModifiers() do
            if row.ModifierId ~= nil and (directMods[row.ModifierId] or parentMods[row.ModifierId]) then
                AddPromoByType(row.GovernorPromotionType);
            end
        end
    end
end

local function HasCastleUnlockPromotion(pPlayer)
    if pPlayer == nil or pPlayer.GetGovernors == nil or #CASTLE_UNLOCK_PROMO_INDICES == 0 then
        return false;
    end
    local okGovs, pGovs = pcall(function() return pPlayer:GetGovernors(); end);
    if not okGovs or pGovs == nil or pGovs.GetGovernorList == nil then
        return false;
    end
    local okList, hasGovs, govList = pcall(function() return pGovs:GetGovernorList(); end);
    if not okList or not hasGovs or govList == nil then
        return false;
    end
    for _, pGov in ipairs(govList) do
        if pGov ~= nil and pGov.HasPromotion ~= nil then
            for _, promoIndex in ipairs(CASTLE_UNLOCK_PROMO_INDICES) do
                if pGov:HasPromotion(promoIndex) then
                    return true;
                end
            end
        end
    end
    return false;
end

local function EnsureMountedToUnitPanel()
    if Controls == nil or Controls.VampireStatusPanel == nil then
        return false;
    end
    local unitPanelRoot = ContextPtr:LookUpControl("/InGame/UnitPanel");
    if unitPanelRoot == nil then
        return false;
    end
    if not m_Mounted or Controls.VampireStatusPanel:GetParent() ~= unitPanelRoot then
        Controls.VampireStatusPanel:ChangeParent(unitPanelRoot);
        m_Mounted = true;
    end
    return true;
end

local function GetRequiredCastleTurns()
    local speedType = GameConfiguration and GameConfiguration.GetGameSpeedType and GameConfiguration.GetGameSpeedType() or nil;
    local speedInfo = (speedType ~= nil and GameInfo and GameInfo.GameSpeeds) and GameInfo.GameSpeeds[speedType] or nil;
    local mult = (speedInfo ~= nil and tonumber(speedInfo.CostMultiplier)) or 100;
    return math.max(1, math.floor(BASE_CASTLE_TURNS * mult / 100 + 0.5));
end

local function InspectPlayerVampires(pPlayer)
    local capProp = (pPlayer ~= nil) and math.max(0, math.floor(tonumber(pPlayer:GetProperty(PROP_CASTLE_CAP)) or 0)) or 0;
    local capLatched = (pPlayer ~= nil) and math.max(0, math.floor(tonumber(pPlayer:GetProperty(PROP_CASTLE_CAP_LATCHED)) or 0)) or 0;
    local castleCap = math.max(capProp, capLatched);
    local ownedCastles = (pPlayer ~= nil) and math.max(0, math.floor(tonumber(pPlayer:GetProperty(PROP_CASTLE_OWNED)) or 0)) or 0;
    local hasUnlocked = (pPlayer ~= nil and (
        (tonumber(pPlayer:GetProperty(PROP_CASTLE_UNLOCKED)) or 0) > 0
        or (tonumber(pPlayer:GetProperty(PROP_CASTLE_UNLOCKED_LATCHED)) or 0) > 0
        or castleCap > 0
        or ownedCastles > 0
        or HasCastleUnlockPromotion(pPlayer)
    ));
    local atCastleCap = hasUnlocked and castleCap > 0 and ownedCastles >= castleCap;
    local effectiveChargeCap = (castleCap > 0) and math.min(MAX_VAMPIRE_CHARGES, math.max(0, castleCap - ownedCastles)) or MAX_VAMPIRE_CHARGES;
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
                    if not atCastleCap and c < effectiveChargeCap then
                        hasEligible = true;
                    end
                end
            end
        end
    end
    return hasUnlocked, hasEligible, atCastleCap, ownedCastles, castleCap;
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

    EnsureMountedToUnitPanel();

    -- When mounted directly under /InGame/UnitPanel, hiding on fullscreen screens
    -- is inherited automatically from UnitPanel's own visibility. Still hide if
    -- UnitPanelBaseContainer itself is hidden (unless not mounted yet).
    if not m_Mounted and not IsUnitPanelVisible() then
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

    local nonBarb = math.max(0, math.floor(tonumber(pUnit:GetProperty(VAMPIRE_STRENGTH_PROP)) or 0));
    local barb = math.min(VAMPIRE_BARB_STRENGTH_CAP, math.max(0, math.floor(tonumber(pUnit:GetProperty(VAMPIRE_BARB_STRENGTH_PROP)) or 0)));
    local stacks = nonBarb + barb;
    local charges = math.max(0, math.floor(tonumber(pUnit:GetBuildCharges()) or 0));
    local displayMax = math.max(MAX_VAMPIRE_CHARGES, charges);
    local castleTurns = math.max(0, math.floor(tonumber(pPlayer:GetProperty(PROP_CASTLE_TURNS)) or 0));
    local kills = math.max(0, math.floor(tonumber(pPlayer:GetProperty(PROP_KILLS)) or 0));
    local reqTurns = GetRequiredCastleTurns();
    local hasUnlocked, hasEligible, atCastleCap, ownedCastles, castleCap = InspectPlayerVampires(pPlayer);

    Controls.VampireStrengthLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_STRENGTH", stacks));
    Controls.VampireChargesLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_CHARGES", charges, displayMax));

    if not hasUnlocked then
        Controls.VampireProgressLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_PROGRESS_LOCKED"));
    elseif atCastleCap then
        Controls.VampireProgressLabel:SetText(Locale.Lookup("LOC_MPPACK_VAMP_PANEL_PROGRESS_CAP", ownedCastles, castleCap));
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
    BuildCastleUnlockPromotions();
    EnsureMountedToUnitPanel();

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
    if Events.GovernorPromoted ~= nil then
        Events.GovernorPromoted.Add(Refresh);
    end
    if Events.ImprovementAddedToMap ~= nil then
        Events.ImprovementAddedToMap.Add(Refresh);
    end
    if Events.ImprovementRemovedFromMap ~= nil then
        Events.ImprovementRemovedFromMap.Add(Refresh);
    end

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
        if Events.GovernorPromoted ~= nil then
            Events.GovernorPromoted.Remove(Refresh);
        end
        if Events.ImprovementAddedToMap ~= nil then
            Events.ImprovementAddedToMap.Remove(Refresh);
        end
        if Events.ImprovementRemovedFromMap ~= nil then
            Events.ImprovementRemovedFromMap.Remove(Refresh);
        end
    end
    Events.LoadGameViewStateDone.Remove(Initialize);
    HidePanel();

    if m_Mounted and Controls ~= nil and Controls.VampireStatusPanel ~= nil then
        local unitPanelRoot = ContextPtr:LookUpControl("/InGame/UnitPanel");
        if unitPanelRoot ~= nil and Controls.VampireStatusPanel:GetParent() == unitPanelRoot then
            pcall(function() unitPanelRoot:DestroyChild(Controls.VampireStatusPanel); end);
        end
        m_Mounted = false;
    end
end

local function OnInit(isReload)
    if isReload then
        Initialize();
    end
end

ContextPtr:SetInitHandler(OnInit);
ContextPtr:SetShutdown(OnShutdown);
Events.LoadGameViewStateDone.Add(Initialize);
