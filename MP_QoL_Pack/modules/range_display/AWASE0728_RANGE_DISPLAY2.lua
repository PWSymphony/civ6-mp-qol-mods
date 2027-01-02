-- ===========================================================================
-- AWASE0728_RANGE_DISPLAY2 (Unified MP Pack)
-- Uses shared RangeDisplay_Common + event-driven MinimapPanel flyout sync
-- (Zero per-frame flyout polling, shared GameEffects modifier scan cache)
-- ===========================================================================
include("InstanceManager")
include("RangeDisplay_Common")

local HEX_SIZE_SCALE = 0.2
local MAP_OPTIONS_PADDING = 70
local SPECIAL_SLOT_INDEX = 7
local SPECIAL_SLOT_OFFSET_Y = -12
local NORMAL_SLOT_OFFSET_Y = 0

local COLOR_RANGE_AREA = 0
local COLOR_RANGE_BONUS = 0

local localPlayerID = 0
local m_RangeHexIM = nil
local m_CheckBoxIM = nil
local m_HexInstanceData = {}
local m_checkedTypes = {}
local m_checkedCount = 0
local m_typeRanges = {}
local m_isPanelVisible = false
local m_clearAllActionId = -1
local m_optionDataList = {}
local m_typeToData = {}
local m_bonusRange = 0
local m_lastHexSize = 0
local m_wonderLocsByType = {}

local m_allUniqueDistricts = {}
local m_playerUniqueDistricts = {}
local m_baseToUnique = {}

local m_publishCompleteRegistered = false
local m_refreshDirty = false

function GetClearAllKeyText()
    local actionId = Input.GetActionId("Awase0728ClearAllRanges")
    if actionId then
        local gesture = Input.GetGestureDisplayString(actionId, 0)
        if gesture then return gesture end
    end
    return "H"
end

function UpdateCategoryText()
    local keyText = GetClearAllKeyText()
    local tooltip = Locale.Lookup("LOC_AWASE0728_RANGE_DISPLAY2_CATEGORY") .. "[NEWLINE]" .. keyText .. Locale.Lookup("LOC_AWASE0728_RANGE_DISPLAY2_CATEGORY_KEYBIND")
    Controls.RangeDisplayButton:SetToolTipString(tooltip)
end

function GetLocalPlayerTraits()
    local traits = {}
    local config = PlayerConfigurations[localPlayerID]
    if not config then return traits end

    local civType = config:GetCivilizationTypeName()
    local leaderType = config:GetLeaderTypeName()

    if civType then
        for row in GameInfo.CivilizationTraits() do
            if row.CivilizationType == civType then
                traits[row.TraitType] = true
            end
        end
    end

    if leaderType then
        for row in GameInfo.LeaderTraits() do
            if row.LeaderType == leaderType then
                traits[row.TraitType] = true
            end
        end
    end

    return traits
end

function BuildUniqueDistrictMaps()
    m_allUniqueDistricts = {}
    m_playerUniqueDistricts = {}
    m_baseToUnique = {}

    local uniqueToBase = RangeCommon_GetUniqueToBaseMap()
    local traits = GetLocalPlayerTraits()
    local hasTraits = next(traits) ~= nil

    for district in GameInfo.Districts() do
        local dt = district.DistrictType
        if dt and district.TraitType then
            m_allUniqueDistricts[dt] = true
            if hasTraits and traits[district.TraitType] then
                m_playerUniqueDistricts[dt] = true
            end
        end
    end

    for uniqueType in pairs(m_playerUniqueDistricts) do
        local base = uniqueToBase[uniqueType]
        if base then
            m_baseToUnique[base] = uniqueType
        end
    end
end

function AddDistrictOption(dt, name, seen)
    local rep = m_baseToUnique[dt]
    if rep then
        seen[dt] = true
        if not seen[rep] then
            seen[rep] = true
            local rng = RangeCommon_GetDistrictRange(rep)
            if rng > 0 then
                table.insert(m_optionDataList, {optType = rep, name = GameInfo.Districts[rep].Name, isDistrict = true, range = rng})
            end
        end
    elseif m_allUniqueDistricts[dt] and not m_playerUniqueDistricts[dt] then
        seen[dt] = true
    else
        local rng = RangeCommon_GetDistrictRange(dt)
        if rng > 0 then
            table.insert(m_optionDataList, {optType = dt, name = name, isDistrict = true, range = rng})
            seen[dt] = true
        end
    end
end

function ScanRangeOptions()
    m_optionDataList = {}
    m_typeRanges = {}
    m_typeToData = {}
    local seen = {}

    for district in GameInfo.Districts() do
        local dt = district.DistrictType
        if dt and not seen[dt] then
            AddDistrictOption(dt, district.Name, seen)
        end
    end

    for building in GameInfo.Buildings() do
        if building.IsWonder == true and building.BuildingType and not seen[building.BuildingType] then
            local rng = RangeCommon_GetBuildingRange(building.BuildingType)
            if rng > 0 then
                table.insert(m_optionDataList, {
                    optType = building.BuildingType,
                    name = building.Name,
                    isDistrict = false,
                    range = rng
                })
                seen[building.BuildingType] = true
            end
        end
    end

    for _, data in ipairs(m_optionDataList) do
        m_typeRanges[data.optType] = data.range
        m_typeToData[data.optType] = data
    end
end

function ClearAllRanges()
    m_HexInstanceData = {}
    if m_RangeHexIM then
        m_RangeHexIM:ResetInstances()
    end
    if Controls.RangeHexContainer then
        Controls.RangeHexContainer:SetHide(true)
    end
    TryUnregisterPublishComplete()
end

function UpdateHexSizes()
    if #m_HexInstanceData == 0 then return end
    local screenW = UIManager:GetScreenSizeVal()
    if not screenW then return end
    for _, data in ipairs(m_HexInstanceData) do
        local sz = RangeCommon_CalcHexScreenSize(data.plotX, data.plotY, screenW, HEX_SIZE_SCALE)
        data.marker:SetSizeX(sz)
        data.marker:SetSizeY(sz)
    end
end

function EnsurePublishCompleteRegistered()
    if m_publishCompleteRegistered then return end
    Events.GameCoreEventPublishComplete.Add(OnGameCorePublishComplete)
    m_publishCompleteRegistered = true
end

function TryUnregisterPublishComplete()
    -- Only keep GameCoreEventPublishComplete active when hexes are drawn or refresh is pending.
    if (not m_refreshDirty) and #m_HexInstanceData == 0 then
        if m_publishCompleteRegistered then
            Events.GameCoreEventPublishComplete.Remove(OnGameCorePublishComplete)
            m_publishCompleteRegistered = false
        end
    end
end

function RequestDeferredRefresh()
    if m_checkedCount == 0 then return end
    m_refreshDirty = true
    EnsurePublishCompleteRegistered()
end

function GetPlayerDistrictLocations(districtType)
    local locations = {}
    local info = GameInfo.Districts[districtType]
    if not info then return locations end
    local districtIndex = info.Index

    local pPlayer = Players[localPlayerID]
    if not pPlayer then return locations end

    local pCities = pPlayer:GetCities()
    if not pCities then return locations end

    for _, pCity in pCities:Members() do
        local pDistricts = pCity:GetDistricts()
        if pDistricts then
            local pDistrict = pDistricts:GetDistrict(districtIndex)
            if pDistrict then
                table.insert(locations, {x = pDistrict:GetX(), y = pDistrict:GetY()})
            end
        end
    end

    return locations
end

function AddWonderLoc(buildingType, x, y)
    local list = m_wonderLocsByType[buildingType]
    if not list then list = {}; m_wonderLocsByType[buildingType] = list end
    table.insert(list, {x = x, y = y})
end

function ScanWonderLocations()
    m_wonderLocsByType = {}

    local pPlayer = Players[localPlayerID]
    if not pPlayer then return end

    local pCities = pPlayer:GetCities()
    if not pCities then return end

    local wonderDistrictIndex = GameInfo.Districts["DISTRICT_WONDER"].Index

    for _, pCity in pCities:Members() do
        local pDistricts = pCity:GetDistricts()
        if pDistricts then
            for _, district in pDistricts:Members() do
                if district:GetType() == wonderDistrictIndex then
                    local x = district:GetX()
                    local y = district:GetY()
                    local plotID = Map.GetPlotIndex(x, y)

                    local pCityBuildings = pCity:GetBuildings()
                    if pCityBuildings then
                        local buildingTypes = pCityBuildings:GetBuildingsAtLocation(plotID)
                        if buildingTypes then
                            for _, buildingType in ipairs(buildingTypes) do
                                local building = GameInfo.Buildings[buildingType]
                                if building and building.IsWonder and m_typeRanges[building.BuildingType] then
                                    AddWonderLoc(building.BuildingType, x, y)
                                end
                            end
                        end
                    end

                    local pBuildQueue = pCity:GetBuildQueue()
                    if pBuildQueue then
                        local constructionTypes = pBuildQueue:GetConstructionsAtLocation(plotID)
                        if constructionTypes then
                            for _, buildingKey in ipairs(constructionTypes) do
                                local building = GameInfo.Buildings[buildingKey]
                                if building and building.IsWonder and m_typeRanges[building.BuildingType] then
                                    AddWonderLoc(building.BuildingType, x, y)
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

function RefreshAllRanges()
    ClearAllRanges()
    if m_checkedCount == 0 then return end

    m_bonusRange = RangeCommon_GetRegionalRangeBonus(localPlayerID)

    local hasWonderChecked = false
    for optType, isChecked in pairs(m_checkedTypes) do
        if isChecked then
            local data = m_typeToData[optType]
            if data and not data.isDistrict then
                hasWonderChecked = true
                break
            end
        end
    end
    if hasWonderChecked then
        ScanWonderLocations()
    end

    local screenW = UIManager:GetScreenSizeVal()
    local addedCount = 0
    local coveredTiles = {}

    local function GetLocs(optType)
        local data = m_typeToData[optType]
        if data then
            if data.isDistrict then
                return GetPlayerDistrictLocations(optType)
            else
                return m_wonderLocsByType[optType] or {}
            end
        end
        return {}
    end

    local function Render(locations, range, color)
        local count = 0
        for _, loc in ipairs(locations) do
            local hexes = RangeCommon_GetHexesInRange(loc.x, loc.y, range)
            for _, hexIndex in ipairs(hexes) do
                local hexPlot = Map.GetPlotByIndex(hexIndex)
                if hexPlot then
                    if (hexPlot:GetX() ~= loc.x or hexPlot:GetY() ~= loc.y) and not coveredTiles[hexIndex] then
                        local instance = m_RangeHexIM:GetInstance()
                        if instance then
                            local wx, wy, wz = UI.GridToWorld(hexPlot:GetX(), hexPlot:GetY())
                            instance.Anchor:SetWorldPositionVal(wx, wy, wz)

                            local sz = RangeCommon_CalcHexScreenSize(hexPlot:GetX(), hexPlot:GetY(), screenW, HEX_SIZE_SCALE)
                            instance.HexMarker:SetSizeX(sz)
                            instance.HexMarker:SetSizeY(sz)
                            instance.HexMarker:SetColor(color)
                            instance.HexMarker:SetHide(false)
                            table.insert(m_HexInstanceData, {
                                marker = instance.HexMarker,
                                plotX = hexPlot:GetX(),
                                plotY = hexPlot:GetY()
                            })
                            coveredTiles[hexIndex] = true
                            count = count + 1
                        end
                    end
                end
            end
        end
        return count
    end

    for optType, isChecked in pairs(m_checkedTypes) do
        if isChecked then
            local baseRange = m_typeRanges[optType] or 0
            if baseRange > 0 then
                addedCount = addedCount + Render(GetLocs(optType), baseRange, COLOR_RANGE_AREA)
            end
        end
    end

    if m_bonusRange > 0 then
        for optType, isChecked in pairs(m_checkedTypes) do
            if isChecked and RangeCommon_HasRegionalRangeBonusDistrict(optType) then
                local baseRange = m_typeRanges[optType] or 0
                local totalRange = baseRange + m_bonusRange
                if totalRange > baseRange then
                    addedCount = addedCount + Render(GetLocs(optType), totalRange, COLOR_RANGE_BONUS)
                end
            end
        end
    end

    if addedCount > 0 then
        Controls.RangeHexContainer:SetHide(false)
        EnsurePublishCompleteRegistered()
    else
        Controls.RangeHexContainer:SetHide(true)
        TryUnregisterPublishComplete()
    end
end

function CreateCheckboxes()
    m_CheckBoxIM:ResetInstances()

    for _, data in ipairs(m_optionDataList) do
        local instance = m_CheckBoxIM:GetInstance()
        local locName = Locale.Lookup(data.name)
        instance.ToggleButton:GetTextButton():SetText(locName)

        instance.ToggleButton:RegisterCallback(Mouse.eLClick, function()
            local wasChecked = m_checkedTypes[data.optType] or false
            local nowChecked = instance.ToggleButton:IsChecked()
            if not wasChecked and nowChecked then
                m_checkedCount = m_checkedCount + 1
            elseif wasChecked and not nowChecked then
                m_checkedCount = m_checkedCount - 1
            end
            m_checkedTypes[data.optType] = nowChecked
            RefreshAllRanges()
        end)

        instance.ToggleButton:SetCheck(m_checkedTypes[data.optType] or false)
    end

    local ITEM_HEIGHT = 22
    local _, screenY = UIManager:GetScreenSizeVal()
    local contentH = #m_optionDataList * ITEM_HEIGHT
    local maxPanelH = math.floor(screenY * 0.5)
    local panelH = contentH > maxPanelH and maxPanelH or (contentH + MAP_OPTIONS_PADDING)
    Controls.RangePanel:SetSizeY(panelH)
end

function HideRangePanel()
    if m_isPanelVisible then
        Controls.RangePanel:SetHide(true)
        m_isPanelVisible = false
        Controls.RangeDisplayButton:SetSelected(false)
    end
end

function ToggleRangePanel()
    if Controls.RangePanel:IsHidden() then
        CreateCheckboxes()
    end
    Controls.RangePanel:SetHide(not Controls.RangePanel:IsHidden())
    m_isPanelVisible = not Controls.RangePanel:IsHidden()
    Controls.RangeDisplayButton:SetSelected(m_isPanelVisible)

    if m_isPanelVisible then
        local bx, by = Controls.RangeDisplayButton:GetScreenOffset()
        local minimapImg = ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage")
        if minimapImg then
            local px, py = minimapImg:GetScreenOffset()
            Controls.RangePanel:SetOffsetVal(bx - px - 9, 48)
        end
        -- Event-driven coordination with integrated MinimapPanel (zero polling).
        LuaEvents.MPPack_CloseMinimapFlyouts()
    end
end

function OnBuildingAdded(plotX, plotY, buildingType, playerID)
    if playerID ~= localPlayerID then return end
    local info = GameInfo.Buildings[buildingType]
    if info and info.IsWonder == true and m_typeRanges[info.BuildingType] and m_checkedTypes[info.BuildingType] then
        RequestDeferredRefresh()
    end
end

function OnBuildingRemoved(plotX, plotY, buildingType, playerID)
    if playerID ~= localPlayerID then return end
    local info = GameInfo.Buildings[buildingType]
    if info and info.IsWonder == true and m_typeRanges[info.BuildingType] and m_checkedTypes[info.BuildingType] then
        RequestDeferredRefresh()
    end
end

function OnDistrictChanged(playerID, ...)
    if playerID ~= localPlayerID then return end
    RequestDeferredRefresh()
end

function OnInfluenceGiven(citystateID, playerID)
    if playerID == localPlayerID then
        RangeCommon_MarkBonusDirty()
        RequestDeferredRefresh()
    end
end

function OnLocalPlayerTurnBegin()
    RangeCommon_MarkBonusDirty()
    if m_checkedCount > 0 then
        RequestDeferredRefresh()
    end
end

function OnLocalPlayerChanged()
    localPlayerID = Game.GetLocalPlayer()
    RangeCommon_MarkBonusDirty()
    m_checkedTypes = {}
    m_checkedCount = 0
    m_refreshDirty = false
    ClearAllRanges()
    HideRangePanel()
    if localPlayerID ~= nil and localPlayerID >= 0 then
        BuildUniqueDistrictMaps()
        ScanRangeOptions()
    end
end

function OnClearAllRanges(actionId)
    if actionId == m_clearAllActionId then
        for optType, isChecked in pairs(m_checkedTypes) do
            if isChecked then
                m_checkedTypes[optType] = false
                m_checkedCount = m_checkedCount - 1
            end
        end
        m_refreshDirty = false
        ClearAllRanges()
        if m_isPanelVisible then
            CreateCheckboxes()
        end
    end
end

function OnGameCorePublishComplete()
    if m_refreshDirty then
        m_refreshDirty = false
        RefreshAllRanges()
    end

    if #m_HexInstanceData == 0 then
        TryUnregisterPublishComplete()
        return
    end
    local screenW = UIManager:GetScreenSizeVal()
    if not screenW then return end
    local hexSize = RangeCommon_CalcHexScreenSize(0, 0, screenW, HEX_SIZE_SCALE)
    if hexSize ~= m_lastHexSize then
        m_lastHexSize = hexSize
        UpdateHexSizes()
    end
end

function ApplySlotOffsetY()
    local optsStack = Controls.RangeDisplayButton:GetParent()
    if not optsStack then return end
    local children = optsStack:GetChildren()
    if not children then return end

    local slotIndex = 0
    for i, child in ipairs(children) do
        if child == Controls.RangeDisplayButton then
            slotIndex = i
            break
        end
    end

    local offsetY = (slotIndex == SPECIAL_SLOT_INDEX) and SPECIAL_SLOT_OFFSET_Y or NORMAL_SLOT_OFFSET_Y
    Controls.RangeDisplayButton:SetOffsetVal(0, offsetY)
end

function OnInit(isReload)
    if isReload then
        m_HexInstanceData = {}
        m_checkedTypes = {}
        m_checkedCount = 0
        ClearAllRanges()
    end
end

function OnShutdown()
    if m_publishCompleteRegistered then
        Events.GameCoreEventPublishComplete.Remove(OnGameCorePublishComplete)
        m_publishCompleteRegistered = false
    end
    ClearAllRanges()
    Events.LoadGameViewStateDone.Remove(Initialize)
    Events.InputActionTriggered.Remove(OnClearAllRanges)
    Events.InputGestureRecorded.Remove(UpdateCategoryText)
    Events.DistrictAddedToMap.Remove(OnDistrictChanged)
    Events.DistrictRemovedFromMap.Remove(OnDistrictChanged)
    Events.BuildingAddedToMap.Remove(OnBuildingAdded)
    if Events.BuildingRemovedFromMap ~= nil then
        Events.BuildingRemovedFromMap.Remove(OnBuildingRemoved)
    end
    Events.InfluenceGiven.Remove(OnInfluenceGiven)
    Events.LocalPlayerTurnBegin.Remove(OnLocalPlayerTurnBegin)
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged)
    LuaEvents.MPPack_MinimapFlyoutOpened.Remove(HideRangePanel)

    local parent = ContextPtr:LookUpControl("/InGame/WorldViewControls")
    if parent and Controls.RangeHexContainer then
        parent:DestroyChild(Controls.RangeHexContainer)
    end
    local optsStack = ContextPtr:LookUpControl("/InGame/MinimapPanel/OptionsStack")
        or ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage/OptionsStack")
    if optsStack and Controls.RangeDisplayButton then
        optsStack:DestroyChild(Controls.RangeDisplayButton)
    end
    local minimapImg = ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage")
    if minimapImg and Controls.RangePanel then
        minimapImg:DestroyChild(Controls.RangePanel)
    end
    RangeCommon_Cleanup()
end

function Initialize()
    localPlayerID = Game.GetLocalPlayer()
    RangeCommon_EnsureReplacesMap()
    BuildUniqueDistrictMaps()

    local parent = ContextPtr:LookUpControl("/InGame/WorldViewControls")
    if parent then
        Controls.RangeHexContainer:ChangeParent(parent)
    end

    m_RangeHexIM = InstanceManager:new("RangeHexInstance", "Anchor", Controls.RangeHexContainer)
    m_CheckBoxIM = InstanceManager:new("RangeCheckBoxInstance", "ToggleButton", Controls.RangeOptionStack)

    local optsStack = ContextPtr:LookUpControl("/InGame/MinimapPanel/OptionsStack")
        or ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage/OptionsStack")
    if optsStack then
        Controls.RangeDisplayButton:ChangeParent(optsStack)
        ApplySlotOffsetY()
        local function SlotCheckOnce()
            ApplySlotOffsetY()
            Events.GameCoreEventPublishComplete.Remove(SlotCheckOnce)
        end
        Events.GameCoreEventPublishComplete.Add(SlotCheckOnce)
    end

    local minimapImg = ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage")
    if minimapImg then
        Controls.RangePanel:ChangeParent(minimapImg)
    end

    Controls.RangeDisplayButton:RegisterCallback(Mouse.eLClick, ToggleRangePanel)

    m_clearAllActionId = Input.GetActionId("Awase0728ClearAllRanges")
    if m_clearAllActionId and m_clearAllActionId >= 0 then
        Events.InputActionTriggered.Add(OnClearAllRanges)
    end

    Events.InputGestureRecorded.Add(UpdateCategoryText)
    UpdateCategoryText()

    Events.DistrictAddedToMap.Add(OnDistrictChanged)
    Events.DistrictRemovedFromMap.Add(OnDistrictChanged)
    Events.BuildingAddedToMap.Add(OnBuildingAdded)
    if Events.BuildingRemovedFromMap ~= nil then
        Events.BuildingRemovedFromMap.Add(OnBuildingRemoved)
    end
    Events.InfluenceGiven.Add(OnInfluenceGiven)
    Events.LocalPlayerTurnBegin.Add(OnLocalPlayerTurnBegin)
    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged)
    LuaEvents.MPPack_MinimapFlyoutOpened.Add(HideRangePanel)

    ScanRangeOptions()

    COLOR_RANGE_AREA = UI.GetColorValue("COLOR_TECH_BLUE")
    COLOR_RANGE_BONUS = UI.GetColorValue("COLOR_CHARMING_APPEAL")
end

ContextPtr:SetInitHandler(OnInit)
ContextPtr:SetShutdown(OnShutdown)
Events.LoadGameViewStateDone.Add(Initialize)
