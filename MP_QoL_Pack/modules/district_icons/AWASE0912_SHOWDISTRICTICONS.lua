-- AWASE0912_SHOWDISTRICTICONS
-- Author: Awase
-- DateCreated: 9/12/2026 1:58:26 AM
--------------------------------------------------------------
include("InstanceManager")

-- ===========================================================================
-- 开启区域图标显示文本功能 start
-- ===========================================================================
-- include("ToolTipHelper")
-- ===========================================================================
-- 开启区域图标显示文本功能 end
-- ===========================================================================

-- ===========================================================================
-- 常量
-- ===========================================================================
local DEFAULT_ICON_SIZE = 36
local HEX_SIZE_SCALE = 0.18
local MIN_ICON_SIZE = 18
local MAX_ICON_SIZE = 56
local SIZE_ADJUST_DIVISOR = 1.4   -- 尺寸调节系数
local POLL_INTERVAL = 10           -- 尺寸刷新间隔（帧数）：1=每帧

-- 不显示图标的区域
local EXCLUDED_DISTRICTS = {
    ["DISTRICT_WONDER"] = true,
    ["DISTRICT_CITY_CENTER"] = true,
}

-- 会在区域格子上绘制相邻加成数值的滤镜层
local ADJACENCY_VALUE_LAYER_NAMES = {
    "Adjacency_Bonus_Districts",
    "Empire_Details",
}

-- 小地图第7个按钮需要上移的 Y 偏移
local SPECIAL_SLOT_INDEX = 7
local SPECIAL_SLOT_OFFSET_Y = -12
local NORMAL_SLOT_OFFSET_Y = 0

-- ===========================================================================
-- 成员变量
-- ===========================================================================
local localPlayerID = 0
local m_IconIM = nil
local m_iconInstances = {}           -- plotIndex -> { instance, plotX, plotY, districtType }
local m_isIconsVisible = false
local m_adjacencyLayerHashes = {}     -- 相邻加成数值滤镜层的 hash 列表
local m_adjacencyLayerStates = {}     -- layerHash -> 该层当前是否开启
local m_publishCompleteRegistered = false
local m_refreshDirty = false
local m_cameraFrameCount = 0
local m_toggleActionId = -1
local m_inputEventsRegistered = false

-- ===========================================================================
-- 动态快捷键文本
-- ===========================================================================
function GetToggleKeyText()
    if m_toggleActionId and m_toggleActionId >= 0 then
        local gesture = Input.GetGestureDisplayString(m_toggleActionId, 0)
        if gesture then return gesture end
    end
    return "J"
end

function UpdateButtonTooltip()
    local tooltip = Locale.Lookup("LOC_AWASE0912_BUTTON_TOOLTIP") .. "[NEWLINE]" .. Locale.Lookup("LOC_AWASE0912_BUTTON_TOOLTIP_KEYBIND") .. GetToggleKeyText()
    Controls.ShowIconsButton:SetToolTipString(tooltip)
end

-- ===========================================================================
-- 按屏幕位置估算格子像素尺寸（用于缩放适配）
-- ===========================================================================
function CalcIconScreenSize(plotX, plotY, screenW)
    local sx = UI.GetNormalizedScreenPosFromPlotCoord(plotX, plotY)
    local sx2 = UI.GetNormalizedScreenPosFromPlotCoord(plotX + 1, plotY)
    if sx and sx2 and screenW then
        local sz = math.floor(math.abs(sx2 - sx) * screenW * HEX_SIZE_SCALE / SIZE_ADJUST_DIVISOR + 0.5)
        if sz < MIN_ICON_SIZE then sz = MIN_ICON_SIZE end
        if sz > MAX_ICON_SIZE then sz = MAX_ICON_SIZE end
        return sz
    end
    return DEFAULT_ICON_SIZE
end

-- ===========================================================================
-- 获取区域类型的图标名：DISTRICT_XXX -> ICON_DISTRICT_XXX
-- ===========================================================================
function GetDistrictIconName(districtType)
    if not districtType then
        return nil
    end
    if string.sub(districtType, 1, 5) == "ICON_" then
        return districtType
    end
    return "ICON_" .. districtType
end

-- ===========================================================================
-- 清除所有图标
-- ===========================================================================
function ClearAllIcons()
    for plotIndex, data in pairs(m_iconInstances) do
        if m_IconIM then
            m_IconIM:ReleaseInstance(data.instance)
        end
        m_iconInstances[plotIndex] = nil
    end
    m_iconInstances = {}
    Controls.IconContainer:SetHide(true)
end

-- ===========================================================================
-- 开启区域图标显示文本功能 start
-- ===========================================================================
-- function ComposeProductionCostString(iProductionProgress, iProductionCost)
--     if iProductionCost ~= 0 then
--         local costString = tostring(iProductionCost)
--         if iProductionProgress > 0 then
--             costString = tostring(iProductionProgress) .. "/" .. costString
--         end
--         local TXT_COST = Locale.Lookup("LOC_HUD_PRODUCTION_COST")
--         local TXT_PRODUCTION = Locale.Lookup("LOC_HUD_PRODUCTION")
--         return TXT_COST .. ": " .. costString .. " [ICON_Production] " .. TXT_PRODUCTION
--     end
--     return ""
-- end

-- function GetDistrictDataToolTip(districtType, pCity)
--     local dInfo = GameInfo.Districts[districtType]
--     if not dInfo then
--         return ""
--     end

--     local sToolTip = ToolTipHelper.GetDistrictToolTip(districtType) or ""

--     if pCity then
--         local buildQueue = pCity:GetBuildQueue()
--         if buildQueue then
--             local iProductionCost = buildQueue:GetDistrictCost(dInfo.Index) or 0
--             local iProductionProgress = buildQueue:GetDistrictProgress(dInfo.Index) or 0
--             sToolTip = sToolTip .. "[NEWLINE][NEWLINE]"
--             sToolTip = sToolTip .. ComposeProductionCostString(iProductionProgress, iProductionCost)
--         end
--     end

--     local iMaintenanceCost = dInfo.Maintenance or 0
--     if iMaintenanceCost ~= nil and iMaintenanceCost > 0 then
--         local yield = GameInfo.Yields["YIELD_GOLD"]
--         if yield then
--             sToolTip = sToolTip .. "[NEWLINE]" .. Locale.Lookup("LOC_TOOLTIP_MAINTENANCE", iMaintenanceCost, yield.IconString, yield.Name)
--         end
--     end

--     return sToolTip
-- end
-- ===========================================================================
-- 开启区域图标显示文本功能 end
-- ===========================================================================

-- ===========================================================================
-- 在指定 plotIndex 放置一个区域图标
-- ===========================================================================
function PlaceIconAt(plotIndex, districtType)
    if m_iconInstances[plotIndex] then
        return
    end

    local plot = Map.GetPlotByIndex(plotIndex)
    if not plot then
        return
    end

    local instance = m_IconIM:GetInstance()
    if not instance then
        return
    end

    local x = plot:GetX()
    local y = plot:GetY()
    local wx, wy, wz = UI.GridToWorld(x, y)
    instance.Anchor:SetWorldPositionVal(wx, wy - 12, wz)

    local iconName = GetDistrictIconName(districtType)
    local ok = false
    if iconName then
        ok = instance.DistrictIcon:SetIcon(iconName)
    end
    if not ok and iconName then
        local offsetX, offsetY, textureSheet = IconManager:FindIconAtlas(iconName)
        if textureSheet then
            instance.DistrictIcon:SetTexture(offsetX, offsetY, textureSheet)
            ok = true
        end
    end

    -- ===========================================================================
    -- 开启区域图标显示文本功能 start
    -- ===========================================================================
    -- instance.DistrictIcon:SetToolTipString(GetDistrictDataToolTip(districtType, pCity))
    -- ===========================================================================
    -- 开启区域图标显示文本功能 end
    -- ===========================================================================

    local screenW = UIManager:GetScreenSizeVal() or 1920
    local sz = CalcIconScreenSize(x, y, screenW)
    instance.DistrictIcon:SetSizeX(sz)
    instance.DistrictIcon:SetSizeY(sz)
    instance.DistrictIcon:SetHide(false)

    m_iconInstances[plotIndex] = {
        instance = instance,
        plotX = x,
        plotY = y,
        districtType = districtType,
    }
end

-- ===========================================================================
-- 相邻加成数值是否正在显示（任一相关滤镜层开启）
-- ===========================================================================
function IsAdjacencyValueLayerOn()
    for _, layerHash in ipairs(m_adjacencyLayerHashes) do
        if m_adjacencyLayerStates[layerHash] then
            return true
        end
    end
    return false
end

-- ===========================================================================
-- 建立相邻加成数值滤镜层的 hash，并同步其当前开关状态
-- ===========================================================================
function RefreshAdjacencyLayerStates()
    m_adjacencyLayerHashes = {}
    m_adjacencyLayerStates = {}
    for _, layerName in ipairs(ADJACENCY_VALUE_LAYER_NAMES) do
        local layerHash = UILens.CreateLensLayerHash(layerName)
        m_adjacencyLayerHashes[#m_adjacencyLayerHashes + 1] = layerHash
        m_adjacencyLayerStates[layerHash] = UILens.IsLayerOn(layerHash)
    end
end

-- ===========================================================================
-- 扫描本地玩家所有城市的所有区域，放置图标（排除 WONDER / CITY_CENTER）
-- ===========================================================================
function ShowAllDistrictIcons()
    ClearAllIcons()

    if IsAdjacencyValueLayerOn() then
        return
    end

    local pPlayer = Players[localPlayerID]
    if not pPlayer then
        return
    end

    local pCities = pPlayer:GetCities()
    if not pCities then
        return
    end

    local count = 0
    for _, pCity in pCities:Members() do
        local pDistricts = pCity:GetDistricts()
        if pDistricts then
            for _, district in pDistricts:Members() do
                local dType = district:GetType()
                local dInfo = GameInfo.Districts[dType]
                if dInfo and dInfo.DistrictType and not EXCLUDED_DISTRICTS[dInfo.DistrictType] then
                    local plotIndex = Map.GetPlotIndex(district:GetX(), district:GetY())
                    if plotIndex and plotIndex >= 0 then
                        PlaceIconAt(plotIndex, dInfo.DistrictType)
                        -- PlaceIconAt(plotIndex, dInfo.DistrictType, pCity)
                        count = count + 1
                    end
                end
            end
        end
    end

    Controls.IconContainer:SetHide(count == 0)
end

-- ===========================================================================
-- 更新所有图标尺寸（缩放/平移时）
-- ===========================================================================
function UpdateIconSizes()
    if next(m_iconInstances) == nil then
        return
    end
    local screenW = UIManager:GetScreenSizeVal()
    if not screenW then
        return
    end
    for _, data in pairs(m_iconInstances) do
        local sz = CalcIconScreenSize(data.plotX, data.plotY, screenW)
        data.instance.DistrictIcon:SetSizeX(sz)
        data.instance.DistrictIcon:SetSizeY(sz)
    end
end

-- ===========================================================================
-- 判断本按钮在 OptionsStack 中的序号，并据此设置 offsetY
-- ===========================================================================
function ApplySlotOffsetY()
    local optsStack = Controls.ShowIconsButton:GetParent()
    if not optsStack then
        return
    end

    local children = optsStack:GetChildren()
    if not children then
        return
    end

    local slotIndex = 0
    for i, child in ipairs(children) do
        if child == Controls.ShowIconsButton then
            slotIndex = i
            break
        end
    end

    local offsetY = NORMAL_SLOT_OFFSET_Y
    if slotIndex == SPECIAL_SLOT_INDEX then
        offsetY = SPECIAL_SLOT_OFFSET_Y
    end

    Controls.ShowIconsButton:SetOffsetVal(0, offsetY)
end

-- ===========================================================================
-- 按需注册 GameCoreEventPublishComplete
-- ===========================================================================
function EnsurePublishCompleteRegistered()
    if m_publishCompleteRegistered then return end
    Events.GameCoreEventPublishComplete.Add(OnGameCorePublishComplete)
    m_publishCompleteRegistered = true
end

function TryUnregisterPublishComplete()
    if m_publishCompleteRegistered then
        Events.GameCoreEventPublishComplete.Remove(OnGameCorePublishComplete)
        m_publishCompleteRegistered = false
    end
end

function OnGameCorePublishComplete()
    if m_refreshDirty then
        m_refreshDirty = false
        if m_isIconsVisible then
            ShowAllDistrictIcons()
            UpdateIconSizes()
        end
    end

    -- One-shot flush: always unregister once dirty work is processed so this never runs per-frame while idle
    TryUnregisterPublishComplete()
end

-- ===========================================================================
-- Camera_Updated：镜头移动/缩放时按 POLL_INTERVAL 同步图标尺寸
-- ===========================================================================
function OnCameraUpdated(vFocusX, vFocusY, fZoomLevel)
    if not m_isIconsVisible then
        return
    end

    m_cameraFrameCount = m_cameraFrameCount + 1
    if m_cameraFrameCount < POLL_INTERVAL then
        return
    end
    m_cameraFrameCount = 0

    UpdateIconSizes()
end

-- ===========================================================================
-- 切换图标显示
-- ===========================================================================
function SetDistrictIconsVisible(bVisible)
    if m_isIconsVisible == bVisible then
        return
    end
    m_isIconsVisible = bVisible
    Controls.ShowIconsButton:SetSelected(m_isIconsVisible)

    if m_isIconsVisible then
        ShowAllDistrictIcons()
        UpdateIconSizes()
        EnsurePublishCompleteRegistered()
        ApplySlotOffsetY()
    else
        ClearAllIcons()
        m_refreshDirty = false
        -- 关闭显示后注销回调，避免空转
        TryUnregisterPublishComplete()
    end
end

function ToggleDistrictIcons()
    SetDistrictIconsVisible(not m_isIconsVisible)
end

-- ===========================================================================
-- 快捷键：切换区域图标显示
-- ===========================================================================
function OnToggleDistrictIconsAction(actionId)
    if actionId ~= m_toggleActionId then
        return
    end
    if IsAdjacencyValueLayerOn() then
        return
    end
    ToggleDistrictIcons()
end

-- ===========================================================================
-- 事件：区域建造/拆除
-- ===========================================================================
function OnDistrictChanged(playerID, ...)
    if playerID ~= localPlayerID then
        return
    end
    if m_isIconsVisible then
        m_refreshDirty = true
        EnsurePublishCompleteRegistered()
    end
end

function RefreshIconsForAdjacencyValues()
    if not m_isIconsVisible then
        return
    end
    if IsAdjacencyValueLayerOn() then
        ClearAllIcons()
    else
        ShowAllDistrictIcons()
        UpdateIconSizes()
    end
end

function OnLensLayerOn(layerHash)
    if m_adjacencyLayerStates[layerHash] == nil then
        return
    end
    m_adjacencyLayerStates[layerHash] = true
    RefreshIconsForAdjacencyValues()
end

function OnLensLayerOff(layerHash)
    if m_adjacencyLayerStates[layerHash] == nil then
        return
    end
    m_adjacencyLayerStates[layerHash] = false
    RefreshIconsForAdjacencyValues()
end

function OnLocalPlayerChanged()
    localPlayerID = Game.GetLocalPlayer()
    if m_isIconsVisible then
        if localPlayerID ~= nil and localPlayerID >= 0 then
            ShowAllDistrictIcons()
            UpdateIconSizes()
        else
            ClearAllIcons()
        end
    end
end

-- ===========================================================================
-- 生命周期
-- ===========================================================================
function OnInit(isReload)
    if isReload then
        RefreshAdjacencyLayerStates()
        m_iconInstances = {}
        m_refreshDirty = false
        if m_IconIM then
            ClearAllIcons()
            m_isIconsVisible = false
            SetDistrictIconsVisible(true)
        end
    end
end

function OnShutdown()
    ClearAllIcons()
    TryUnregisterPublishComplete()

    Events.LoadGameViewStateDone.Remove(Initialize)
    Events.DistrictAddedToMap.Remove(OnDistrictChanged)
    Events.DistrictRemovedFromMap.Remove(OnDistrictChanged)
    Events.LensLayerOn.Remove(OnLensLayerOn)
    Events.LensLayerOff.Remove(OnLensLayerOff)
    Events.Camera_Updated.Remove(OnCameraUpdated)
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged)

    if m_inputEventsRegistered then
        Events.InputActionTriggered.Remove(OnToggleDistrictIconsAction)
        Events.InputGestureRecorded.Remove(UpdateButtonTooltip)
        m_inputEventsRegistered = false
    end

    local parent = ContextPtr:LookUpControl("/InGame/WorldViewControls")
    if parent and Controls.IconContainer then
        parent:DestroyChild(Controls.IconContainer)
    end
    local optsStack = ContextPtr:LookUpControl("/InGame/MinimapPanel/OptionsStack")
        or ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage/OptionsStack")
    if optsStack and Controls.ShowIconsButton then
        optsStack:DestroyChild(Controls.ShowIconsButton)
    end
end

function Initialize()
    localPlayerID = Game.GetLocalPlayer()

    local parent = ContextPtr:LookUpControl("/InGame/WorldViewControls")
    if parent then
        Controls.IconContainer:ChangeParent(parent)
        parent:AddChildAtIndex(Controls.IconContainer, 0)
    end

    m_IconIM = InstanceManager:new("DistrictIconInstance", "Anchor", Controls.IconContainer)

    local optsStack = ContextPtr:LookUpControl("/InGame/MinimapPanel/OptionsStack")
        or ContextPtr:LookUpControl("/InGame/MinimapPanel/MiniMap/MinimapContainer/MinimapImage/OptionsStack")
    if optsStack then
        Controls.ShowIconsButton:ChangeParent(optsStack)
        ApplySlotOffsetY()
        local function SlotCheckOnce()
            ApplySlotOffsetY()
            Events.GameCoreEventPublishComplete.Remove(SlotCheckOnce)
        end
        Events.GameCoreEventPublishComplete.Add(SlotCheckOnce)
    end

    Controls.ShowIconsButton:RegisterCallback(Mouse.eLClick, function()
        ToggleDistrictIcons()
    end)

    -- 注册快捷键 (默认 J)
    if not m_inputEventsRegistered then
        m_toggleActionId = Input.GetActionId("Awase0912ToggleDistrictIcons")
        if m_toggleActionId and m_toggleActionId >= 0 then
            Events.InputActionTriggered.Add(OnToggleDistrictIconsAction)
        end
        -- 用户更改快捷键时实时更新按钮提示
        Events.InputGestureRecorded.Add(UpdateButtonTooltip)
        m_inputEventsRegistered = true
    end
    UpdateButtonTooltip()

    Events.DistrictAddedToMap.Add(OnDistrictChanged)
    Events.DistrictRemovedFromMap.Add(OnDistrictChanged)

    RefreshAdjacencyLayerStates()
    Events.LensLayerOn.Add(OnLensLayerOn)
    Events.LensLayerOff.Add(OnLensLayerOff)

    -- 镜头更新：缩放/平移时同步图标尺寸
    Events.Camera_Updated.Add(OnCameraUpdated)
    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged)

    -- 初始默认显示区域图标
    SetDistrictIconsVisible(true)
end

ContextPtr:SetInitHandler(OnInit)
ContextPtr:SetShutdown(OnShutdown)
Events.LoadGameViewStateDone.Add(Initialize)
