-- ===========================================================================
-- AWASE0530_RANGE_DISPLAY (Unified MP Pack - Uses Shared RangeDisplay_Common)
-- ===========================================================================
include("InstanceManager")
include("RangeDisplay_Common")

local localPlayerID = 0

local HEX_SIZE_SCALE = 0.25
local POLL_INTERVAL = 3

local m_isPlacementMode:boolean = false
local m_currentDistrictType:string = ""
local m_currentWonderType:string = ""
local m_lastCursorPlotID:number = -1
local m_isVisible:boolean = true
local m_lastDisplayPlotID:number = -1
local m_bonusRange:number = 0

local COLOR_RANGE_AREA = 0
local COLOR_RANGE_BONUS = 0

local m_RangeHexIM = nil
local m_HexInstanceData:table = {}
local m_cancelPolling = nil

function ClearDisplay()
    m_HexInstanceData = {}
    if m_RangeHexIM then
        m_RangeHexIM:ResetInstances()
    end
    if Controls.RangeHexContainer then
        Controls.RangeHexContainer:SetHide(true)
    end
end

function GetCurrentRange()
    if m_currentDistrictType ~= "" then
        return RangeCommon_GetDistrictRange(m_currentDistrictType)
    elseif m_currentWonderType ~= "" then
        return RangeCommon_GetBuildingRange(m_currentWonderType)
    end
    return 0
end

function UpdateHexSizes()
    if #m_HexInstanceData == 0 then
        return
    end
    local screenW = UIManager:GetScreenSizeVal()
    if not screenW then
        return
    end
    for _, data in ipairs(m_HexInstanceData) do
        local hex_size = RangeCommon_CalcHexScreenSize(data.plotX, data.plotY, screenW, HEX_SIZE_SCALE)
        data.marker:SetSizeX(hex_size)
        data.marker:SetSizeY(hex_size)
    end
end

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
    if m_bonusRange > 0 and RangeCommon_HasRegionalRangeBonusDistrict(m_currentDistrictType) then
        bonus = m_bonusRange
    end
    local totalRange = baseRange + bonus
    if totalRange <= 0 then
        return
    end

    local hexes = RangeCommon_GetHexesInRange(plot:GetX(), plot:GetY(), totalRange)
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

                local hex_size = RangeCommon_CalcHexScreenSize(hexPlot:GetX(), hexPlot:GetY(), screenW, HEX_SIZE_SCALE)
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

function DetectCurrentPlacement()
    local currentMode = UI.GetInterfaceMode()
    m_currentDistrictType = ""
    m_currentWonderType = ""

    if currentMode == InterfaceModeTypes.DISTRICT_PLACEMENT then
        local districtHash = UI.GetInterfaceModeParameter(CityOperationTypes.PARAM_DISTRICT_TYPE)
        if districtHash then
            local district = GameInfo.Districts[districtHash]
            if district then
                m_currentDistrictType = district.DistrictType
            end
        end
    elseif currentMode == InterfaceModeTypes.BUILDING_PLACEMENT then
        local buildingHash = UI.GetInterfaceModeParameter(CityOperationTypes.PARAM_BUILDING_TYPE)
        if buildingHash then
            local building = GameInfo.Buildings[buildingHash]
            if building and building.IsWonder == true then
                m_currentWonderType = building.BuildingType
            end
        end
    end
end

function OnPlacementBegin(...)
    m_isPlacementMode = true
    m_isVisible = true
    DetectCurrentPlacement()
    m_bonusRange = RangeCommon_GetRegionalRangeBonus(localPlayerID)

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
            local hex_size = RangeCommon_CalcHexScreenSize(0, 0, UIManager:GetScreenSizeVal(), HEX_SIZE_SCALE)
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

function OnInfluenceGiven(citystateID, playerID)
    if playerID == localPlayerID then
        RangeCommon_MarkBonusDirty()
    end
end

function OnLocalPlayerTurnBegin()
    RangeCommon_MarkBonusDirty()
end

function OnLocalPlayerChanged()
    localPlayerID = Game.GetLocalPlayer()
    RangeCommon_MarkBonusDirty()
    OnPlacementEnd()
end

function OnInit(isReload:boolean)
    if isReload then
        OnPlacementEnd()
    end
end

function OnShutdown()
    StopCursorPolling()
    ClearDisplay()
    Events.LoadGameViewStateDone.Remove(Initialize)
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged)
    Events.LocalPlayerTurnBegin.Remove(OnLocalPlayerTurnBegin)
    Events.InfluenceGiven.Remove(OnInfluenceGiven)
    LuaEvents.StrategicView_MapPlacement_AddDistrictPlacementShadowHexes.Remove(OnPlacementBegin)
    LuaEvents.StrategicView_MapPlacement_ClearDistrictPlacementShadowHexes.Remove(OnPlacementEnd)
    local parent = ContextPtr:LookUpControl("/InGame/WorldViewControls")
    if parent and Controls.RangeHexContainer then
        parent:DestroyChild(Controls.RangeHexContainer)
    end
    RangeCommon_Cleanup()
end

function Initialize()
    localPlayerID = Game.GetLocalPlayer()
    RangeCommon_EnsureReplacesMap()

    ContextPtr:SetInitHandler(OnInit)
    ContextPtr:SetShutdown(OnShutdown)

    local parent = ContextPtr:LookUpControl("/InGame/WorldViewControls")
    if parent then
        Controls.RangeHexContainer:ChangeParent(parent)
    end

    m_RangeHexIM = InstanceManager:new("RangeHexInstance", "Anchor", Controls.RangeHexContainer)

    COLOR_RANGE_AREA = UI.GetColorValue("COLOR_AVERAGE_APPEAL")
    COLOR_RANGE_BONUS = UI.GetColorValue("COLOR_CHARMING_APPEAL")

    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged)
    Events.LocalPlayerTurnBegin.Add(OnLocalPlayerTurnBegin)
    Events.InfluenceGiven.Add(OnInfluenceGiven)
    LuaEvents.StrategicView_MapPlacement_AddDistrictPlacementShadowHexes.Add(OnPlacementBegin)
    LuaEvents.StrategicView_MapPlacement_ClearDistrictPlacementShadowHexes.Add(OnPlacementEnd)
end

Events.LoadGameViewStateDone.Add(Initialize)
