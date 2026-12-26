-- ===========================================================================
-- AWASE0530_RANGE_DISPLAY
-- Author: Awase
-- DateCreated: 5/30/2026 1:50:44 AM
-- ===========================================================================
include("InstanceManager")

local localPlayerID = 0

-- 配置常量
local DEFAULT_HEX_SIZE = 52      -- 无法计算时的默认格子尺寸
local HEX_SIZE_SCALE = 0.25      -- 格子尺寸缩放系数（留缝隙避免半透明重叠）
local POLL_INTERVAL = 3          -- 光标轮询间隔（帧数，降低联机帧负载）

-- 成员变量
local m_isPlacementMode:boolean = false
local m_currentDistrictType:string = ""
local m_currentWonderType:string = ""
local m_lastCursorPlotID:number = -1
local m_rangeCache:table = {}
local m_isVisible:boolean = true
local m_actionId:number = nil
local m_lastDisplayPlotID:number = -1
local m_bonusRange:number = 0
local m_bonusRangeDirty:boolean = true

-- 颜色常量，在 Initialize 中赋值
local COLOR_RANGE_AREA = 0
local COLOR_RANGE_BONUS = 0

-- 自定义范围覆盖表
-- Key: 区域类型或建筑类型，Value: 辐射范围（0 表示使用数据库默认值）
local CUSTOM_RANGE_OVERRIDES = {
    ["BUILDING_TEMPLE_ARTEMIS"] = 4,
    ["BUILDING_STATUE_LIBERTY"] = 6,
}

-- 区域辐射范围加成配置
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

-- 将取代上述基础区域的特色区域也加入 REGIONAL_RANGE_BONUS_DISTRICTS 中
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

-- InstanceManager
local m_RangeHexIM = nil
local m_HexInstanceData:table = {}

-- ===========================================================================
-- 根据格子的屏幕位置计算其像素尺寸（适配 3D 透视）
-- ===========================================================================
function CalcHexScreenSize(plotX:number, plotY:number, screenW:number)
    local sx = UI.GetNormalizedScreenPosFromPlotCoord(plotX, plotY)
    local sx2 = UI.GetNormalizedScreenPosFromPlotCoord(plotX + 1, plotY)
    if sx and sx2 and screenW then
        return math.floor(math.abs(sx2 - sx) * screenW * HEX_SIZE_SCALE + 0.5)
    end
    return DEFAULT_HEX_SIZE
end

-- ===========================================================================
-- 查询建筑/奇观的辐射范围
-- ===========================================================================
function GetEffectRangeForBuilding(buildingType:string)
    if m_rangeCache[buildingType] then
        return m_rangeCache[buildingType]
    end

    -- 优先检查自定义覆盖表
    local customRange = CUSTOM_RANGE_OVERRIDES[buildingType]
    if customRange and customRange > 0 then
        m_rangeCache[buildingType] = customRange
        return customRange
    end

    local maxRange = 0
    local building = GameInfo.Buildings[buildingType]
    if building and building.RegionalRange then
        local regionalRange = tonumber(building.RegionalRange)
        if regionalRange and regionalRange > maxRange and regionalRange < 99 then
            maxRange = regionalRange
        end
    end

    m_rangeCache[buildingType] = maxRange
    return maxRange
end

-- ===========================================================================
-- 获取区域的最大辐射范围（检查该区域下的所有建筑）
-- ===========================================================================
function GetEffectRangeForDistrict(districtType:string)
    if m_rangeCache[districtType] then
        return m_rangeCache[districtType]
    end

    -- 优先检查自定义覆盖表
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
            local range = GetEffectRangeForBuilding(row.BuildingType)
            if range > maxRange then
                maxRange = range
            end
        end
    end

    m_rangeCache[districtType] = maxRange
    return maxRange
end

-- ===========================================================================
-- 检查本地玩家是否拥有区域辐射范围加成 modifier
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

function MarkBonusRangeDirty()
    m_bonusRangeDirty = true
end

function OnInfluenceGiven(citystateID, playerID)
    if playerID == localPlayerID then
        m_bonusRangeDirty = true
    end
end

function OnLocalPlayerChanged()
    localPlayerID = Game.GetLocalPlayer()
    m_bonusRangeDirty = true
    OnPlacementEnd()
end

-- ===========================================================================
-- 获取指定范围内的所有单元格
-- ===========================================================================
function GetHexesInRange(plotX:number, plotY:number, range:number)
    local hexes = {}
    local hexSet = {}
    if range <= 0 then
        return hexes
    end

    local centerPlot = Map.GetPlot(plotX, plotY)
    if centerPlot then
        local centerIndex = centerPlot:GetIndex()
        table.insert(hexes, centerIndex)
        hexSet[centerIndex] = true
    end

    for ring = 1, range do
        local ringPlots = Map.GetNeighborPlots(plotX, plotY, ring)
        if ringPlots then
            for i, plot in ipairs(ringPlots) do
                if plot then
                    local plotIndex = plot:GetIndex()
                    if not hexSet[plotIndex] then
                        table.insert(hexes, plotIndex)
                        hexSet[plotIndex] = true
                    end
                end
            end
        end
    end

    return hexes
end

-- ===========================================================================
-- 清除显示
-- ===========================================================================
function ClearDisplay()
    m_HexInstanceData = {}
    if m_RangeHexIM then
        m_RangeHexIM:ResetInstances()
    end
    Controls.RangeHexContainer:SetHide(true)
end

-- ===========================================================================
-- 获取当前放置类型的辐射范围
-- ===========================================================================
function GetCurrentRange()
    if m_currentDistrictType ~= "" then
        return GetEffectRangeForDistrict(m_currentDistrictType)
    elseif m_currentWonderType ~= "" then
        return GetEffectRangeForBuilding(m_currentWonderType)
    end
    return 0
end

-- ===========================================================================
-- 缩放变化时更新所有已存在实例的尺寸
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
        local hex_size = CalcHexScreenSize(data.plotX, data.plotY, screenW)
        data.marker:SetSizeX(hex_size)
        data.marker:SetSizeY(hex_size)
    end
end

-- ===========================================================================
-- 更新范围显示
-- ===========================================================================
function UpdateRangeDisplay(plotID:number)
    if plotID == m_lastDisplayPlotID then
        UpdateHexSizes()
        return
    end
    m_lastDisplayPlotID = plotID
    ClearDisplay()

    if plotID < 0 then
        return
    end

    local plot = Map.GetPlotByIndex(plotID)
    if not plot then
        return
    end

    local baseRange = GetCurrentRange()
    local bonus = 0
    if m_bonusRange > 0 and REGIONAL_RANGE_BONUS_DISTRICTS[m_currentDistrictType] then
        bonus = m_bonusRange
    end
    local totalRange = baseRange + bonus
    if totalRange <= 0 then
        return
    end

    local hexes = GetHexesInRange(plot:GetX(), plot:GetY(), totalRange)
    if not hexes or #hexes == 0 then
        return
    end

    local screenW = UIManager:GetScreenSizeVal()
    local centerX, centerY = plot:GetX(), plot:GetY()
    m_HexInstanceData = {}

    for _, hexIndex in ipairs(hexes) do
        if hexIndex ~= plotID then
            local hexPlot = Map.GetPlotByIndex(hexIndex)
            if hexPlot then
                local instance = m_RangeHexIM:GetInstance()
                local worldX, worldY, worldZ = UI.GridToWorld(hexPlot:GetX(), hexPlot:GetY())
                instance.Anchor:SetWorldPositionVal(worldX, worldY, worldZ)

                local hex_size = CalcHexScreenSize(hexPlot:GetX(), hexPlot:GetY(), screenW)
                instance.HexMarker:SetSizeX(hex_size)
                instance.HexMarker:SetSizeY(hex_size)

                local ring = Map.GetPlotDistance(centerX, centerY, hexPlot:GetX(), hexPlot:GetY())
                if bonus > 0 and ring > baseRange then
                    instance.HexMarker:SetColor(COLOR_RANGE_BONUS)
                else
                    instance.HexMarker:SetColor(COLOR_RANGE_AREA)
                end

                instance.HexMarker:SetHide(false)
                table.insert(m_HexInstanceData, {marker = instance.HexMarker, plotX = hexPlot:GetX(), plotY = hexPlot:GetY()})
            end
        end
    end

    Controls.RangeHexContainer:SetHide(not m_isVisible)
end

-- -- ===========================================================================
-- -- 切换遮罩显隐
-- -- ===========================================================================
-- function ToggleVisibility()
--     m_isVisible = not m_isVisible
--     Controls.RangeHexContainer:SetHide(not m_isVisible)
-- end

-- ===========================================================================
-- 检测当前放置的区域/奇观类型
-- ===========================================================================
function DetectCurrentPlacement()
    local currentMode = UI.GetInterfaceMode()

    if currentMode == InterfaceModeTypes.DISTRICT_PLACEMENT then
        local districtHash = UI.GetInterfaceModeParameter(CityOperationTypes.PARAM_DISTRICT_TYPE)
        if districtHash then
            local district = GameInfo.Districts[districtHash]
            if district then
                m_currentDistrictType = district.DistrictType
                m_currentWonderType = ""
            end
        end
    elseif currentMode == InterfaceModeTypes.BUILDING_PLACEMENT then
        local buildingHash = UI.GetInterfaceModeParameter(CityOperationTypes.PARAM_BUILDING_TYPE)
        if buildingHash then
            local building = GameInfo.Buildings[buildingHash]
            if building and building.IsWonder == true then
                m_currentWonderType = building.BuildingType
                m_currentDistrictType = ""
            end
        end
    end
end

-- ===========================================================================
-- 事件处理器
-- ===========================================================================
function OnPlacementBegin(...)
    m_isPlacementMode = true
    m_isVisible = true
    DetectCurrentPlacement()
    CheckRegionalRangeBonus()

    local range = GetCurrentRange() + m_bonusRange
    if range > 0 then
        local cursorPlotID = UI.GetCursorPlotID()
        if cursorPlotID and cursorPlotID >= 0 then
            UpdateRangeDisplay(cursorPlotID)
        end
        StartCursorPolling()
    end
end

function OnPlacementEnd()
    m_isPlacementMode = false
    m_isVisible = true
    m_currentDistrictType = ""
    m_currentWonderType = ""
    m_bonusRange = 0
    m_lastCursorPlotID = -1
    m_lastDisplayPlotID = -1
    StopCursorPolling()
    ClearDisplay()
end

-- ===========================================================================
-- 光标轮询（基于 GameCoreEventPublishComplete）
-- ===========================================================================
local m_cancelPolling = nil

function StartCursorPolling()
    if m_cancelPolling then
        return
    end

    local frame_count = 0
    local m_lastHexSize = 0

    local function OnFrame()
        if not m_isPlacementMode then
            StopCursorPolling()
            return
        end

        frame_count = frame_count + 1
        if frame_count < POLL_INTERVAL then
            return
        end
        frame_count = 0

        local cursorPlotID = UI.GetCursorPlotID()
        if cursorPlotID ~= m_lastCursorPlotID then
            m_lastCursorPlotID = cursorPlotID
            UpdateRangeDisplay(cursorPlotID)
        else
            -- plotID 没变，检测缩放变化
            local hex_size = CalcHexScreenSize(0, 0, UIManager:GetScreenSizeVal())
            if hex_size ~= m_lastHexSize then
                m_lastHexSize = hex_size
                UpdateHexSizes()
            end
        end
    end

    Events.GameCoreEventPublishComplete.Add(OnFrame)
    m_cancelPolling = function()
        Events.GameCoreEventPublishComplete.Remove(OnFrame)
    end
end

function StopCursorPolling()
    if m_cancelPolling then
        m_cancelPolling()
        m_cancelPolling = nil
    end
end

-- -- ===========================================================================
-- -- 快捷键：在 Appeal 和 DistrictPlacement 透镜模式之间切换
-- -- 仅在放置模式且当前类型有辐射范围时生效
-- -- ===========================================================================
-- function OnInputActionTriggered(actionId:number)
--     if actionId ~= m_actionId then
--         return
--     end
--     if not m_isPlacementMode then
--         return
--     end
--
--     local current_type = m_currentDistrictType ~= "" and m_currentDistrictType or m_currentWonderType
--     if current_type == "" then
--         return
--     end
--     local range = GetCurrentRange()
--     if range <= 0 and CUSTOM_RANGE_OVERRIDES[current_type] == nil then
--         return
--     end
--
--     ToggleVisibility()
-- end

-- ===========================================================================
-- 初始化
-- ===========================================================================
function OnInit(isReload:boolean)
    if isReload then
        m_isPlacementMode = false
        m_currentDistrictType = ""
        m_currentWonderType = ""
        m_lastCursorPlotID = -1
        ClearDisplay()
    end
end

function OnShutdown()
    StopCursorPolling()
    ClearDisplay()
    Events.LoadGameViewStateDone.Remove(Initialize)
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged)
    Events.LocalPlayerTurnBegin.Remove(MarkBonusRangeDirty)
    Events.InfluenceGiven.Remove(OnInfluenceGiven)
    LuaEvents.StrategicView_MapPlacement_AddDistrictPlacementShadowHexes.Remove(OnPlacementBegin)
    LuaEvents.StrategicView_MapPlacement_ClearDistrictPlacementShadowHexes.Remove(OnPlacementEnd)
    local parent = ContextPtr:LookUpControl("/InGame/WorldViewControls")
    if parent and Controls.RangeHexContainer then
        parent:DestroyChild(Controls.RangeHexContainer)
    end
end

function Initialize()
    localPlayerID = Game.GetLocalPlayer()
    m_bonusRangeDirty = true
    BuildRegionalRangeBonusDistricts()

    ContextPtr:SetInitHandler(OnInit)
    ContextPtr:SetShutdown(OnShutdown)

    -- 挂载容器到 WorldView
    local parent = ContextPtr:LookUpControl("/InGame/WorldViewControls")
    if parent then
        Controls.RangeHexContainer:ChangeParent(parent)
    end

    -- 初始化 InstanceManager
    m_RangeHexIM = InstanceManager:new("RangeHexInstance", "Anchor", Controls.RangeHexContainer)

    COLOR_RANGE_AREA = UI.GetColorValue("COLOR_AVERAGE_APPEAL")
    COLOR_RANGE_BONUS = UI.GetColorValue("COLOR_CHARMING_APPEAL")

    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged)
    Events.LocalPlayerTurnBegin.Add(MarkBonusRangeDirty)
    Events.InfluenceGiven.Add(OnInfluenceGiven)
    LuaEvents.StrategicView_MapPlacement_AddDistrictPlacementShadowHexes.Add(OnPlacementBegin)
    LuaEvents.StrategicView_MapPlacement_ClearDistrictPlacementShadowHexes.Add(OnPlacementEnd)
end

Events.LoadGameViewStateDone.Add(Initialize)
