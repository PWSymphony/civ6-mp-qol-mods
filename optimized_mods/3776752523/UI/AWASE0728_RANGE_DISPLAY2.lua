-- AWASE0728_RANGE_DISPLAY2
-- Author: Awase
-- DateCreated: 7/28/2026 2:01:36 AM
--------------------------------------------------------------
include("InstanceManager")

-- ===========================================================================
-- 常量
-- ===========================================================================
local DEFAULT_HEX_SIZE = 52
local HEX_SIZE_SCALE = 0.2
local MAP_OPTIONS_PADDING = 70

-- 小地图第7个按钮需要上移的 Y 偏移（避开小地图按钮）
local SPECIAL_SLOT_INDEX = 7
local SPECIAL_SLOT_OFFSET_Y = -12
local NORMAL_SLOT_OFFSET_Y = 0

-- ===========================================================================
-- 配置表
-- ===========================================================================
local CUSTOM_RANGE_OVERRIDES = {
    ["BUILDING_TEMPLE_ARTEMIS"] = 4,
    ["BUILDING_STATUE_LIBERTY"] = 6,
}

local REGIONAL_RANGE_BONUS_MODIFIERS = {
    "MINOR_CIV_MEXICO_CITY_REGIONAL_RANGE_BONUS",
    "MINOR_CIV_TORONTO_REGIONAL_RANGE_BONUS",
}
local REGIONAL_RANGE_BONUS_DISTRICTS = {
    ["DISTRICT_INDUSTRIAL_ZONE"] = true,
    ["DISTRICT_ENTERTAINMENT_COMPLEX"] = true,
    ["DISTRICT_WATER_ENTERTAINMENT_COMPLEX"] = true,
}
local REGIONAL_RANGE_BONUS_AMOUNT = 3

-- ===========================================================================
-- 图层颜色（Initialize 中赋值）
-- ===========================================================================
local COLOR_RANGE_AREA = 0
local COLOR_RANGE_BONUS = 0

-- ===========================================================================
-- 成员变量
-- ===========================================================================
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
local m_rangeCache = {}
local m_bonusRange = 0
local m_bonusRangeDirty = true
local m_lastHexSize = 0
local m_wonderLocsByType = {}

-- 特色区域判定数据（Initialize 中构建）
local m_allUniqueDistricts = {}     -- 所有特色区域
local m_playerUniqueDistricts = {}  -- 本地玩家拥有的特色区域
local m_uniqueToBase = {}           -- 特色区域 -> 取代的基础区域
local m_baseToUnique = {}           -- 基础区域 -> 本地玩家拥有的特色区域

-- ===========================================================================
-- 动态快捷键文本
-- ===========================================================================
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

-- ===========================================================================
-- 查询建筑/奇观的辐射范围
-- ===========================================================================
function GetEffectRangeForBuilding(buildingType)
    if m_rangeCache[buildingType] then
        return m_rangeCache[buildingType]
    end

    local customRange = CUSTOM_RANGE_OVERRIDES[buildingType]
    if customRange and customRange > 0 then
        m_rangeCache[buildingType] = customRange
        return customRange
    end

    local maxRange = 0
    local building = GameInfo.Buildings[buildingType]
    if building and building.RegionalRange then
        local rng = building.RegionalRange
        if rng and rng > maxRange and rng < 99 then
            maxRange = rng
        end
    end

    m_rangeCache[buildingType] = maxRange
    return maxRange
end

-- ===========================================================================
-- 获取区域的最大辐射范围（检查该区域下所有建筑）
-- ===========================================================================
function GetEffectRangeForDistrict(districtType)
    if m_rangeCache[districtType] then
        return m_rangeCache[districtType]
    end

    local customRange = CUSTOM_RANGE_OVERRIDES[districtType]
    if customRange and customRange > 0 then
        m_rangeCache[districtType] = customRange
        return customRange
    end

    -- 若该区域是取代基础区域的特色区域
    local queryDistrict = districtType
    local replacesResult = DB.Query(string.format(
        "SELECT ReplacesDistrictType FROM DistrictReplaces WHERE CivUniqueDistrictType = '%s'",
        districtType
    ))
    if replacesResult and replacesResult[1] and replacesResult[1].ReplacesDistrictType then
        queryDistrict = replacesResult[1].ReplacesDistrictType
    end

    local maxRange = 0
    local query = string.format(
        "SELECT BuildingType FROM Buildings WHERE PrereqDistrict = '%s'",
        queryDistrict
    )

    local results = DB.Query(query)
    if results then
        for _, row in ipairs(results) do
            local rng = GetEffectRangeForBuilding(row.BuildingType)
            if rng > maxRange then
                maxRange = rng
            end
        end
    end

    m_rangeCache[districtType] = maxRange
    return maxRange
end

-- ===========================================================================
-- 检查本地玩家是否拥有区域辐射范围加成（墨西哥城/多伦多）
-- ===========================================================================
function CheckRegionalRangeBonus()
    if not m_bonusRangeDirty then
        return
    end
    m_bonusRangeDirty = false
    m_bonusRange = 0

    if localPlayerID == nil or localPlayerID < 0 then
        return
    end

    local allModifiers = GameEffects.GetModifiers()
    if not allModifiers then
        return
    end

    for _, modID in ipairs(allModifiers) do
        local modDef = GameEffects.GetModifierDefinition(modID)
        if modDef and modDef.Id then
            for _, target in ipairs(REGIONAL_RANGE_BONUS_MODIFIERS) do
                if modDef.Id == target then
                    local owner = GameEffects.GetModifierOwner(modID)
                    if GameEffects.GetObjectsPlayerId(owner) == localPlayerID then
                        m_bonusRange = REGIONAL_RANGE_BONUS_AMOUNT
                        return
                    end
                end
            end
        end
    end
end

-- ===========================================================================
-- 获取本地玩家文明/领袖的所有 Trait
-- ===========================================================================
function GetLocalPlayerTraits()
    local traits = {}
    local config = PlayerConfigurations[localPlayerID]
    if not config then
        return traits
    end

    local civType = config:GetCivilizationTypeName()
    local leaderType = config:GetLeaderTypeName()

    if civType then
        local rows = DB.Query(string.format(
            "SELECT TraitType FROM CivilizationTraits WHERE CivilizationType = '%s'", civType))
        if rows then
            for _, row in ipairs(rows) do
                traits[row.TraitType] = true
            end
        end
    end

    if leaderType then
        local rows = DB.Query(string.format(
            "SELECT TraitType FROM LeaderTraits WHERE LeaderType = '%s'", leaderType))
        if rows then
            for _, row in ipairs(rows) do
                traits[row.TraitType] = true
            end
        end
    end

    return traits
end

-- ===========================================================================
-- 构建特色区域判定数据：哪些特色区域被本地玩家拥有，以及取代关系
-- ===========================================================================
function BuildUniqueDistrictMaps()
    m_allUniqueDistricts = {}
    m_playerUniqueDistricts = {}
    m_uniqueToBase = {}
    m_baseToUnique = {}

    -- 取代关系：DistrictReplaces 中的特色区域取代基础区域（用于面板原位替换）
    local replaces = DB.Query("SELECT CivUniqueDistrictType, ReplacesDistrictType FROM DistrictReplaces")
    if replaces then
        for _, row in ipairs(replaces) do
            m_uniqueToBase[row.CivUniqueDistrictType] = row.ReplacesDistrictType
        end
    end

    -- 特色区域：Districts.TraitType 有值即为特色区域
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

    -- 基础区域 -> 玩家拥有的特色区域（用于面板原位替换）
    for uniqueType in pairs(m_playerUniqueDistricts) do
        local base = m_uniqueToBase[uniqueType]
        if base then
            m_baseToUnique[base] = uniqueType
        end
    end
end

-- 将取代工业区/娱乐中心/水上娱乐中心的特色区域动态加入加成适用范围
function BuildRegionalRangeBonusDistricts()
    local results = DB.Query("SELECT CivUniqueDistrictType, ReplacesDistrictType FROM DistrictReplaces")
    if not results then
        return
    end
    for _, row in ipairs(results) do
        if REGIONAL_RANGE_BONUS_DISTRICTS[row.ReplacesDistrictType] then
            REGIONAL_RANGE_BONUS_DISTRICTS[row.CivUniqueDistrictType] = true
        end
    end
end

-- 单个区域条目：处理特色区域取代基础区域的原位替换，过滤非本地玩家的特色区域
function AddDistrictOption(dt, name, seen)
    local rep = m_baseToUnique[dt]
    if rep then
        seen[dt] = true
        if not seen[rep] then
            seen[rep] = true

            local rng = GetEffectRangeForDistrict(rep)
            if rng > 0 then
                table.insert(m_optionDataList, {optType = rep, name = GameInfo.Districts[rep].Name, isDistrict = true, range = rng})
            end
        end

    elseif m_allUniqueDistricts[dt] and not m_playerUniqueDistricts[dt] then
        seen[dt] = true
    else
        local rng = GetEffectRangeForDistrict(dt)
        if rng > 0 then
            table.insert(m_optionDataList, {optType = dt, name = name, isDistrict = true, range = rng})

            seen[dt] = true
        end
    end
end

-- ===========================================================================
-- 扫描数据库：找出所有有辐射范围的区域和奇观
-- ===========================================================================
function ScanRangeOptions()
    m_optionDataList = {}
    local seen = {}

    for district in GameInfo.Districts() do
        local dt = district.DistrictType
        if dt and not seen[dt] then
            AddDistrictOption(dt, district.Name, seen)
        end
    end

    for building in GameInfo.Buildings() do
        if building.IsWonder == true and building.BuildingType and not seen[building.BuildingType] then
            local rng = GetEffectRangeForBuilding(building.BuildingType)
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

    -- 分配颜色和索引
    for _, data in ipairs(m_optionDataList) do
        m_typeRanges[data.optType] = data.range
        m_typeToData[data.optType] = data
    end
end

-- ===========================================================================
-- 根据屏幕位置计算格子像素尺寸
-- ===========================================================================
function CalcHexScreenSize(plotX, plotY, screenW)
    local sx = UI.GetNormalizedScreenPosFromPlotCoord(plotX, plotY)
    local sx2 = UI.GetNormalizedScreenPosFromPlotCoord(plotX + 1, plotY)
    if sx and sx2 and screenW then
        return math.floor(math.abs(sx2 - sx) * screenW * HEX_SIZE_SCALE + 0.5)
    end
    return DEFAULT_HEX_SIZE
end

-- ===========================================================================
-- 获取指定范围内的所有格子索引
-- ===========================================================================
function GetHexesInRange(plotX, plotY, range)
    local hexes = {}
    local hexSet = {}
    if range <= 0 then
        return hexes
    end

    local centerPlot = Map.GetPlot(plotX, plotY)
    if centerPlot then
        table.insert(hexes, centerPlot:GetIndex())
        hexSet[centerPlot:GetIndex()] = true
    end

    for ring = 1, range do
        local ringPlots = Map.GetNeighborPlots(plotX, plotY, ring)
        if ringPlots then
            for i, plot in ipairs(ringPlots) do
                if plot then
                    local idx = plot:GetIndex()
                    if not hexSet[idx] then
                        table.insert(hexes, idx)
                        hexSet[idx] = true
                    end
                end
            end
        end
    end

    return hexes
end

-- ===========================================================================
-- 清除所有范围显示
-- ===========================================================================
function ClearAllRanges()
    m_HexInstanceData = {}
    if m_RangeHexIM then
        m_RangeHexIM:ResetInstances()
    end
    Controls.RangeHexContainer:SetHide(true)
    TryUnregisterPublishComplete()
end

-- ===========================================================================
-- 缩放变化时更新所有图层尺寸
-- ===========================================================================
function UpdateHexSizes()
    if #m_HexInstanceData == 0 then
        return
    end
    local screenW = UIManager:GetScreenSizeVal()
    if not screenW then
        return
    end
    for _, data in ipairs(m_HexInstanceData) do
        local sz = CalcHexScreenSize(data.plotX, data.plotY, screenW)
        data.marker:SetSizeX(sz)
        data.marker:SetSizeY(sz)
    end
end

-- ===========================================================================
-- GameCoreEventPublishComplete 注册管理（按需注册）
-- ===========================================================================
local m_publishCompleteRegistered = false

function EnsurePublishCompleteRegistered()
    if m_publishCompleteRegistered then return end
    Events.GameCoreEventPublishComplete.Add(OnGameCorePublishComplete)
    m_publishCompleteRegistered = true
end

function TryUnregisterPublishComplete()
    -- 当面板关闭且无范围显示时移除
    if not m_isPanelVisible and #m_HexInstanceData == 0 then
        if m_publishCompleteRegistered then
            Events.GameCoreEventPublishComplete.Remove(OnGameCorePublishComplete)
            m_publishCompleteRegistered = false
        end
    end
end

-- ===========================================================================
-- 延迟刷新：游戏事件只设脏标记，下帧统一刷新
-- ===========================================================================
local m_refreshDirty = false

function RequestDeferredRefresh()
    if m_checkedCount == 0 then
        return
    end
    m_refreshDirty = true
    EnsurePublishCompleteRegistered()
end

-- ===========================================================================
-- 获取本地玩家所有城市中指定区域类型的坐标
-- ===========================================================================
function GetPlayerDistrictLocations(districtType)
    local locations = {}
    local districtIndex = GameInfo.Districts[districtType].Index

    local pPlayer = Players[localPlayerID]
    if not pPlayer then
        return locations
    end

    local pCities = pPlayer:GetCities()
    if not pCities then
        return locations
    end

    for i, pCity in pCities:Members() do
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

-- ===========================================================================
-- 每次刷新统一扫描一次奇观地基（Members 全量遍历）
-- ===========================================================================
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

                    -- 单元格的奇观已建成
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

                    -- 单元格的奇观尚未建成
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

-- ===========================================================================
-- 刷新所有已勾选类型的范围显示
-- ===========================================================================
function RefreshAllRanges()
    ClearAllRanges()

    if m_checkedCount == 0 then
        return
    end

    -- 有勾选奇观时才扫描奇观地基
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
            local hexes = GetHexesInRange(loc.x, loc.y, range)
            for _, hexIndex in ipairs(hexes) do
                local hexPlot = Map.GetPlotByIndex(hexIndex)
                if hexPlot then
                    if (hexPlot:GetX() ~= loc.x or hexPlot:GetY() ~= loc.y) and not coveredTiles[hexIndex] then
                        local instance = m_RangeHexIM:GetInstance()
                        if instance then
                            local wx, wy, wz = UI.GridToWorld(hexPlot:GetX(), hexPlot:GetY())
                            instance.Anchor:SetWorldPositionVal(wx, wy, wz)

                            local sz = CalcHexScreenSize(hexPlot:GetX(), hexPlot:GetY(), screenW)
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

    -- 确保 COLOR_RANGE_AREA 优先于 COLOR_RANGE_BONUS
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
            if isChecked and REGIONAL_RANGE_BONUS_DISTRICTS[optType] then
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

-- ===========================================================================
-- 创建筛选 CheckBox
-- ===========================================================================
function CreateCheckboxes()
    m_CheckBoxIM:ResetInstances()

    for _, data in ipairs(m_optionDataList) do
        local instance = m_CheckBoxIM:GetInstance()
        local locName = Locale.Lookup(data.name)
        instance.ToggleButton:GetTextButton():SetText(locName)

        -- 点击回调（维护 m_checkedCount 计数器）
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

        -- 恢复勾选状态
        instance.ToggleButton:SetCheck(m_checkedTypes[data.optType] or false)
    end

    -- 动态面板高度
    local ITEM_HEIGHT = 22
    local _, screenY = UIManager:GetScreenSizeVal()
    local contentH = #m_optionDataList * ITEM_HEIGHT
    local maxPanelH = math.floor(screenY * 0.5)
    local panelH = 0
    if contentH > maxPanelH then
        panelH = maxPanelH
    else
        panelH = contentH + MAP_OPTIONS_PADDING
    end
    Controls.RangePanel:SetSizeY(panelH)
end

-- ===========================================================================
-- 切换筛选面板显隐
-- ===========================================================================
function ToggleRangePanel()
    if Controls.RangePanel:IsHidden() then
        CreateCheckboxes()
    end
    Controls.RangePanel:SetHide(not Controls.RangePanel:IsHidden())
    m_isPanelVisible = not Controls.RangePanel:IsHidden()
    Controls.RangeDisplayButton:SetSelected(m_isPanelVisible)

    -- 注册/移除 GameCoreEventPublishComplete（按需注册）
    if m_isPanelVisible then
        EnsurePublishCompleteRegistered()
    else
        TryUnregisterPublishComplete()
    end

    -- 动态对齐面板
    if m_isPanelVisible then
        local bx, by = Controls.RangeDisplayButton:GetScreenOffset()
        local px, py = ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage"):GetScreenOffset()
        local panelH = Controls.RangePanel:GetSizeY()
        if not panelH or panelH <= 0 then
            panelH = #m_optionDataList * 22 + MAP_OPTIONS_PADDING
        end
        local offsetX = bx - px - 9
        local offsetY = 48
        Controls.RangePanel:SetOffsetVal(offsetX, offsetY)
    end

    -- 面板展开时关闭其他小地图面板
    if m_isPanelVisible then
        local flyoutIds = {"MapOptions", "Lens", "MapPinList", "MapSearch"}
        for _, id in ipairs(flyoutIds) do
            local panel = ContextPtr:LookUpControl("/InGame/MinimapPanel/" .. id .. "Panel")
            local btn  = ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage/OptionsStack/" .. id .. "Button")
            if panel and not panel:IsHidden() then
                panel:SetHide(true)
                if btn then btn:SetSelected(false) end
            end
        end
    end
end

-- ===========================================================================
-- 事件处理器
-- ===========================================================================
function OnBuildingAdded(plotX, plotY, buildingType, playerID)
    if playerID ~= localPlayerID then
        return
    end
    local info = GameInfo.Buildings[buildingType]
    if not info then
        return
    end
    if info.IsWonder == true and m_typeRanges[info.BuildingType] then
        if m_checkedTypes[info.BuildingType] then
            RequestDeferredRefresh()
        end
    end
end

function OnBuildingRemoved(plotX, plotY, buildingType, playerID)
    if playerID ~= localPlayerID then
        return
    end
    local info = GameInfo.Buildings[buildingType]
    if info and info.IsWonder == true and m_typeRanges[info.BuildingType] then
        if m_checkedTypes[info.BuildingType] then
            RequestDeferredRefresh()
        end
    end
end

function OnDistrictChanged(playerID, ...)
    if playerID ~= localPlayerID then
        return
    end
    RequestDeferredRefresh()
end

function OnInfluenceGiven(citystateID, playerID)
    if playerID == localPlayerID then
        m_bonusRangeDirty = true
        RequestDeferredRefresh()
    end
end

function OnLocalPlayerTurnBegin()
    m_bonusRangeDirty = true
    if m_checkedCount > 0 then
        RequestDeferredRefresh()
    end
end

function OnLocalPlayerChanged()
    localPlayerID = Game.GetLocalPlayer()
    m_bonusRangeDirty = true
    m_checkedTypes = {}
    m_checkedCount = 0
    m_refreshDirty = false
    ClearAllRanges()
    if localPlayerID ~= nil and localPlayerID >= 0 then
        BuildUniqueDistrictMaps()
        ScanRangeOptions()
        CheckRegionalRangeBonus()
    end
    if m_isPanelVisible then
        Controls.RangePanel:SetHide(true)
        m_isPanelVisible = false
        Controls.RangeDisplayButton:SetSelected(false)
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
        ClearAllRanges()
        m_refreshDirty = false
        if m_isPanelVisible then
            CreateCheckboxes()
        end
    end
end

function OnGameCorePublishComplete()
    -- 当任何 minimap flyout 面板展开时，关闭 mod 面板
    if m_isPanelVisible then
        local flyoutIds = {"MapOptions", "Lens", "MapPinList", "MapSearch"}
        for _, id in ipairs(flyoutIds) do
            local panel = ContextPtr:LookUpControl("/InGame/MinimapPanel/" .. id .. "Panel")
            if panel and not panel:IsHidden() then
                Controls.RangePanel:SetHide(true)
                m_isPanelVisible = false
                Controls.RangeDisplayButton:SetSelected(false)
                break
            end
        end
    end

    -- 延迟刷新：合并同回合多次事件，下帧统一刷新
    if m_refreshDirty then
        m_refreshDirty = false
        CheckRegionalRangeBonus()
        RefreshAllRanges()
    end

    if #m_HexInstanceData == 0 then
        return
    end
    local screenW = UIManager:GetScreenSizeVal()
    if not screenW then
        return
    end
    local hexSize = CalcHexScreenSize(0, 0, screenW)
    if hexSize ~= m_lastHexSize then
        m_lastHexSize = hexSize
        UpdateHexSizes()
    end
end

-- ===========================================================================
-- 判断本按钮在 OptionsStack 中的序号，并据此设置 offsetY
-- 第7个按钮下方有小地图按钮，需要上移；其余位置保持 0
-- ===========================================================================
function ApplySlotOffsetY()
    local optsStack = Controls.RangeDisplayButton:GetParent()
    if not optsStack then
        return
    end

    local children = optsStack:GetChildren()
    if not children then
        return
    end

    local slotIndex = 0
    for i, child in ipairs(children) do
        if child == Controls.RangeDisplayButton then
            slotIndex = i
            break
        end
    end

    local offsetY = NORMAL_SLOT_OFFSET_Y
    if slotIndex == SPECIAL_SLOT_INDEX then
        offsetY = SPECIAL_SLOT_OFFSET_Y
    end

    Controls.RangeDisplayButton:SetOffsetVal(0, offsetY)
end

-- ===========================================================================
-- 生命周期
-- ===========================================================================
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
    Events.BuildingRemovedFromMap.Remove(OnBuildingRemoved)
    Events.InfluenceGiven.Remove(OnInfluenceGiven)
    Events.LocalPlayerTurnBegin.Remove(OnLocalPlayerTurnBegin)
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged)

    local parent = ContextPtr:LookUpControl("/InGame/WorldViewControls")
    if parent and Controls.RangeHexContainer then
        parent:DestroyChild(Controls.RangeHexContainer)
    end
    local optsStack = ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage/OptionsStack")
    if optsStack and Controls.RangeDisplayButton then
        optsStack:DestroyChild(Controls.RangeDisplayButton)
    end
    local minimapImg = ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage")
    if minimapImg and Controls.RangePanel then
        minimapImg:DestroyChild(Controls.RangePanel)
    end
end

function Initialize()
    localPlayerID = Game.GetLocalPlayer()
    BuildUniqueDistrictMaps()
    BuildRegionalRangeBonusDistricts()

    ContextPtr:SetInitHandler(OnInit)
    ContextPtr:SetShutdown(OnShutdown)

    -- 挂载 RangeHexContainer 到 WorldViewControls
    local parent = ContextPtr:LookUpControl("/InGame/WorldViewControls")
    if parent then
        Controls.RangeHexContainer:ChangeParent(parent)
    end

    -- 初始化 InstanceManager
    m_RangeHexIM = InstanceManager:new("RangeHexInstance", "Anchor", Controls.RangeHexContainer)
    m_CheckBoxIM = InstanceManager:new("RangeCheckBoxInstance", "ToggleButton", Controls.RangeOptionStack)

    -- 注入主按钮到 Minimap OptionsStack
    local optsStack = ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage/OptionsStack")
    if optsStack then
        Controls.RangeDisplayButton:ChangeParent(optsStack)
        -- 注入后立即判定槽位；再延迟一帧复查（等待其他按钮完成布局）
        ApplySlotOffsetY()
        local function SlotCheckOnce()
            ApplySlotOffsetY()
            Events.GameCoreEventPublishComplete.Remove(SlotCheckOnce)
        end
        Events.GameCoreEventPublishComplete.Add(SlotCheckOnce)
    end

    -- 挂载 RangePanel 到 MinimapImage
    local minimapImg = ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage")
    if minimapImg then
        Controls.RangePanel:ChangeParent(minimapImg)
    end

    -- 主按钮点击 → 切换面板
    Controls.RangeDisplayButton:RegisterCallback(Mouse.eLClick, function()
        ToggleRangePanel()
    end)

    -- 注册清除所有范围快捷键 (默认 H)
    m_clearAllActionId = Input.GetActionId("Awase0728ClearAllRanges")
    if m_clearAllActionId and m_clearAllActionId >= 0 then
        Events.InputActionTriggered.Add(OnClearAllRanges)
    end

    -- 用户更改快捷键时实时更新按钮提示
    Events.InputGestureRecorded.Add(UpdateCategoryText)
    UpdateCategoryText()

    -- 区域建造/拆除事件
    Events.DistrictAddedToMap.Add(OnDistrictChanged)
    Events.DistrictRemovedFromMap.Add(OnDistrictChanged)
    -- Events.CityInitialized.Add(OnDistrictChanged)

    -- 奇观建造/拆除事件
    Events.BuildingAddedToMap.Add(OnBuildingAdded)
    Events.BuildingRemovedFromMap.Add(OnBuildingRemoved)

    -- 城邦使者变化（检测辐射加成）
    Events.InfluenceGiven.Add(OnInfluenceGiven)
    Events.LocalPlayerTurnBegin.Add(OnLocalPlayerTurnBegin)
    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged)

    -- 预扫描 DB 区域/奇观列表
    ScanRangeOptions()

    -- 初始化加成检测
    CheckRegionalRangeBonus()

    -- 图层颜色
    COLOR_RANGE_AREA = UI.GetColorValue("COLOR_TECH_BLUE")
    COLOR_RANGE_BONUS = UI.GetColorValue("COLOR_CHARMING_APPEAL")
end

Events.LoadGameViewStateDone.Add(Initialize)
