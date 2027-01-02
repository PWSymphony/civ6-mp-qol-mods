-- Haikesi_Teleport.lua — 海克斯传送阵（TELEPORTATIONRUNE）单位传送 UI
-- 参考 Amphoreus 缇宝 UnitJanus 写法：选中单位后显示传送按钮，进入地块选择模式，
-- 高亮"市中心"的合法目的地，点击后 EXECUTE_SCRIPT 下发服务端传送。

local HAIKESI_RELIC_COUNT_KEY = 'PROP_NW_HAIKESI_RELIC_COUNT'
local HAIKESI_RELIC_SLOT_PREFIX = 'PROP_NW_HAIKESI_RELIC_'
local HAIKESI_RELICS_LEGACY_KEY = 'PROP_NW_HAIKESI_RELICS'
local TELEPORT_RELIC = 'TELEPORTATIONRUNE'

local isTeleportActive = false
local targetPlots = {}
local targetPlotsHash = {}
local g_HaikesiTeleportLens = UILens.CreateLensLayerHash("Hex_Coloring_Movement")

local function GetLocalPlayerID()
    return Game.GetLocalPlayer()
end

-- 本地玩家是否已选中"海克斯传送阵"（兼容旧存档 PROP_NW_HAIKESI_RELICS 回退）
local function HasTeleportRelic()
    local pLocal = Players[GetLocalPlayerID()]
    if pLocal == nil then return false end
    local count = tonumber(pLocal:GetProperty(HAIKESI_RELIC_COUNT_KEY) or 0) or 0
    if count > 0 then
        for i = 1, count do
            if pLocal:GetProperty(HAIKESI_RELIC_SLOT_PREFIX .. i) == TELEPORT_RELIC then
                return true
            end
        end
        return false
    end
    local legacyProp = pLocal:GetProperty(HAIKESI_RELICS_LEGACY_KEY) or ""
    if legacyProp ~= "" then
        local rDef = GameInfo.Haikesi_Relics[TELEPORT_RELIC]
        local targetIdx = rDef and rDef.Index or nil
        if targetIdx ~= nil then
            for idxStr in string.gmatch(legacyProp, "[^|]+") do
                if tonumber(idxStr) == targetIdx then
                    return true
                end
            end
        end
    end
    return false
end

-- 单位是否位于"市中心"
local function IsUnitAtCity(pUnit)
    local localPlayerID = GetLocalPlayerID()
    local plot = Map.GetPlotByIndex(pUnit:GetPlotId())
    if plot == nil then return false end

    local district = CityManager.GetDistrictAt(plot)
    if district and district:GetOwner() == localPlayerID
        and district:GetType() == GameInfo.Districts['DISTRICT_CITY_CENTER'].Index then
        return true
    end
    return false
end

-- 收集"市中心"的合法传送目标
local function GetTeleportTarget(pUnit)
    local pPlayer = Players[GetLocalPlayerID()]
    if pPlayer == nil then return nil, nil end
    local unitInfo = GameInfo.Units[pUnit:GetType()]
    local unitDomain = unitInfo.Domain
    local unitFormationClass = unitInfo.FormationClass

    local plots, hash = {}, {}
    local function tryAdd(plot)
        if plot == nil then return end
        local idx = plot:GetIndex()
        if hash[idx] then return end
        -- 域过滤：海洋单位需沿海市中心，陆地/空军单位需非水域
        if unitDomain == 'DOMAIN_SEA' then
            if not plot:IsCoastalLand() then return end
        else
            if plot:IsWater() then return end
        end
        -- 目的地不能有相同 FormationClass 的单位
        for _, u in ipairs(Units.GetUnitsInPlot(plot)) do
            if u ~= nil and GameInfo.Units[u:GetType()].FormationClass == unitFormationClass then
                return
            end
        end
        hash[idx] = 1
        table.insert(plots, idx)
    end

    for _, pCity in pPlayer:GetCities():Members() do
        if pCity then
            tryAdd(Map.GetPlot(pCity:GetX(), pCity:GetY()))  -- 仅市中心
        end
    end
    return plots, hash
end

-- 传送按钮是否可用
local function IsTeleportButtonActive(pUnit)
    if not HasTeleportRelic() then return false end
    if pUnit == nil then return false end
    local unitInfo = GameInfo.Units[pUnit:GetType()]
    if unitInfo == nil then return false end
    if unitInfo.IgnoreMoves == true or unitInfo.IgnoreMoves == 1 then return false end
    if pUnit:GetMovesRemaining() <= 0 then return false end
    if not IsUnitAtCity(pUnit) then return false end
    local plots, _ = GetTeleportTarget(pUnit)
    if plots == nil or #plots <= 0 then return false end
    return true
end

-- 刷新按钮可见性
local function Refresh()
    if Controls.HaikesiTeleportGrid == nil then return end
    local pUnit = UI.GetHeadSelectedUnit()
    if IsTeleportButtonActive(pUnit) then
        Controls.HaikesiTeleportGrid:SetHide(false)
    else
        Controls.HaikesiTeleportGrid:SetHide(true)
    end
end

-- 进入/退出传送选择模式
local function FixTeleUI()
    if isTeleportActive then
        UI.SetInterfaceMode(InterfaceModeTypes.WB_SELECT_PLOT)
        if #targetPlots ~= 0 then
            UILens.ToggleLayerOn(g_HaikesiTeleportLens)
            UILens.SetLayerHexesArea(g_HaikesiTeleportLens, GetLocalPlayerID(), targetPlots)
        end
    else
        UI.SetInterfaceMode(InterfaceModeTypes.SELECTION)
        UILens.ToggleLayerOff(g_HaikesiTeleportLens)
        UILens.ClearLayerHexes(g_HaikesiTeleportLens)
    end
end

-- 按钮点击
local function OnTeleportButtonClicked()
    local pUnit = UI.GetHeadSelectedUnit()
    if pUnit == nil then return end
    if isTeleportActive then
        isTeleportActive = false
    else
        -- 若其他模块（如自动铺铁路）已占用 WB_SELECT_PLOT，在置 isTeleportActive=true 之前
        -- 先切回 SELECTION 通知其安全退出，避免触发本模块自身的 OnUIModeChange 将状态清零
        if UI.GetInterfaceMode() == InterfaceModeTypes.WB_SELECT_PLOT then
            UI.SetInterfaceMode(InterfaceModeTypes.SELECTION)
        end
        isTeleportActive = true
        targetPlots, targetPlotsHash = GetTeleportTarget(pUnit)
    end
    FixTeleUI()
end

-- 地块选择回调
local function OnSelectPlot(plotID, plotEdge, lbutton, rbutton)
    if not isTeleportActive then return end
    local pUnit = UI.GetHeadSelectedUnit()
    if rbutton then
        isTeleportActive = false
        FixTeleUI()
        return
    end
    if pUnit and targetPlotsHash and targetPlotsHash[plotID] == 1 then
        isTeleportActive = false
        FixTeleUI()
        UI.RequestPlayerOperation(GetLocalPlayerID(), PlayerOperations.EXECUTE_SCRIPT, {
            OnStart = 'NW_Haikesi_Teleport',
            iUnit = pUnit:GetID(),
            iPlot = plotID,
        })
        UI.PlaySound("Unit_Relocate")
    end
end

-- UI 模式变化守卫（ESC 等外部退出）
local function OnUIModeChange(intPara, currentInterfaceMode)
    if isTeleportActive and currentInterfaceMode ~= InterfaceModeTypes.WB_SELECT_PLOT then
        isTeleportActive = false
        UILens.ToggleLayerOff(g_HaikesiTeleportLens)
        UILens.ClearLayerHexes(g_HaikesiTeleportLens)
    end
end

-- 回合结束/切换本地玩家时安全退出传送模式
local function CancelTeleportMode()
    if isTeleportActive then
        isTeleportActive = false
        FixTeleUI()
    end
    if Controls.HaikesiTeleportGrid ~= nil then
        Controls.HaikesiTeleportGrid:SetHide(true)
    end
end

-- 舍弃海克斯确认回调：若刚刚舍弃了传送阵则立即隐藏按钮并退出传送模式（不等待异步 PROP 回写）
local function OnDiscardConfirmed(discardedRelicTypes)
    if discardedRelicTypes ~= nil and discardedRelicTypes[TELEPORT_RELIC] then
        CancelTeleportMode()
    else
        Refresh()
    end
end

local m_Initialized = false

local function Initialize()
    if m_Initialized then return end
    m_Initialized = true
    local pContext = ContextPtr:LookUpControl("/InGame/UnitPanel/StandardActionsStack")
    if pContext ~= nil and Controls.HaikesiTeleportGrid ~= nil then
        Controls.HaikesiTeleportGrid:ChangeParent(pContext)
        Controls.HaikesiTeleportButton:RegisterCallback(Mouse.eLClick, OnTeleportButtonClicked)
        Controls.HaikesiTeleportGrid:SetHide(true)
    end

    LuaEvents.WorldInput_WBSelectPlot.Add(OnSelectPlot)
    LuaEvents.Haikesi_DiscardConfirmed.Add(OnDiscardConfirmed)
    Events.InterfaceModeChanged.Add(OnUIModeChange)
    Events.UnitSelectionChanged.Add(Refresh)
    Events.UnitMoveComplete.Add(Refresh)
    Events.LocalPlayerTurnEnd.Add(CancelTeleportMode)
    Events.LocalPlayerChanged.Add(CancelTeleportMode)
end

local function OnShutdown()
    m_Initialized = false
    CancelTeleportMode()
    LuaEvents.WorldInput_WBSelectPlot.Remove(OnSelectPlot)
    LuaEvents.Haikesi_DiscardConfirmed.Remove(OnDiscardConfirmed)
    Events.InterfaceModeChanged.Remove(OnUIModeChange)
    Events.UnitSelectionChanged.Remove(Refresh)
    Events.UnitMoveComplete.Remove(Refresh)
    Events.LocalPlayerTurnEnd.Remove(CancelTeleportMode)
    Events.LocalPlayerChanged.Remove(CancelTeleportMode)
    Events.LoadGameViewStateDone.Remove(Initialize)
    local pContext = ContextPtr:LookUpControl("/InGame/UnitPanel/StandardActionsStack")
    if pContext ~= nil and Controls.HaikesiTeleportGrid ~= nil then
        pContext:DestroyChild(Controls.HaikesiTeleportGrid)
    end
end

local function OnInit(isReload)
    if isReload then
        Initialize()
    end
end

ContextPtr:SetInitHandler(OnInit)
ContextPtr:SetShutdown(OnShutdown)
Events.LoadGameViewStateDone.Add(Initialize)
print('Haikesi_Teleport Loaded Success.')
