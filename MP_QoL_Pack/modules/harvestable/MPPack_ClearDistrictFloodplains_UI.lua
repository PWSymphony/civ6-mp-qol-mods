-- ===========================================================================
-- MP_QoL_Pack: Clear Floodplains Under Non-Dam Districts (UI Button)
-- Gated by Lobby Toggle: EnableRemoveFeatures
--
-- Mounts a native-styled UnitPanel action button into StandardActionsStack
-- whenever a local Builder stands on an owned Floodplains tile containing a
-- non-Dam (and non-Floodplains-dependent Wonder) district.
--   - Protects Dam, Great Bath, Etemenanki, and any modded feature-dependent
--     districts/wonders (checking both RequiredFeatures and ValidFeatures).
--   - Disabled with clear red prerequisite tooltip before TECH_IRRIGATION
--     or when out of movement/charges.
--   - Click dispatches official MP-synchronized EXECUTE_SCRIPT operation.
--   - Full OnShutdown cleanup + StandardActionsStack layout recalculation.
-- ===========================================================================

local TECH_IRRIGATION_INFO  = GameInfo and GameInfo.Technologies and GameInfo.Technologies["TECH_IRRIGATION"] or nil
local TECH_IRRIGATION_INDEX = TECH_IRRIGATION_INFO and TECH_IRRIGATION_INFO.Index or nil

local PROP_SPEND_SLOT       = "PROP_MPPACK_BUILDER_SPEND_SLOT"
local MAX_SPEND_SLOTS       = 32

local FLOODPLAIN_FEATURES = {}
local FLOODPLAIN_INDEX_LIST = {}
local BUILDER_UNIT_INDICES = {}
local DISTRICT_PROTECTED_FEATURE = {}
local WONDER_PROTECTED_FEATURE = {}
local DISTRICT_WONDER_INDEX = nil

local m_Initialized = false
local m_Mounted = false
local m_CanExecute = false

local function BuildLookupTables()
    local fpNames = {
        "FEATURE_FLOODPLAINS",
        "FEATURE_FLOODPLAINS_GRASSLAND",
        "FEATURE_FLOODPLAINS_PLAINS",
    }
    for _, name in ipairs(fpNames) do
        local row = GameInfo and GameInfo.Features and GameInfo.Features[name] or nil
        if row ~= nil then
            FLOODPLAIN_FEATURES[row.Index] = true
            FLOODPLAIN_INDEX_LIST[#FLOODPLAIN_INDEX_LIST + 1] = row.Index
        end
    end

    local baseBuilder = GameInfo and GameInfo.Units and GameInfo.Units["UNIT_BUILDER"] or nil
    if baseBuilder ~= nil then
        BUILDER_UNIT_INDICES[baseBuilder.Index] = true
    end
    if GameInfo and GameInfo.UnitReplaces then
        for row in GameInfo.UnitReplaces() do
            if row.ReplacesUnitType == "UNIT_BUILDER" then
                local u = GameInfo.Units[row.CivUniqueUnitType]
                if u ~= nil then
                    BUILDER_UNIT_INDICES[u.Index] = true
                end
            end
        end
    end

    local wonderDist = GameInfo and GameInfo.Districts and GameInfo.Districts["DISTRICT_WONDER"] or nil
    DISTRICT_WONDER_INDEX = wonderDist and wonderDist.Index or nil

    if GameInfo and GameInfo.District_RequiredFeatures then
        for row in GameInfo.District_RequiredFeatures() do
            local d = GameInfo.Districts[row.DistrictType]
            local f = GameInfo.Features[row.FeatureType]
            if d ~= nil and f ~= nil then
                DISTRICT_PROTECTED_FEATURE[d.Index .. ":" .. f.Index] = true
            end
        end
    end
    if GameInfo and GameInfo.Building_RequiredFeatures then
        for row in GameInfo.Building_RequiredFeatures() do
            local b = GameInfo.Buildings[row.BuildingType]
            local f = GameInfo.Features[row.FeatureType]
            if b ~= nil and f ~= nil then
                WONDER_PROTECTED_FEATURE[b.Index .. ":" .. f.Index] = true
            end
        end
    end
    -- Great Bath & Etemenanki use Building_ValidFeatures (OR whitelist) in XP2/DLC
    if GameInfo and GameInfo.Building_ValidFeatures then
        for row in GameInfo.Building_ValidFeatures() do
            local b = GameInfo.Buildings[row.BuildingType]
            local f = GameInfo.Features[row.FeatureType]
            if b ~= nil and f ~= nil and FLOODPLAIN_FEATURES[f.Index] then
                WONDER_PROTECTED_FEATURE[b.Index .. ":" .. f.Index] = true
            end
        end
    end
    local damRow = GameInfo and GameInfo.Districts and GameInfo.Districts["DISTRICT_DAM"] or nil
    if damRow ~= nil then
        for _, fIdx in ipairs(FLOODPLAIN_INDEX_LIST) do
            DISTRICT_PROTECTED_FEATURE[damRow.Index .. ":" .. fIdx] = true
        end
    end
    if GameInfo and GameInfo.DistrictReplaces then
        for row in GameInfo.DistrictReplaces() do
            if row.ReplacesDistrictType == "DISTRICT_DAM" then
                local d = GameInfo.Districts[row.CivUniqueDistrictType]
                if d ~= nil then
                    for _, fIdx in ipairs(FLOODPLAIN_INDEX_LIST) do
                        DISTRICT_PROTECTED_FEATURE[d.Index .. ":" .. fIdx] = true
                    end
                end
            end
        end
    end

    local explicitWonders = { "BUILDING_GREAT_BATH", "BUILDING_ETEMENANKI" }
    for _, bType in ipairs(explicitWonders) do
        local b = GameInfo and GameInfo.Buildings and GameInfo.Buildings[bType] or nil
        if b ~= nil then
            for _, fIdx in ipairs(FLOODPLAIN_INDEX_LIST) do
                WONDER_PROTECTED_FEATURE[b.Index .. ":" .. fIdx] = true
            end
        end
    end
end

local function RefreshStackLayout()
    local pStack = ContextPtr:LookUpControl("/InGame/UnitPanel/StandardActionsStack")
    if pStack == nil then return end
    if pStack.CalculateSize ~= nil then
        pStack:CalculateSize()
    end
    if pStack.ReprocessAnchoring ~= nil then
        pStack:ReprocessAnchoring()
    end
    local pParent = (pStack.GetParent ~= nil) and pStack:GetParent() or nil
    if pParent ~= nil then
        if pParent.CalculateSize ~= nil then pParent:CalculateSize() end
        if pParent.ReprocessAnchoring ~= nil then pParent:ReprocessAnchoring() end
    end
end

local function EnsureMounted(onClickCallback)
    if Controls == nil or Controls.ClearDistrictFloodplainsGrid == nil then
        return false
    end
    local pStack = ContextPtr:LookUpControl("/InGame/UnitPanel/StandardActionsStack")
    if pStack == nil then
        m_Mounted = false
        return false
    end
    if not m_Mounted or Controls.ClearDistrictFloodplainsGrid:GetParent() ~= pStack then
        Controls.ClearDistrictFloodplainsGrid:ChangeParent(pStack)
        if Controls.ClearDistrictFloodplainsButton ~= nil and onClickCallback ~= nil then
            Controls.ClearDistrictFloodplainsButton:RegisterCallback(Mouse.eLClick, onClickCallback)
            if Controls.ClearDistrictFloodplainsButton.RegisterMouseEnterCallback ~= nil then
                Controls.ClearDistrictFloodplainsButton:RegisterMouseEnterCallback(function()
                    UI.PlaySound("Main_Menu_Mouse_Over")
                end)
            end
        end
        m_Mounted = true
    end
    return true
end

local function EvaluateSelection()
    if TECH_IRRIGATION_INDEX == nil then
        return false, false, nil
    end

    local localPlayerID = Game.GetLocalPlayer()
    if localPlayerID == nil or localPlayerID == PlayerTypes.NONE or localPlayerID < 0 then
        return false, false, nil
    end

    local pPlayer = Players[localPlayerID]
    if pPlayer == nil or not pPlayer:IsTurnActive() then
        return false, false, nil
    end

    local pUnit = UI.GetHeadSelectedUnit()
    if pUnit == nil or pUnit:GetOwner() ~= localPlayerID then
        return false, false, nil
    end
    if not BUILDER_UNIT_INDICES[pUnit:GetUnitType()] then
        return false, false, nil
    end

    local pPlot = Map.GetPlot(pUnit:GetX(), pUnit:GetY())
    if pPlot == nil or pPlot:GetOwner() ~= localPlayerID then
        return false, false, nil
    end

    local featureIndex = pPlot:GetFeatureType()
    if featureIndex == nil or not FLOODPLAIN_FEATURES[featureIndex] then
        return false, false, nil
    end

    local districtIndex = pPlot:GetDistrictType()
    if districtIndex == nil or districtIndex == -1 then
        -- Empty Floodplains tile uses vanilla Remove Feature button.
        return false, false, nil
    end

    if DISTRICT_PROTECTED_FEATURE[districtIndex .. ":" .. featureIndex] then
        return false, false, nil
    end
    -- Fail-closed on unfinished / unidentified wonder plots so newly placed Great Bath
    -- or Etemenanki foundations cannot bypass Floodplains protection.
    if DISTRICT_WONDER_INDEX ~= nil and districtIndex == DISTRICT_WONDER_INDEX then
        local wonderIndex = pPlot:GetWonderType()
        if wonderIndex == nil or wonderIndex == -1 then
            return false, false, nil
        end
        if pPlot.IsWonderComplete ~= nil and not pPlot:IsWonderComplete() then
            return false, false, nil
        end
        if WONDER_PROTECTED_FEATURE[wonderIndex .. ":" .. featureIndex] then
            return false, false, nil
        end
    end

    -- Align with GP 32-slot limit for multi-charge Builders
    local charges = tonumber(pUnit:GetBuildCharges()) or 0
    if charges > 1 and pUnit.GetProperty ~= nil then
        local usedSlots = tonumber(pUnit:GetProperty(PROP_SPEND_SLOT)) or 0
        if usedSlots >= MAX_SPEND_SLOTS then
            return false, false, nil
        end
    end

    -- Button should be visible; check tech, charges, and movement requirements.
    local reasons = {}
    local pTechs = pPlayer:GetTechs()
    if pTechs == nil or not pTechs:HasTech(TECH_IRRIGATION_INDEX) then
        reasons[#reasons + 1] = Locale.Lookup("LOC_MPPACK_CLEAR_FP_NEED_IRRIGATION")
    end
    if charges <= 0 then
        reasons[#reasons + 1] = Locale.Lookup("LOC_MPPACK_CLEAR_FP_NEED_CHARGES")
    end
    if (tonumber(pUnit:GetMovesRemaining()) or 0) <= 0 then
        reasons[#reasons + 1] = Locale.Lookup("LOC_MPPACK_CLEAR_FP_NEED_MOVES")
    end

    local tooltip = Locale.Lookup("LOC_MPPACK_CLEAR_FP_BUTTON_TITLE")
        .. "[NEWLINE]" .. Locale.Lookup("LOC_MPPACK_CLEAR_FP_BUTTON_DESC")
    if #reasons > 0 then
        for _, r in ipairs(reasons) do
            tooltip = tooltip .. "[NEWLINE][COLOR:Red]" .. r .. "[ENDCOLOR]"
        end
        return true, false, tooltip
    end
    return true, true, tooltip
end

local function HideButton()
    m_CanExecute = false
    if Controls and Controls.ClearDistrictFloodplainsGrid then
        local wasVisible = not Controls.ClearDistrictFloodplainsGrid:IsHidden()
        Controls.ClearDistrictFloodplainsGrid:SetHide(true)
        if wasVisible and m_Mounted then
            RefreshStackLayout()
        end
    end
end

local OnClearButtonClicked

local function Refresh()
    if Controls == nil or Controls.ClearDistrictFloodplainsGrid == nil then
        return
    end
    if not EnsureMounted(OnClearButtonClicked) then
        HideButton()
        return
    end

    local visible, enabled, tooltip = EvaluateSelection()
    if not visible then
        HideButton()
        return
    end

    m_CanExecute = enabled
    Controls.ClearDistrictFloodplainsGrid:SetHide(false)
    if Controls.ClearDistrictFloodplainsButton then
        Controls.ClearDistrictFloodplainsButton:SetDisabled(not enabled)
        Controls.ClearDistrictFloodplainsButton:SetAlpha(enabled and 1.0 or 0.45)
        Controls.ClearDistrictFloodplainsButton:SetToolTipString(tooltip or "")
    end
    Controls.ClearDistrictFloodplainsGrid:SetToolTipString(tooltip or "")
    RefreshStackLayout()
end

OnClearButtonClicked = function()
    if not m_CanExecute then
        return
    end
    local visible, enabled = EvaluateSelection()
    if not visible or not enabled then
        Refresh()
        return
    end

    local localPlayerID = Game.GetLocalPlayer()
    local pUnit = UI.GetHeadSelectedUnit()
    if pUnit == nil or localPlayerID == nil or localPlayerID < 0 then
        Refresh()
        return
    end
    local pPlot = Map.GetPlot(pUnit:GetX(), pUnit:GetY())
    if pPlot == nil then
        Refresh()
        return
    end

    UI.RequestPlayerOperation(localPlayerID, PlayerOperations.EXECUTE_SCRIPT, {
        OnStart = "MPPack_ClearDistrictFloodplains",
        iUnit   = pUnit:GetID(),
        iPlot   = pPlot:GetIndex(),
    })
    UI.PlaySound("Unit_Action_Build")
    HideButton()
end

local function Initialize()
    if m_Initialized then return end
    m_Initialized = true
    BuildLookupTables()

    if EnsureMounted(OnClearButtonClicked) then
        Controls.ClearDistrictFloodplainsGrid:SetHide(true)
    end

    Events.UnitSelectionChanged.Add(Refresh)
    Events.CitySelectionChanged.Add(Refresh)
    Events.UnitMoveComplete.Add(Refresh)
    Events.UnitMovementPointsChanged.Add(Refresh)
    Events.UnitMovementPointsCleared.Add(Refresh)
    Events.UnitMovementPointsRestored.Add(Refresh)
    Events.UnitChargesChanged.Add(Refresh)
    Events.UnitRemovedFromMap.Add(Refresh)
    Events.ResearchCompleted.Add(Refresh)
    Events.DistrictAddedToMap.Add(Refresh)
    Events.DistrictRemovedFromMap.Add(Refresh)
    if Events.WonderCompleted ~= nil then
        Events.WonderCompleted.Add(Refresh)
    end
    Events.FeatureRemovedFromMap.Add(Refresh)
    -- Events.PlotOwnershipChanged does not exist in this game build (nil); fall back to
    -- CityTileOwnershipChanged so Initialize() is never aborted half-way.
    if Events.PlotOwnershipChanged ~= nil then
        Events.PlotOwnershipChanged.Add(Refresh)
    elseif Events.CityTileOwnershipChanged ~= nil then
        Events.CityTileOwnershipChanged.Add(Refresh)
    end
    Events.LocalPlayerTurnBegin.Add(Refresh)
    Events.LocalPlayerTurnEnd.Add(HideButton)
    Events.LocalPlayerChanged.Add(Refresh)

    Refresh()
end

local function OnShutdown()
    if m_Initialized then
        m_Initialized = false
        Events.UnitSelectionChanged.Remove(Refresh)
        Events.CitySelectionChanged.Remove(Refresh)
        Events.UnitMoveComplete.Remove(Refresh)
        Events.UnitMovementPointsChanged.Remove(Refresh)
        Events.UnitMovementPointsCleared.Remove(Refresh)
        Events.UnitMovementPointsRestored.Remove(Refresh)
        Events.UnitChargesChanged.Remove(Refresh)
        Events.UnitRemovedFromMap.Remove(Refresh)
        Events.ResearchCompleted.Remove(Refresh)
        Events.DistrictAddedToMap.Remove(Refresh)
        Events.DistrictRemovedFromMap.Remove(Refresh)
        if Events.WonderCompleted ~= nil then
            Events.WonderCompleted.Remove(Refresh)
        end
        Events.FeatureRemovedFromMap.Remove(Refresh)
        if Events.PlotOwnershipChanged ~= nil then
            Events.PlotOwnershipChanged.Remove(Refresh)
        elseif Events.CityTileOwnershipChanged ~= nil then
            Events.CityTileOwnershipChanged.Remove(Refresh)
        end
        Events.LocalPlayerTurnBegin.Remove(Refresh)
        Events.LocalPlayerTurnEnd.Remove(HideButton)
        Events.LocalPlayerChanged.Remove(Refresh)
    end
    Events.LoadGameViewStateDone.Remove(Initialize)
    HideButton()

    local pStack = ContextPtr:LookUpControl("/InGame/UnitPanel/StandardActionsStack")
    if pStack ~= nil and Controls ~= nil and Controls.ClearDistrictFloodplainsGrid ~= nil then
        if Controls.ClearDistrictFloodplainsGrid:GetParent() == pStack then
            pcall(function() pStack:DestroyChild(Controls.ClearDistrictFloodplainsGrid) end)
            RefreshStackLayout()
        end
    end
    m_Mounted = false
end

local function OnInit(isReload)
    if isReload then
        Initialize()
    end
end

ContextPtr:SetInitHandler(OnInit)
ContextPtr:SetShutdown(OnShutdown)
Events.LoadGameViewStateDone.Add(Initialize)
