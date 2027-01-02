-- ===========================================================================
-- Haikesi_Tracker_Panel.lua — 海克斯追踪弹窗（双Tab：已选 + 图鉴）
-- ===========================================================================
include("InstanceManager")
include("TabSupport")
include("Civ6Common")

-- ===========================================================================
-- CONSTANTS
-- ===========================================================================
local TAB_SIZE = 170
local TAB_PADDING = 10

-- ===========================================================================
-- InstanceManagers
-- ===========================================================================
local m_tabButtonIM = InstanceManager:new("TabButtonInstance", "Button", Controls.TabContainer)
local m_tabs = nil
local m_PlayerRowIM = InstanceManager:new("HaikesiPlayerRow", "Content", Controls.PlayerStack)
local m_EncyclopediaIM = InstanceManager:new("HaikesiEncyclopediaEntry", "Content", Controls.EncyclopediaStack)

-- 前向声明：m_HomeTabInstance 在 Initialize 中赋值，但被 OnShow 引用（OnShow 定义在 Initialize 之前）
-- 必须先声明 local，否则 OnShow 闭包会捕获全局 nil
local m_HomeTabInstance = nil

-- ===========================================================================
-- 反向索引
-- ===========================================================================
local IndexToRelic = {}
local RelicTypeToRelic = {}
local HAIKESI_RELICS_PROP_KEY = 'PROP_NW_HAIKESI_RELICS'
local HAIKESI_RELIC_COUNT_KEY = 'PROP_NW_HAIKESI_RELIC_COUNT'
local HAIKESI_RELIC_SLOT_PREFIX = 'PROP_NW_HAIKESI_RELIC_'
local HAIKESI_RELIC_META_PREFIX = 'PROP_NW_HAIKESI_RELIC_META_'

local function GetMaxRelicsCap()
    local raw = GameConfiguration.GetValue('NW_HAIKESI_MAX_RELICS')
    if raw == nil then return 0 end
    local n = tonumber(raw)
    if n == nil or n <= 0 then return 0 end
    return math.floor(n)
end

local function BuildIndexMap()
    IndexToRelic = {}
    RelicTypeToRelic = {}
    for row in GameInfo.Haikesi_Relics() do
        IndexToRelic[row.Index] = row
        RelicTypeToRelic[row.RelicType] = row
    end
end

local function GetRelicCardsForPlayer(pPlayer)
    local relicCards = {}
    local count = tonumber(pPlayer:GetProperty(HAIKESI_RELIC_COUNT_KEY) or 0) or 0
    if count > 0 then
        for i = 1, count do
            local relicType = pPlayer:GetProperty(HAIKESI_RELIC_SLOT_PREFIX .. i)
            local relicRow = RelicTypeToRelic[relicType]
            if relicRow ~= nil then
                local meta = pPlayer:GetProperty(HAIKESI_RELIC_META_PREFIX .. i)
                table.insert(relicCards, { Row = relicRow, Meta = (meta ~= nil and tostring(meta)) or '' })
            end
        end
    end
    if #relicCards > 0 then
        return relicCards
    end

    local prop = pPlayer:GetProperty(HAIKESI_RELICS_PROP_KEY) or ""
    if prop ~= "" then
        for idxStr in string.gmatch(prop, "[^|]+") do
            local idx = tonumber(idxStr)
            local relicRow = IndexToRelic[idx]
            if relicRow then
                table.insert(relicCards, { Row = relicRow, Meta = '' })
            end
        end
    end
    return relicCards
end

-- ===========================================================================
-- 城邦宗主国效果（进贡海克斯的已选展示用）
-- GP 侧按城邦逐个记 property，故只能遍历城邦反查（无 property 枚举 API）
-- ===========================================================================
local TRIBUTE_PROP_PREFIX = 'PROP_NW_HAIKESI_TRIBUTE_'

-- 城邦专属宗主国 trait 索引：civType → traitType
-- 两趟顺序遍历建索引（只读本行字段、不嵌套迭代），调用期不再做 GameInfo 迭代
local m_CivTraitIndex = nil
local function GetCivTraitIndex()
    if m_CivTraitIndex ~= nil then return m_CivTraitIndex end
    local leaderToCiv = {}
    for row in GameInfo.CivilizationLeaders() do
        local leaderType, civType = row.LeaderType, row.CivilizationType
        if leaderType ~= nil and civType ~= nil then
            leaderToCiv[leaderType] = civType
        end
    end
    local civTrait = {}
    for row in GameInfo.LeaderTraits() do
        local leaderType, traitType = row.LeaderType, row.TraitType
        local civType = leaderType ~= nil and leaderToCiv[leaderType] or nil
        if civType ~= nil and civTrait[civType] == nil then
            civTrait[civType] = traitType
        end
    end
    m_CivTraitIndex = civTrait
    return m_CivTraitIndex
end

-- 取城邦的专属宗主国 trait（索引优先，命名约定兜底）；无则返回 nil
local function GetCityStateTrait(civType)
    if civType == nil or civType == '' then return nil end
    local traitType = GetCivTraitIndex()[civType]
    if traitType ~= nil then return traitType end
    -- 兜底：SQL 侧同款命名约定 CIVILIZATION_X → MINOR_CIV_X_TRAIT
    local suffix = string.match(civType, '^CIVILIZATION_(.+)$')
    if suffix ~= nil then
        local candidate = 'MINOR_CIV_' .. suffix .. '_TRAIT'
        if GameInfo.Traits[candidate] ~= nil then return candidate end
    end
    return nil
end

-- 宗主国效果说明：优先 trait 描述，缺失时退化为 trait 名
local function GetSuzerainEffectText(civType)
    local traitType = GetCityStateTrait(civType)
    if traitType == nil then return "" end
    local tInfo = GameInfo.Traits[traitType]
    if tInfo == nil then return "" end
    local desc = tInfo.Description and Locale.Lookup(tInfo.Description) or ""
    if desc == "" then
        desc = tInfo.Name and Locale.Lookup(tInfo.Name) or ""
    end
    return desc
end

-- 玩家已进贡的城邦列表（Cosplay 模式可多个）
local function GetTributedCityStates(pPlayer)
    local out = {}
    for civ in GameInfo.Civilizations() do
        -- 先取 local：行字段意外为 nil 时 concat 会直接报错（见 Haikesi_Tribute_Panel.lua 顶部口径说明）
        local civType = civ.CivilizationType
        local levelType = civ.StartingCivilizationLevelType
        if levelType == 'CIVILIZATION_LEVEL_CITY_STATE' and civType ~= nil and civType ~= '' then
            if pPlayer:GetProperty(TRIBUTE_PROP_PREFIX .. civType) ~= nil then
                table.insert(out, civ)
            end
        end
    end
    return out
end

-- ===========================================================================
-- 图鉴数据（一次性加载，静态）
-- 开发者模式（NW_HAIKESI_MODE == 3）下列出全部海克斯（含未实装），便于设计期对照
-- ===========================================================================
local g_EncyclopediaLoaded = false
local g_RelicPrerequisiteKindMap = nil

local function GetRelicPrerequisiteKind(relicType)
    if g_RelicPrerequisiteKindMap == nil then
        g_RelicPrerequisiteKindMap = {}
        if GameInfo.Haikesi_Relic_Prerequisites ~= nil then
            for req in GameInfo.Haikesi_Relic_Prerequisites() do
                local kind = tostring(req.PrerequisiteKind or "")
                local currentKind = g_RelicPrerequisiteKindMap[req.RelicType]
                if currentKind == nil or kind < currentKind then
                    g_RelicPrerequisiteKindMap[req.RelicType] = kind
                end
            end
        end
    end

    return g_RelicPrerequisiteKindMap[relicType] or ""
end

local function InitEncyclopediaData()
    if g_EncyclopediaLoaded then return end
    g_EncyclopediaLoaded = true

    -- mode==3 → DEV：放行 IsActive==0 的占位海克斯（参见 Haikesi_Config_FE.sql DomainValues）
    local mode = GameConfiguration.GetValue('NW_HAIKESI_MODE') or 0
    local isDevMode = (mode == 3)
    local encyclopediaRows = {}

    for row in GameInfo.Haikesi_Relics() do
        -- 默认仅列已实装且填了描述的；DEV 模式全部列出
        local isActive = (row.IsActive == 1)
        local desc = Locale.Lookup(row.Description) or ""
        local hasDesc = (desc ~= "" and desc ~= "效果待填充")

        local showEntry
        if isDevMode then
            showEntry = true                          -- DEV：一律显示
        else
            showEntry = isActive and hasDesc          -- 正式：原有筛选
        end

        if showEntry then
            table.insert(encyclopediaRows, {
                Row = row,
                PrerequisiteKind = GetRelicPrerequisiteKind(row.RelicType),
                Index = row.Index or 0
            })
        end
    end

    table.sort(encyclopediaRows, function(a, b)
        if a.PrerequisiteKind ~= b.PrerequisiteKind then
            return a.PrerequisiteKind < b.PrerequisiteKind
        end
        return a.Index < b.Index
    end)

    m_EncyclopediaIM:ResetInstances()
    for _, entry in ipairs(encyclopediaRows) do
        local row = entry.Row
        local instance = m_EncyclopediaIM:GetInstance()
        instance.RelicIcon:SetIcon(row.Icon)

        -- DEV 模式：未实装项加 [待实装] 标签前缀，便于一眼分辨
        local name = Locale.ToUpper(Locale.Lookup(row.Name))
        if isDevMode and not (row.IsActive == 1) then
            name = "[待实装] " .. name
        end
        instance.RelicName:SetText(name)

        -- 描述：DEV 模式下未填的用 RelicType 兜底，避免 UI 行高坍塌
        local desc = Locale.Lookup(row.Description) or ""
        local hasDesc = (desc ~= "" and desc ~= "效果待填充")
        if hasDesc then
            instance.RelicDesc:SetText(desc)
        else
            instance.RelicDesc:SetText("（暂无描述 · " .. tostring(row.RelicType) .. "）")
        end
        instance.RelicFlavor:SetText(Locale.Lookup(row.Flavor) or "")
    end
    Controls.EncyclopediaStack:CalculateSize()
    Controls.EncyclopediaScroller:CalculateSize()
end

-- ===========================================================================
-- Refresh — 已选海克斯追踪
-- ===========================================================================
function Refresh()
    m_PlayerRowIM:ResetInstances()
    BuildIndexMap()

    local alivePlayers = PlayerManager.GetAliveMajors()
    for _, pPlayer in ipairs(alivePlayers) do
        local relicCards = GetRelicCardsForPlayer(pPlayer)
        if #relicCards > 0 then
            local playerID = pPlayer:GetID()
            local rowInstance = m_PlayerRowIM:GetInstance()

            local pConfig = PlayerConfigurations[playerID]
            local playerNameText = Locale.Lookup(pConfig:GetPlayerName())
            local cap = GetMaxRelicsCap()
            if cap > 0 then
                playerNameText = string.format("%s (%d/%d)", playerNameText, #relicCards, cap)
            end
            rowInstance.PlayerName:SetText(playerNameText)

            local leaderType = pConfig:GetLeaderTypeName()
            rowInstance.CivIcon:SetIcon("ICON_" .. leaderType)

            local relicGrid = rowInstance.RelicGrid
            relicGrid:DestroyAllChildren()

            local rowIM = InstanceManager:new("HaikesiRelicRow", "Content", relicGrid)
            local cardIM = nil
            for i, cardEntry in ipairs(relicCards) do
                local relicRow = cardEntry.Row
                local slotMeta = cardEntry.Meta or ''
                if (i - 1) % 6 == 0 then
                    local rowInst = rowIM:GetInstance()
                    cardIM = InstanceManager:new("HaikesiRelicCard", "Content", rowInst.Content)
                end
                local card = cardIM:GetInstance()
                card.CardIcon:SetIcon(relicRow.Icon)
                local tooltip = Locale.Lookup(relicRow.Description) or ""
                local cardLabel = Locale.Lookup(relicRow.Name)
                -- MIMICRUNE 卡片：优先显示该槽位绑定的具体能力；旧档回退读 PROP_NW_HAIKESI_MIMIC_TRAIT
                if relicRow.RelicType == 'MIMICRUNE' then
                    if slotMeta ~= '' then
                        local tInfo = GameInfo.Traits[slotMeta]
                        if tInfo and tInfo.Name and tInfo.Description then
                            cardLabel = Locale.Lookup(tInfo.Name)
                            tooltip = tooltip
                                .. "[NEWLINE][NEWLINE]"
                                .. "[COLOR:ResScienceLabelCS]" .. Locale.Lookup(tInfo.Name) .. "[ENDCOLOR]"
                                .. "[NEWLINE]"
                                .. Locale.Lookup(tInfo.Description)
                        end
                    else
                        local traitProp = pPlayer:GetProperty('PROP_NW_HAIKESI_MIMIC_TRAIT')
                        if traitProp ~= nil and traitProp ~= "" then
                            for traitType in string.gmatch(traitProp, "[^|]+") do
                                local tInfo = GameInfo.Traits[traitType]
                                if tInfo and tInfo.Name and tInfo.Description then
                                    tooltip = tooltip
                                        .. "[NEWLINE][NEWLINE]"
                                        .. "[COLOR:ResScienceLabelCS]" .. Locale.Lookup(tInfo.Name) .. "[ENDCOLOR]"
                                        .. "[NEWLINE]"
                                        .. Locale.Lookup(tInfo.Description)
                                end
                            end
                        end
                    end
                end
                -- TRIBUTERUNE 卡片：优先显示该槽位绑定的城邦；旧档回退遍历已进贡城邦
                if relicRow.RelicType == 'TRIBUTERUNE' then
                    if slotMeta ~= '' then
                        local civ = GameInfo.Civilizations[slotMeta]
                        if civ and civ.Name then
                            cardLabel = Locale.Lookup(civ.Name)
                            tooltip = tooltip
                                .. "[NEWLINE][NEWLINE]"
                                .. "[COLOR:ResScienceLabelCS]" .. Locale.Lookup(civ.Name) .. "[ENDCOLOR]"
                            local effect = GetSuzerainEffectText(civ.CivilizationType)
                            if effect ~= "" then
                                tooltip = tooltip .. "[NEWLINE]" .. effect
                            end
                        end
                    else
                        for _, civ in ipairs(GetTributedCityStates(pPlayer)) do
                            tooltip = tooltip
                                .. "[NEWLINE][NEWLINE]"
                                .. "[COLOR:ResScienceLabelCS]" .. Locale.Lookup(civ.Name) .. "[ENDCOLOR]"
                            local effect = GetSuzerainEffectText(civ.CivilizationType)
                            if effect ~= "" then
                                tooltip = tooltip .. "[NEWLINE]" .. effect
                            end
                        end
                    end
                end
                card.CardIcon:SetToolTipString(tooltip)
                card.CardName:SetText(cardLabel)
            end

            relicGrid:CalculateSize()
            -- rowInstance.Content 是 Grid 控件（XML: Instance HaikesiPlayerRow），
            -- Grid 无 CalculateSize 方法，直接调用会抛 "function expected instead of nil"
            -- 从而中断整个 alivePlayers 循环，只留下首个已渲染玩家可见（详见踩坑经验）。
            -- 用 ReprocessAnchoring 替代：让 Grid 依据 auto 尺寸 + 内层 Stack 重排。
            rowInstance.Content:ReprocessAnchoring()
        end
    end

    Controls.PlayerStack:CalculateSize()
    Controls.PlayerScroller:CalculateSize()
end

-- ===========================================================================
-- Area 切换
-- ===========================================================================
local function ResetAreas()
    Controls.TrackerArea:SetHide(true)
    Controls.EncyclopediaArea:SetHide(true)
end

local function ViewTracker()
    ResetAreas()
    Controls.TrackerArea:SetHide(false)
    Refresh()
    Controls.PlayerStack:CalculateSize()
    Controls.PlayerScroller:CalculateSize()
end

local function ViewEncyclopedia()
    ResetAreas()
    Controls.EncyclopediaArea:SetHide(false)
    InitEncyclopediaData()
    Controls.EncyclopediaStack:CalculateSize()
    Controls.EncyclopediaScroller:CalculateSize()
end

-- ===========================================================================
-- Tab 按钮辅助（实例化按钮无法被 TabSupport 的 SetSelectedTabVisually 选中，
-- 因为其 SelectButton 是 InstanceManager 实例的子控件，不在顶层 Controls 表中。
-- 故需自建高亮：显式显隐各实例的 SelectButton 叠加层）
-- 先 local 声明，再赋函数体，确保上方的 OnTrackerTabClick/OnEncyclopediaTabClick 闭包
-- 捕获到本 local（而非全局 nil）
-- ===========================================================================
local SetTabButtonsSelected
local function OnTrackerTabClick(uiSelectedButton)
    SetTabButtonsSelected(uiSelectedButton)
    ViewTracker()
end

local function OnEncyclopediaTabClick(uiSelectedButton)
    SetTabButtonsSelected(uiSelectedButton)
    ViewEncyclopedia()
end

SetTabButtonsSelected = function(buttonControl)
    for i = 1, m_tabButtonIM.m_iCount, 1 do
        local buttonInstance = m_tabButtonIM:GetAllocatedInstance(i)
        if buttonInstance then
            if buttonInstance.Button == buttonControl then
                buttonInstance.Button:SetSelected(true)
                buttonInstance.SelectButton:SetHide(false)
            else
                buttonInstance.Button:SetSelected(false)
                buttonInstance.SelectButton:SetHide(true)
            end
        end
    end
end

-- ===========================================================================
-- 面板控制
-- ===========================================================================
local function Open()
    if not UIManager:IsInPopupQueue(ContextPtr) then
        local kParameters = {}
        kParameters.RenderAtCurrentParent = true
        kParameters.InputAtCurrentParent = true
        kParameters.AlwaysVisibleInQueue = true
        UIManager:QueuePopup(ContextPtr, PopupPriority.Low, kParameters)
        UI.PlaySound("UI_Screen_Open")
    end
    -- tab 高亮与内容由 OnShow 统一设置
    print("[Haikesi Tracker] 面板已打开")
end

-- context 真正显示时回调（首次打开 + 关闭再开都会触发）
-- 自建高亮 + 内容刷新，避开 TabSupport 对实例化按钮的无效选中
local function OnShow()
    SetTabButtonsSelected(m_HomeTabInstance.Button)
    ViewTracker()
    print("[Haikesi Tracker] OnShow — tab 与内容已就绪")
end

local function Close()
    if UIManager:DequeuePopup(ContextPtr) then
        UI.PlaySound("UI_Screen_Close")
        print("[Haikesi Tracker] 面板已关闭")
    end
end

local function OnToggle()
    if not UIManager:IsInPopupQueue(ContextPtr) then
        Open()
    else
        Close()
    end
end

-- ===========================================================================
-- 输入
-- ===========================================================================
local function OnInputHandler(pInputStruct)
    if pInputStruct:GetMessageType() == KeyEvents.KeyUp then
        if pInputStruct:GetKey() == Keys.VK_ESCAPE then
            Close()
            return true
        end
    end
    return false
end

-- ===========================================================================
-- 添加 Tab 按钮
-- ===========================================================================
local function AddTabInstance(buttonText, callbackFunc)
    local kInstance = m_tabButtonIM:GetInstance()
    kInstance.Button:SetText(Locale.Lookup(buttonText))
    kInstance.Button:RegisterCallback(Mouse.eMouseEnter, function()
        UI.PlaySound("Main_Menu_Mouse_Over")
    end)
    m_tabs.AddTab(kInstance.Button, callbackFunc)
    return kInstance
end

-- ===========================================================================
-- 初始化
-- ===========================================================================
local function Initialize()
    ContextPtr:SetHide(true)
    ContextPtr:SetInputHandler(OnInputHandler, true)
    ContextPtr:SetShowHandler(OnShow)

    Controls.ModalScreenClose:RegisterCallback(Mouse.eLClick, Close)
    Controls.ModalBG:SetHide(true)
    Controls.ModalScreenTitle:SetText(Locale.Lookup("LOC_HAIKESI_TRACKER_TITLE"))

    -- Tab 系统初始化
    m_tabs = CreateTabs(Controls.TabContainer, 42, 34, UI.GetColorValueFromHexLiteral(0xFF331D05))
    m_HomeTabInstance = AddTabInstance("LOC_HAIKESI_TRACKER_TAB_SELECTED", OnTrackerTabClick)
    AddTabInstance("LOC_HAIKESI_TRACKER_TAB_ENCYCLOPEDIA", OnEncyclopediaTabClick)

    -- 扩展 TabContainer 宽度以容纳两个按钮（170*2 + 10 = 350）
    Controls.TabContainer:SetSizeX(350)

    m_tabs.CenterAlignTabs(-10)

    -- tab 高亮与内容由 OnShow 在 context 显示时统一设置，此处不再预先 SelectTab

    LuaEvents.Haikesi_ToggleTracker.Add(OnToggle)
    Events.LocalPlayerChanged.Add(Close)
    print("[Haikesi Tracker] 面板初始化完成")
end

local function OnShutdown()
    LuaEvents.Haikesi_ToggleTracker.Remove(OnToggle)
    Events.LocalPlayerChanged.Remove(Close)
    m_tabButtonIM:ResetInstances()
    m_PlayerRowIM:ResetInstances()
    m_EncyclopediaIM:ResetInstances()
    g_EncyclopediaLoaded = false
    if UIManager:IsInPopupQueue(ContextPtr) then
        UIManager:DequeuePopup(ContextPtr)
    end
end

function OnInit(isReload)
    if isReload then
        OnShutdown()
    end
    Initialize()
end
ContextPtr:SetInitHandler(OnInit)
ContextPtr:SetShutdown(OnShutdown)
