-- ===========================================================================
-- Haikesi_Ability_Panel.lua - 仿生模仿(MIMICRUNE) 能力选择弹窗
-- 外层用图鉴同款 Modal 结构（QueuePopup + SetShowHandler）
-- Instance 复用炎 mod TraitInstance 结构（已验证可用）
-- 由 UI 层 LuaEvents.Haikesi_OpenAbilityPanel() 触发
-- 本地 math.random 从原版文明/领袖 Trait 抽 8 项展示
-- 玩家单选确认后经 EXECUTE_SCRIPT(OnStart='HaikesiSelectAbility') 下发
-- ===========================================================================
include("InstanceManager")

local m_AbilityIM = InstanceManager:new("HaikesiAbilityEntry", "Top", Controls.ChooserTraitItem)
local m_SelectedInst
local m_PendingChoices = nil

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

local m_CAIRows = {}     -- 本次展示的能力条目（供 CAI 导航）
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

print("[Haikesi AbilityPanel] 脚本加载 | ChooserTraitItem=", Controls.ChooserTraitItem)

local function PlayerHasTrait(playerID, traitType)
    if playerID == nil or playerID == PlayerTypes.NONE then return false end
    local pPlayer = Players[playerID]
    if pPlayer == nil then return false end
    return (pPlayer:GetProperty('PROPERTY_' .. traitType) or 0) > 0
end

local function BuildAbilityPool()
    local pool = {}
    local seen = {}
    local localPlayerID = Game.GetLocalPlayer()
    print("[Haikesi AbilityPanel] BuildAbilityPool 开始, localPlayerID=" .. tostring(localPlayerID))

    local civCount = 0
    for row in GameInfo.CivilizationTraits() do
        local civ = GameInfo.Civilizations[row.CivilizationType]
        if civ and civ.StartingCivilizationLevelType == 'CIVILIZATION_LEVEL_FULL_CIV' then
            seen[row.TraitType] = true
            civCount = civCount + 1
        end
    end
    print("[Haikesi AbilityPanel] CivilizationTraits 收集=" .. civCount)

    local leaderCount = 0
    for row in GameInfo.LeaderTraits() do
        local leader = GameInfo.Leaders[row.LeaderType]
        if leader and leader.InheritFrom == 'LEADER_DEFAULT' then
            seen[row.TraitType] = true
            leaderCount = leaderCount + 1
        end
    end
    print("[Haikesi AbilityPanel] LeaderTraits 收集=" .. leaderCount)

    local skippedInternal, skippedNoText, skippedGrants, skippedOwned = 0, 0, 0, 0
    for traitType in pairs(seen) do
        local t = GameInfo.Traits[traitType]
        if t == nil then
            skippedNoText = skippedNoText + 1
        elseif (t.InternalOnly or 0) == 1 then
            skippedInternal = skippedInternal + 1
        elseif not (t.Name and t.Description) then
            skippedNoText = skippedNoText + 1
        else
            local grantsThing = false
            for r in GameInfo.Improvements() do if r.TraitType == traitType then grantsThing = true; break end end
            if not grantsThing then for r in GameInfo.Units() do if r.TraitType == traitType then grantsThing = true; break end end end
            if not grantsThing then for r in GameInfo.Buildings() do if r.TraitType == traitType then grantsThing = true; break end end end
            if not grantsThing then for r in GameInfo.Districts() do if r.TraitType == traitType then grantsThing = true; break end end end
            if grantsThing then
                skippedGrants = skippedGrants + 1
            elseif PlayerHasTrait(localPlayerID, traitType) then
                skippedOwned = skippedOwned + 1
            else
                table.insert(pool, traitType)
            end
        end
    end
    print(string.format("[Haikesi AbilityPanel] 能力池完成: pool=%d (跳过 internal=%d noText=%d grants=%d owned=%d)",
        #pool, skippedInternal, skippedNoText, skippedGrants, skippedOwned))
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
    print("[Haikesi AbilityPanel] 抽取 choices=" .. #choices .. " 项: " .. table.concat(choices, ", "))
    return choices
end

local function AddAbilityInstance(traitType)
    local t = GameInfo.Traits[traitType]
    if t == nil or not t.Name or not t.Description then
        print("[Haikesi AbilityPanel] 跳过 " .. tostring(traitType) .. " (查无或缺文本)")
        return
    end
    local new = m_AbilityIM:GetInstance()
    if new == nil then
        print("[Haikesi AbilityPanel] GetInstance 返回 nil! traitType=" .. traitType)
        return
    end
    new.Name:SetText(Locale.Lookup(t.Name))
    new.Info:SetText(Locale.Lookup(t.Description))
    -- 标题颜色由 XML 的 ColorSet=ResScienceLabelCS 固定，不再用玩家色覆盖
    new.SelectorBrace:SetColor(UI.GetColorValue(1, 1, 1, 0))
    new.Button:SetVoid1(GameInfo.Traits[traitType].Index)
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

-- 构建 CAI 无障碍对话框：能力条目（单选）+ 确认按钮
local function BuildCAIDialog()
    DestroyCAIDialog()
    local mgr = GetCAIManager()
    if mgr == nil or #m_CAIRows == 0 then return end

    local rows = {}
    for _, inst in ipairs(m_CAIRows) do
        local row = mgr:CreateWidget(mgr:GenerateWidgetId("HaikesiAbilityRow"), "Button", {
            Label = function()
                return (inst.Name:GetText() or "") .. "。" .. (inst.Info:GetText() or "")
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

    local confirm = mgr:CreateWidget(mgr:GenerateWidgetId("HaikesiAbilityConfirm"), "Button", {
        Label = function() return Locale.Lookup("LOC_HAIKESI_ABILITY_CONFIRM") end,
        DisabledPredicate = function() return Controls.ConfirmButton:IsDisabled() end,
    })
    confirm:On("activate", function() OnConfirm() end)

    local dialog = mgr:CreateWidget(mgr:GenerateWidgetId("HaikesiAbilityDialog"), "Dialog", {
        Label = function() return Locale.Lookup("LOC_HAIKESI_ABILITY_PANEL_TITLE") end,
    })
    dialog:AddChildren(rows)
    dialog:SetButtons({ confirm }, 1)
    m_CAIDialog = dialog
    mgr:Push(dialog, { priority = PopupPriority.High, focus = rows[1] })
end

-- context 真正显示时回调（QueuePopup 后引擎调用）
function OnShow()
    print("[Haikesi AbilityPanel] OnShow 触发")
    if m_PendingChoices and #m_PendingChoices > 0 then
        m_AbilityIM:DestroyInstances()
        m_SelectedInst = nil
        Controls.ConfirmButton:SetDisabled(true)
        m_CAIRows = {}
        local created = 0
        for i, traitType in ipairs(m_PendingChoices) do
            AddAbilityInstance(traitType)
            created = created + 1
        end
        -- 不清空 m_PendingChoices：保留随机结果，下次打开复用（确认选择后才重置）
        BuildCAIDialog()
        print("[Haikesi AbilityPanel] Refresh 完成, 创建=" .. created)
    end
end

function Refresh()
    -- 兼容直接调用（现已由 OnShow 处理）
    if m_PendingChoices then
        OnShow()
    end
end

function OnConfirm()
    if m_SelectedInst == nil then return end
    local traitIndex = m_SelectedInst.Button:GetVoid1()
    local traitType = nil
    for row in GameInfo.Traits() do
        if row.Index == traitIndex then traitType = row.TraitType; break end
    end
    if traitType == nil then return end
    print("[Haikesi AbilityPanel] ★ 确认选择能力: " .. traitType)
    local param = {}
    param['OnStart'] = 'HaikesiSelectAbility'
    param['TraitType'] = traitType
    UI.RequestPlayerOperation(Game.GetLocalPlayer(), PlayerOperations.EXECUTE_SCRIPT, param)
    UI.PlaySound("Confirm_Dedication")
    -- 确认选择后重置随机结果，下次打开重新随机
    m_PendingChoices = nil
    Close()
end

function Open()
    print("[Haikesi AbilityPanel] Open 被调用")
    if Game.GetLocalPlayer() == -1 then return end
    -- 已有随机结果则复用，不重新随机（确认选择后 OnConfirm 会置 nil）
    if not m_PendingChoices or #m_PendingChoices == 0 then
        local pool = BuildAbilityPool()
        if #pool == 0 then
            print("[Haikesi AbilityPanel] 能力池为空，跳过")
            return
        end
        m_PendingChoices = PickRandomChoices(pool, 8)
    else
        print("[Haikesi AbilityPanel] 复用已有随机结果，不重新随机")
    end
    if not UIManager:IsInPopupQueue(ContextPtr) then
        local kParameters = {}
        kParameters.RenderAtCurrentParent = true
        kParameters.InputAtCurrentParent = true
        kParameters.AlwaysVisibleInQueue = false
        UIManager:QueuePopup(ContextPtr, PopupPriority.Low, kParameters)
    end
    UI.PlaySound("CityStates_Panel_Open")
    print("[Haikesi AbilityPanel] QueuePopup 已执行")
end

function Close()
    if UIManager:IsInPopupQueue(ContextPtr) then
        UIManager:DequeuePopup(ContextPtr)
        UI.PlaySound("CityStates_Panel_Close")
    end
    -- 显式隐藏：确保下次 QueuePopup 从隐藏态重新显示（Dequeue 隐式隐藏是惯例，但显式更稳）
    ContextPtr:SetHide(true)
end

function OnToggle_AbilityPanel()
    -- 触发语义 = 获得评鉴 → 总是打开能力窗（非开合切换）
    -- 若上次关闭异常残留 in queue，先强制出队 + 隐藏，避免 toggle 误走 Close 导致"关闭后不再弹出"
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
    m_SelectedInst = nil
    Close()
end

local function OnDiscardConfirmed(discardedRelicTypes)
    local localPlayerID = Game.GetLocalPlayer()
    local pPlayer = (localPlayerID ~= nil and localPlayerID ~= PlayerTypes.NONE) and Players[localPlayerID] or nil
    local pending = pPlayer and (tonumber(pPlayer:GetProperty('PROP_NW_HAIKESI_PENDING_MIMIC')) or 0) or 0
    if (discardedRelicTypes ~= nil and discardedRelicTypes['MIMICRUNE']) or pending <= 0 then
        m_PendingChoices = nil
        m_SelectedInst = nil
        if not ContextPtr:IsHidden() then
            Close()
        end
    end
end

local m_Initialized = false

function OnShutdown()
    m_Initialized = false
    Events.LoadScreenClose.Remove(Haikesi_AbilityPanel_Initialize)
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged)
    LuaEvents.Haikesi_OpenAbilityPanel.Remove(OnToggle_AbilityPanel)
    LuaEvents.Haikesi_DiscardConfirmed.Remove(OnDiscardConfirmed)
    DestroyCAIDialog()
    m_AbilityIM:DestroyInstances()
    m_PendingChoices = nil
    m_SelectedInst = nil
    if UIManager:IsInPopupQueue(ContextPtr) then
        UIManager:DequeuePopup(ContextPtr)
    end
end

function Haikesi_AbilityPanel_Initialize()
    if m_Initialized then return end
    m_Initialized = true
    print("[Haikesi AbilityPanel] Initialize 执行")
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
        print("[Haikesi AbilityPanel] 警告: Controls.ModalScreenClose 不存在")
    end
    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged)
    LuaEvents.Haikesi_OpenAbilityPanel.Add(OnToggle_AbilityPanel)
    LuaEvents.Haikesi_DiscardConfirmed.Add(OnDiscardConfirmed)
    print("[Haikesi AbilityPanel] 已注册 LuaEvents.Haikesi_OpenAbilityPanel + SetShowHandler")
end

function OnInit(isReload)
    -- 严禁在热重载时无条件 Open()，避免未选择评荐的玩家在 UI 重载时越权弹窗；
    -- 但必须重新执行初始化以恢复事件监听，防止 UI 热重载后无法再打开能力窗。
    ContextPtr:SetHide(true)
    if isReload then
        Haikesi_AbilityPanel_Initialize()
    end
end

ContextPtr:SetInitHandler(OnInit)
ContextPtr:SetShutdown(OnShutdown)
Events.LoadScreenClose.Add(Haikesi_AbilityPanel_Initialize)
