-- Haikesi_Tracker_EntryButton
--------------------------------------------------------------
local m_LaunchButtonInstance = {}
local m_LaunchPinInstance = {}
local m_IsLaunchButtonInjected = false
local m_HasPendingSelection = false
local m_HasPendingDiscard = false

-- 与 GP 侧一致的海克斯 / 进贡记录键
local RELIC_COUNT_KEY     = 'PROP_NW_HAIKESI_RELIC_COUNT'
local RELIC_SLOT_PREFIX   = 'PROP_NW_HAIKESI_RELIC_'
local RELIC_LEGACY_KEY    = 'PROP_NW_HAIKESI_RELICS'
local TRIBUTE_PROP_PREFIX = 'PROP_NW_HAIKESI_TRIBUTE_'
local PENDING_MIMIC_KEY   = 'PROP_NW_HAIKESI_PENDING_MIMIC'
local PENDING_TRIBUTE_KEY = 'PROP_NW_HAIKESI_PENDING_TRIBUTE'

-- 统计玩家已选海克斯中某类型出现次数（新存档读逐槽位，旧存档回退读 PROP_NW_HAIKESI_RELICS）
local function CountSelectedRelic(pPlayer, relicType)
    local count = 0
    local total = tonumber(pPlayer:GetProperty(RELIC_COUNT_KEY) or 0) or 0
    if total > 0 then
        for i = 1, total do
            if pPlayer:GetProperty(RELIC_SLOT_PREFIX .. i) == relicType then
                count = count + 1
            end
        end
        return count
    end
    local legacyProp = pPlayer:GetProperty(RELIC_LEGACY_KEY) or ""
    if legacyProp ~= "" then
        local rDef = GameInfo.Haikesi_Relics[relicType]
        local targetIdx = rDef and rDef.Index or nil
        if targetIdx ~= nil then
            for idxStr in string.gmatch(legacyProp, "[^|]+") do
                if tonumber(idxStr) == targetIdx then
                    count = count + 1
                end
            end
        end
    end
    return count
end

-- 门控：检查本地玩家是否有未完成的 MIMIC 能力选择
-- 计数比对：已选的评鉴次数 > 已选能力数。
--   已选次数取自海克斯槽位（GP 侧每次选海克斯写一个 RelicType 到新槽位，计数确定）；
--   PROP_NW_HAIKESI_MIMIC_TRAIT 以 "|" 拼接多个已选能力（Cosplay 模式可重复选择）。
-- 旧写法只判 MIMIC_TRAIT 是否非 nil，而该 property 首次选定后永久存在，
-- 导致第二次起门控恒为 false —— 关闭能力窗后再也点不开（本次修复）。
local function HasPendingMimicChoice()
    local localPlayerID = Game.GetLocalPlayer()
    if localPlayerID == nil or localPlayerID == PlayerTypes.NONE then return false end
    local pPlayer = Players[localPlayerID]
    if pPlayer == nil then return false end

    -- 优先读独立待选计数器（舍弃 MIMICRUNE 后依然准确）
    local rawPending = pPlayer:GetProperty(PENDING_MIMIC_KEY)
    if rawPending ~= nil then
        return (tonumber(rawPending) or 0) > 0
    end

    local mimicCount = CountSelectedRelic(pPlayer, 'MIMICRUNE')
    if mimicCount <= 0 then return false end

    local selectedCount = 0
    local traitProp = pPlayer:GetProperty('PROP_NW_HAIKESI_MIMIC_TRAIT')
    if traitProp ~= nil and traitProp ~= "" then
        for _ in string.gmatch(traitProp, "[^|]+") do
            selectedCount = selectedCount + 1
        end
    end
    return mimicCount > selectedCount
end

-- 规则集内的城邦是否已全部在场（口径与 Tribute 面板一致：PlayerManager.GetAliveMinors）
-- 全部在场 ⇒ 进贡候选池必为空，此时不能再把它当"待选"，否则入口会一直跳到打不开的选择窗
local function IsCityStatePoolEmpty()
    local total = 0
    for civ in GameInfo.Civilizations() do
        local civType = civ.CivilizationType
        if civ.StartingCivilizationLevelType == 'CIVILIZATION_LEVEL_CITY_STATE'
            and civType ~= nil and civType ~= '' then
            total = total + 1
        end
    end
    if total == 0 then return true end
    if PlayerManager == nil or PlayerManager.GetAliveMinors == nil then return false end
    local alive = 0
    for _ in ipairs(PlayerManager.GetAliveMinors()) do
        alive = alive + 1
    end
    return alive >= total
end

-- 门控：检查本地玩家是否有未完成的进贡城邦选择
-- 计数比对：已选的进贡次数 > 已选城邦数
--   （城邦记录由 GP 侧 Haikesi_SelectTribute 写入 PROP_NW_HAIKESI_TRIBUTE_<civType>）
local function HasPendingTributeChoice()
    local localPlayerID = Game.GetLocalPlayer()
    if localPlayerID == nil or localPlayerID == PlayerTypes.NONE then return false end
    local pPlayer = Players[localPlayerID]
    if pPlayer == nil then return false end

    if IsCityStatePoolEmpty() then
        return false
    end

    -- 优先读独立待选计数器（舍弃 TRIBUTERUNE 后依然准确）
    local rawPending = pPlayer:GetProperty(PENDING_TRIBUTE_KEY)
    if rawPending ~= nil then
        return (tonumber(rawPending) or 0) > 0
    end

    local tributeCount = CountSelectedRelic(pPlayer, 'TRIBUTERUNE')
    if tributeCount <= 0 then return false end

    local chosenCount = 0
    for civ in GameInfo.Civilizations() do
        local civType = civ.CivilizationType
        local levelType = civ.StartingCivilizationLevelType
        if levelType == 'CIVILIZATION_LEVEL_CITY_STATE' and civType ~= nil and civType ~= '' then
            if pPlayer:GetProperty(TRIBUTE_PROP_PREFIX .. civType) ~= nil then
                chosenCount = chosenCount + 1
            end
        end
    end
    return tributeCount > chosenCount
end

function Toggle_HaikesiTracker_Popup()
    -- 门控优先级：超限舍弃待选 > MIMIC 待选能力 > 进贡待选城邦 > 海克斯待选 > 追踪/图鉴
    if m_HasPendingDiscard then
        m_HasPendingDiscard = false
        LuaEvents.Haikesi_OpenDiscardPanel(nil)
        return
    end
    if HasPendingMimicChoice() then
        LuaEvents.Haikesi_OpenAbilityPanel()
        return
    end
    if HasPendingTributeChoice() then
        LuaEvents.Haikesi_OpenTributePanel()
        return
    end
    if m_HasPendingSelection then
        m_HasPendingSelection = false
        LuaEvents.Haikesi_TogglePanel()
    else
        LuaEvents.Haikesi_ToggleTracker()
    end
end

-- 命名回调函数（支持热重载 Remove）
local function OnPendingSelection()
    m_HasPendingSelection = true
end

local function OnClearPendingSelection()
    m_HasPendingSelection = false
end

local function OnPendingDiscard()
    m_HasPendingDiscard = true
end

local function OnClearPendingDiscard()
    m_HasPendingDiscard = false
end

local function OnLocalPlayerChanged()
    m_HasPendingSelection = false
    m_HasPendingDiscard = false
    if not m_IsLaunchButtonInjected then
        InjectLaunchButton()
    end
end

-- 向 LaunchBar 注入入口按钮。返回 true 表示成功。
-- ButtonStack 在本 context 初始化时可能尚未就绪，失败时由调用方延迟到 LoadScreenClose 重试。
local function InjectLaunchButton()
    if m_IsLaunchButtonInjected then
        return true
    end
    local localPlayerID = Game.GetLocalPlayer()
    if localPlayerID == nil or localPlayerID == PlayerTypes.NONE or Players[localPlayerID] == nil or not Players[localPlayerID]:IsHuman() then
        return false
    end
    local buttonStack = ContextPtr:LookUpControl("/InGame/LaunchBar/ButtonStack")
    if buttonStack == nil then
        return false
    end

    ContextPtr:BuildInstanceForControl("HaikesiTracker_Info", m_LaunchButtonInstance, buttonStack)
    m_LaunchButtonInstance.HaikesiTracker_InfoIcon:SetIcon('ICON_HAIKESI_RELIC_ARCANEPUNCHRUNE')
    m_LaunchButtonInstance.HaikesiTracker_InfoButton:RegisterCallback(Mouse.eLClick, Toggle_HaikesiTracker_Popup)
    ContextPtr:BuildInstanceForControl("HaikesiTracker_PinInstance", m_LaunchPinInstance, buttonStack)
    m_IsLaunchButtonInjected = true

    buttonStack:CalculateSize()
    local backing = ContextPtr:LookUpControl("/InGame/LaunchBar/LaunchBacking")
    if backing then backing:SetSizeX(buttonStack:GetSizeX() + 116) end
    local backingTile = ContextPtr:LookUpControl("/InGame/LaunchBar/LaunchBackingTile")
    if backingTile then backingTile:SetSizeX(buttonStack:GetSizeX() - 20) end
    LuaEvents.LaunchBar_Resize(buttonStack:GetSizeX())
    return true
end

local function CleanupLaunchButton()
    if not m_IsLaunchButtonInjected then return end
    local buttonStack = ContextPtr:LookUpControl("/InGame/LaunchBar/ButtonStack")
    if buttonStack ~= nil then
        if m_LaunchButtonInstance and m_LaunchButtonInstance.HaikesiTracker_InfoButton then
            buttonStack:DestroyChild(m_LaunchButtonInstance.HaikesiTracker_InfoButton)
        end
        if m_LaunchPinInstance and m_LaunchPinInstance.Pin then
            buttonStack:DestroyChild(m_LaunchPinInstance.Pin)
        end
        buttonStack:CalculateSize()
    end
    m_LaunchButtonInstance = {}
    m_LaunchPinInstance = {}
    m_IsLaunchButtonInjected = false
end

local function OnLoadScreenClose()
    if InjectLaunchButton() then
        Events.LoadScreenClose.Remove(OnLoadScreenClose)
    end
end

function Initialize()
    if not InjectLaunchButton() then
        -- 联机加载期 LocalPlayer 可能尚未分配或 LaunchBar 未就绪，无条件等待载入完成后再注入
        Events.LoadScreenClose.Add(OnLoadScreenClose)
    end

    -- 智能路由：监听待选标记
    LuaEvents.Haikesi_PendingSelection.Add(OnPendingSelection)
    LuaEvents.Haikesi_ClearPendingSelection.Add(OnClearPendingSelection)
    LuaEvents.Haikesi_PendingDiscard.Add(OnPendingDiscard)
    LuaEvents.Haikesi_ClearPendingDiscard.Add(OnClearPendingDiscard)
    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged)
end

function OnShutdown()
    LuaEvents.Haikesi_PendingSelection.Remove(OnPendingSelection)
    LuaEvents.Haikesi_ClearPendingSelection.Remove(OnClearPendingSelection)
    LuaEvents.Haikesi_PendingDiscard.Remove(OnPendingDiscard)
    LuaEvents.Haikesi_ClearPendingDiscard.Remove(OnClearPendingDiscard)
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged)
    Events.LoadScreenClose.Remove(OnLoadScreenClose)
    CleanupLaunchButton()
end

function OnInit(isReload)
    if isReload then
        OnShutdown()
    end
    Initialize()
end
ContextPtr:SetInitHandler(OnInit)
ContextPtr:SetShutdown(OnShutdown)
