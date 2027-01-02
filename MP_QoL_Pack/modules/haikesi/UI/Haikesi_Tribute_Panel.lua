-- ===========================================================================
-- Haikesi_Tribute_Panel.lua - 进贡(TRIBUTERUNE) 城邦宗主国效果选择弹窗
-- 仿 Haikesi_Ability_Panel：QueuePopup Modal，从"不在本局游戏内的城邦"抽 15 个展示
-- 玩家单选确认后经 EXECUTE_SCRIPT(OnStart='HaikesiSelectTribute') 下发
-- 服务端校验城邦 + 不在本局 + Attach 内层"真正效果"副本（SQL 预生成映射 NW_HAIKESI_TRIBUTE_EFFECTS）
-- ===========================================================================
include("InstanceManager")

local m_TributeIM = InstanceManager:new("HaikesiTributeEntry", "Top", Controls.ChooserTributeItem)
local m_SelectedInst
local m_PendingChoices = nil
local m_EmptyPool = false   -- 本次打开是否处于"本局无可进贡城邦"空态

-- ===========================================================================
-- CAI 无障碍整合（Civ VI Accessibility Integration）
-- 共享 UI 管理器由 CAI 的 LightFX.dll 注入到 ExposedMembers，UI 环境读取。
-- CAI 未加载 / 已挂起时以下接口全部为空操作，原鼠标交互不受影响。
-- ===========================================================================
local function GetCAIManager()
    if ExposedMembers == nil then return nil end
    if ExposedMembers.CAI_Active == false then return nil end
    return ExposedMembers.CAI_UIManager
end

local m_CAIRows = {}     -- 本次展示的城邦条目（供 CAI 导航）
local m_CAIDialog = nil  -- CAI 对话框根 widget

local function DestroyCAIDialog()
    if m_CAIDialog == nil then return end
    local mgr = GetCAIManager()
    if mgr ~= nil then mgr:RemoveFromStack(m_CAIDialog:GetId()) end
    m_CAIDialog = nil
end

---选中状态变化后让 CAI 重读当前焦点（管理器可能被 CAI 重init，故每次动态获取）
local function RefreshCAIFocus()
    local mgr = GetCAIManager()
    if mgr ~= nil and m_CAIDialog ~= nil then mgr:Refocus() end
end

print("[Haikesi TributePanel] 脚本加载 | ChooserTributeItem=", Controls.ChooserTributeItem)

-- ===========================================================================
-- 【口径】"本局在场的城邦"只能取 PlayerManager.GetAliveMinors()
-- 规则集里的每个城邦都会占一个 PlayerConfigurations 槽位（本局实测：48 个城邦 48 个槽位全部
-- 带 CivilizationType），拿 PlayerConfigurations 全量扫会得出"48 个城邦全在本局"→ 候选池恒为空。
-- 原版 CityStates.lua / CityBannerManager.lua / AssignStartingPlots.lua 一律用
-- PlayerManager.GetAliveMinors()（两环境可用）取真正上桌的城邦，这里照抄同款口径。
-- 另注：GameInfo 行字段统一先取 local 再用——table.insert(t, nil) 不报错但长度恒为 0，
-- 行字段一旦意外为 nil 就会静默清空候选池，先取 local 是零成本的防线。
-- ===========================================================================

-- 本局在场的城邦文明类型集合
local function CollectInGameCivTypes()
    local set = {}
    if PlayerManager == nil or PlayerManager.GetAliveMinors == nil then
        print("[Haikesi TributePanel] 警告: PlayerManager.GetAliveMinors 不可用，无法判定在场城邦")
        return set
    end
    for _, pCityState in ipairs(PlayerManager.GetAliveMinors()) do
        local pc = PlayerConfigurations[pCityState:GetID()]
        local civType = pc ~= nil and pc:GetCivilizationTypeName() or nil
        if civType ~= nil and civType ~= '' then
            set[civType] = true
        end
    end
    return set
end

-- 城邦专属宗主国 trait 索引：civType → traitType
-- 两趟顺序遍历（CivilizationLeaders → LeaderTraits），每趟只读本行字段、不嵌套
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

-- 城邦是否有专属宗主国 trait（无则无效果可给，不进候选池）
local function CityStateHasUniqueTrait(civType)
    return GetCityStateTrait(civType) ~= nil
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

local function BuildCityStatePool()
    local inGameSet = CollectInGameCivTypes()
    local pool = {}
    local csTotal, inGameCount, noTraitCount = 0, 0, 0
    local inGameNames = {}
    for row in GameInfo.Civilizations() do
        -- 先取 local：行字段意外为 nil 时 table.insert 会静默空表（见文件顶口径说明）
        local civType = row.CivilizationType
        local levelType = row.StartingCivilizationLevelType
        if levelType == 'CIVILIZATION_LEVEL_CITY_STATE' and civType ~= nil and civType ~= '' then
            csTotal = csTotal + 1
            if inGameSet[civType] then
                inGameCount = inGameCount + 1
                table.insert(inGameNames, civType)
            elseif not CityStateHasUniqueTrait(civType) then
                noTraitCount = noTraitCount + 1
            else
                table.insert(pool, civType)
            end
        end
    end
    print("[Haikesi TributePanel] 城邦池: 城邦文明=" .. csTotal
        .. " / 本局在场=" .. inGameCount
        .. " / 无专属trait=" .. noTraitCount
        .. " → 候选=" .. #pool)
    if #pool == 0 then
        print("[Haikesi TributePanel] 池空明细: 本局在场城邦=" .. table.concat(inGameNames, ","))
    end
    return pool
end

local function PickRandomChoices(pool, count)
    local copy = {}
    for i, t in ipairs(pool) do copy[i] = t end
    local choices = {}
    for i = 1, math.min(count, #copy) do
        local j = math.random(i, #copy)
        copy[i], copy[j] = copy[j], copy[i]
        table.insert(choices, copy[i])
    end
    print("[Haikesi TributePanel] 抽取 choices=" .. #choices .. " 个城邦")
    return choices
end

local function AddTributeInstance(civType)
    local civ = GameInfo.Civilizations[civType]
    if civ == nil or not civ.Name then
        print("[Haikesi TributePanel] 跳过 " .. tostring(civType) .. " (查无或缺文本)")
        return
    end
    local new = m_TributeIM:GetInstance()
    if new == nil then
        print("[Haikesi TributePanel] GetInstance 返回 nil! civType=" .. civType)
        return
    end
    new.Name:SetText(Locale.Lookup(civ.Name))
    new.Info:SetText(GetSuzerainEffectText(civType))
    -- 标题颜色由 XML 的 ColorSet=ResScienceLabelCS 固定，不再用玩家色覆盖
    new.SelectorBrace:SetColor(UI.GetColorValue(1, 1, 1, 0))
    new.Button:SetVoid1(GameInfo.Civilizations[civType].Index)
    new.Button:SetSelected(false)
    new.Button:RegisterCallback(Mouse.eLClick, function()
        SelectCheck(new)
    end)
    table.insert(m_CAIRows, new)
end

function SelectCheck(new)
    if new ~= m_SelectedInst then
        if m_SelectedInst ~= nil then
            m_SelectedInst.Button:SetSelected(false)
            m_SelectedInst.SelectorBrace:SetColor(UI.GetColorValue(1, 1, 1, 0))
        end
        new.SelectorBrace:SetColor(UI.GetColorValue(1, 1, 1, 1))
        new.Button:SetSelected(true)
        m_SelectedInst = new
        Controls.ConfirmButton:SetDisabled(false)
    else
        new.SelectorBrace:SetColor(UI.GetColorValue(1, 1, 1, 0))
        new.Button:SetSelected(false)
        m_SelectedInst = nil
        Controls.ConfirmButton:SetDisabled(true)
    end
end

-- 构建 CAI 无障碍对话框：城邦条目（单选）+ 确认按钮
local function BuildCAIDialog()
    DestroyCAIDialog()
    local mgr = GetCAIManager()
    if mgr == nil or #m_CAIRows == 0 then return end

    local rows = {}
    for _, inst in ipairs(m_CAIRows) do
        local row = mgr:CreateWidget(mgr:GenerateWidgetId("HaikesiTributeRow"), "Button", {
            Label = function()
                local name = inst.Name:GetText() or ""
                local info = inst.Info:GetText() or ""
                if info == "" then return name end
                return name .. "。" .. info
            end,
            StateGetter = function()
                if m_SelectedInst == inst then return Locale.Lookup("LOC_HAIKESI_CAI_SELECTED") end
                return ""
            end,
        })
        row:On("activate", function()
            SelectCheck(inst)
            RefreshCAIFocus()
        end)
        rows[#rows + 1] = row
    end

    local confirm = mgr:CreateWidget(mgr:GenerateWidgetId("HaikesiTributeConfirm"), "Button", {
        Label = function() return Locale.Lookup("LOC_HAIKESI_TRIBUTE_CONFIRM") end,
        DisabledPredicate = function() return Controls.ConfirmButton:IsDisabled() end,
    })
    confirm:On("activate", function() OnConfirm() end)

    local dialog = mgr:CreateWidget(mgr:GenerateWidgetId("HaikesiTributeDialog"), "Dialog", {
        Label = function() return Locale.Lookup("LOC_HAIKESI_TRIBUTE_PANEL_TITLE") end,
    })
    dialog:AddChildren(rows)
    dialog:SetButtons({ confirm }, 1)
    m_CAIDialog = dialog
    mgr:Push(dialog, { priority = PopupPriority.High, focus = rows[1] })
end

-- 空态 CAI 对话框：一条说明 + 关闭键（无障碍用户也要能知道"本局无可进贡城邦"）
local function BuildCAIEmptyDialog()
    DestroyCAIDialog()
    local mgr = GetCAIManager()
    if mgr == nil then return end
    local closeBtn = mgr:CreateWidget(mgr:GenerateWidgetId("HaikesiTributeEmptyClose"), "Button", {
        Label = function() return Locale.Lookup("LOC_HAIKESI_PANEL_HIDE") end,
    })
    closeBtn:On("activate", function() Close() end)
    local dialog = mgr:CreateWidget(mgr:GenerateWidgetId("HaikesiTributeEmptyDialog"), "Dialog", {
        Label = function() return Locale.Lookup("LOC_HAIKESI_TRIBUTE_EMPTY") end,
    })
    dialog:SetButtons({ closeBtn }, 1)
    m_CAIDialog = dialog
    mgr:Push(dialog, { priority = PopupPriority.High, focus = closeBtn })
end

-- context 真正显示时回调（QueuePopup 后引擎调用）
function OnShow()
    print("[Haikesi TributePanel] OnShow 触发")
    -- 先复位标题（空态会把它换成说明文案，下次正常打开要还原）
    Controls.ChooserStatusMessage:SetText(Locale.Lookup("LOC_HAIKESI_TRIBUTE_PANEL_TITLE"))
    if m_EmptyPool then
        m_TributeIM:DestroyInstances()
        m_SelectedInst = nil
        m_CAIRows = {}
        Controls.ConfirmButton:SetDisabled(true)
        Controls.ChooserStatusMessage:SetText(Locale.Lookup("LOC_HAIKESI_TRIBUTE_EMPTY"))
        BuildCAIEmptyDialog()
        print("[Haikesi TributePanel] 空态展示完成（无可进贡城邦）")
        return
    end
    if m_PendingChoices and #m_PendingChoices > 0 then
        m_TributeIM:DestroyInstances()
        m_SelectedInst = nil
        Controls.ConfirmButton:SetDisabled(true)
        m_CAIRows = {}
        local created = 0
        for i, civType in ipairs(m_PendingChoices) do
            AddTributeInstance(civType)
            created = created + 1
        end
        -- 不清空 m_PendingChoices：保留随机结果，下次打开复用（确认选择后才重置）
        BuildCAIDialog()
        print("[Haikesi TributePanel] Refresh 完成, 创建=" .. created)
    end
end

function OnConfirm()
    if m_SelectedInst == nil then return end
    local civIndex = m_SelectedInst.Button:GetVoid1()
    local civType = nil
    for row in GameInfo.Civilizations() do
        if row.Index == civIndex then civType = row.CivilizationType; break end
    end
    if civType == nil then return end
    print("[Haikesi TributePanel] ★ 确认进贡城邦: " .. civType)
    local param = {}
    param['OnStart'] = 'HaikesiSelectTribute'
    param['CivilizationType'] = civType
    UI.RequestPlayerOperation(Game.GetLocalPlayer(), PlayerOperations.EXECUTE_SCRIPT, param)
    UI.PlaySound("Confirm_Dedication")
    -- 确认选择后重置随机结果，下次打开重新随机
    m_PendingChoices = nil
    Close()
end

function Open()
    print("[Haikesi TributePanel] Open 被调用")
    if Game.GetLocalPlayer() == -1 then return end
    -- 已有随机结果则复用，不重新随机（确认选择后 OnConfirm 会置 nil）
    if not m_PendingChoices or #m_PendingChoices == 0 then
        local pool = BuildCityStatePool()
        if #pool == 0 then
            -- 兜底：不再静默 return（玩家会以为点了没反应），改为弹空态说明面板
            print("[Haikesi TributePanel] 城邦池为空，改为空态提示")
            m_EmptyPool = true
            m_PendingChoices = nil
        else
            m_EmptyPool = false
            m_PendingChoices = PickRandomChoices(pool, 15)
        end
    else
        m_EmptyPool = false
        print("[Haikesi TributePanel] 复用已有随机结果，不重新随机")
    end
    if not UIManager:IsInPopupQueue(ContextPtr) then
        local kParameters = {}
        kParameters.RenderAtCurrentParent = true
        kParameters.InputAtCurrentParent = true
        kParameters.AlwaysVisibleInQueue = false
        UIManager:QueuePopup(ContextPtr, PopupPriority.Low, kParameters)
    end
    UI.PlaySound("CityStates_Panel_Open")
    print("[Haikesi TributePanel] QueuePopup 已执行")
end

function Close()
    if UIManager:IsInPopupQueue(ContextPtr) then
        UIManager:DequeuePopup(ContextPtr)
        UI.PlaySound("CityStates_Panel_Close")
    end
    -- 显式隐藏：确保下次 QueuePopup 从隐藏态重新显示（与 Ability Panel 一致的加固）
    ContextPtr:SetHide(true)
end

function OnToggle_TributePanel()
    -- 触发语义 = 进贡 → 总是打开城邦选择窗（非开合切换）
    -- 若上次关闭异常残留 in queue，先强制出队 + 隐藏，避免 toggle 误走 Close 导致不弹
    if UIManager:IsInPopupQueue(ContextPtr) then
        UIManager:DequeuePopup(ContextPtr)
    end
    ContextPtr:SetHide(true)
    Open()
end

function OnInputHandler(pInputStruct)
    -- CAI 优先消费导航/激活键；未消费再走本面板的 ESC 关闭
    local mgr = GetCAIManager()
    if mgr ~= nil and m_CAIDialog ~= nil and mgr:GetTop() == m_CAIDialog and not ContextPtr:IsHidden() then
        if mgr:HandleInput(pInputStruct) then return true end
    end
    local uiMsg = pInputStruct:GetMessageType()
    if uiMsg == KeyEvents.KeyUp and pInputStruct:GetKey() == Keys.VK_ESCAPE then
        Close()
        return true
    end
    return false
end

function OnLocalPlayerChanged()
    m_PendingChoices = nil
    m_EmptyPool = false
    m_SelectedInst = nil
    Close()
end

local function OnDiscardConfirmed(discardedRelicTypes)
    local localPlayerID = Game.GetLocalPlayer()
    local pPlayer = (localPlayerID ~= nil and localPlayerID ~= PlayerTypes.NONE) and Players[localPlayerID] or nil
    local pending = pPlayer and (tonumber(pPlayer:GetProperty('PROP_NW_HAIKESI_PENDING_TRIBUTE')) or 0) or 0
    if (discardedRelicTypes ~= nil and discardedRelicTypes['TRIBUTERUNE']) or pending <= 0 then
        m_PendingChoices = nil
        m_EmptyPool = false
        m_SelectedInst = nil
        if not ContextPtr:IsHidden() then
            Close()
        end
    end
end

local m_Initialized = false

function OnShutdown()
    m_Initialized = false
    Events.LoadScreenClose.Remove(Haikesi_TributePanel_Initialize)
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged)
    LuaEvents.Haikesi_OpenTributePanel.Remove(OnToggle_TributePanel)
    LuaEvents.Haikesi_DiscardConfirmed.Remove(OnDiscardConfirmed)
    DestroyCAIDialog()
    m_TributeIM:DestroyInstances()
    m_PendingChoices = nil
    m_EmptyPool = false
    m_SelectedInst = nil
    if UIManager:IsInPopupQueue(ContextPtr) then
        UIManager:DequeuePopup(ContextPtr)
    end
end

function Haikesi_TributePanel_Initialize()
    if m_Initialized then return end
    m_Initialized = true
    print("[Haikesi TributePanel] Initialize 执行")
    ContextPtr:SetHide(true)
    ContextPtr:SetInputHandler(OnInputHandler, true)
    ContextPtr:SetShowHandler(OnShow)
    ContextPtr:SetHideHandler(DestroyCAIDialog)

    Controls.ConfirmButton:RegisterCallback(Mouse.eLClick, OnConfirm)
    -- 绑定 ModalScreenWide Style 内置的关闭按钮（图鉴同款）
    if Controls.ModalScreenClose then
        Controls.ModalScreenClose:RegisterCallback(Mouse.eLClick, Close)
        Controls.ModalScreenClose:SetHide(false)
    else
        print("[Haikesi TributePanel] 警告: Controls.ModalScreenClose 不存在")
    end
    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged)
    LuaEvents.Haikesi_OpenTributePanel.Add(OnToggle_TributePanel)
    LuaEvents.Haikesi_DiscardConfirmed.Add(OnDiscardConfirmed)
    print("[Haikesi TributePanel] 已注册 LuaEvents.Haikesi_OpenTributePanel + SetShowHandler")
end

function OnInit(isReload)
    -- 严禁在热重载时无条件 Open()，避免未选择进贡的玩家在 UI 重载时越权弹窗；
    -- 但必须重新执行初始化以恢复事件监听，防止 UI 热重载后无法再打开进贡窗。
    ContextPtr:SetHide(true)
    if isReload then
        Haikesi_TributePanel_Initialize()
    end
end

ContextPtr:SetInitHandler(OnInit)
ContextPtr:SetShutdown(OnShutdown)
Events.LoadScreenClose.Add(Haikesi_TributePanel_Initialize)
print('[Haikesi TributePanel] Loaded Success.')
