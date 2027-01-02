-- ===========================================================================
-- Haikesi_Discard_Panel.lua — 海克斯超限舍弃选择弹窗
--
-- 触发时机：Haikesi_Panel 确认选卡时，若 (当前持有数 + 本轮新卡数) > 房间上限，
-- 不立即发包，而是携带 pendingPayload 打开本面板。
-- 玩家可从【本轮新选海克斯】或【当前已持有海克斯】中勾选 needDiscard 个舍弃：
--   - 舍弃刚拿的新卡：不触发任何效果（防白嫖），消耗本轮机会
--   - 舍弃已有旧卡：立即消除持续效果，保留已产生的一次性影响
-- 选满后点击确认：打包为单次原子 EXECUTE_SCRIPT 下发服务端；
-- 服务端提交后仅对最终保留集合中存在的 MIMICRUNE / TRIBUTERUNE 弹出后续选择窗。
-- ===========================================================================
include("InstanceManager")

local m_EntryIM = InstanceManager:new("HaikesiDiscardEntry", "Top", Controls.DiscardItemStack)

local RELIC_COUNT_KEY     = 'PROP_NW_HAIKESI_RELIC_COUNT'
local RELIC_SLOT_PREFIX   = 'PROP_NW_HAIKESI_RELIC_'
local RELIC_META_PREFIX   = 'PROP_NW_HAIKESI_RELIC_META_'
local RELICS_PROP_KEY     = 'PROP_NW_HAIKESI_RELICS'

local m_PendingPayload = nil
local m_SelectedKeys   = {}   -- [itemKey] = { kind="NEW"|"OLD", index=number }
local m_SelectedCount  = 0
local m_EntryInstances = {}   -- [itemKey] = inst
local m_IsSubmitting   = false

-- 缓存：判断一个 RelicType 是否全部为 ONE_SHOT（用于展示友好提示标签）
local g_RelicIsPureOneShot = nil
local function IsRelicPureOneShot(relicType)
    if g_RelicIsPureOneShot == nil then
        g_RelicIsPureOneShot = {}
        local hasAny = {}
        local hasOngoing = {}
        if GameInfo.Haikesi_Cap_Modifier_Registry ~= nil then
            for row in GameInfo.Haikesi_Cap_Modifier_Registry() do
                local rt = row.RelicType
                if rt ~= nil then
                    hasAny[rt] = true
                    if row.Mode ~= 'ONE_SHOT' then
                        hasOngoing[rt] = true
                    end
                end
            end
        end
        for rt, _ in pairs(hasAny) do
            g_RelicIsPureOneShot[rt] = (not hasOngoing[rt])
        end
        -- Pure Lua one-shot relics
        g_RelicIsPureOneShot['CIRCLEOFDEATHRUNE'] = true
        -- Pure Lua ongoing relics
        g_RelicIsPureOneShot['TELEPORTATIONRUNE'] = false
        g_RelicIsPureOneShot['QUANTUMCOMPUTINGRUNE'] = false
        g_RelicIsPureOneShot['DICEMANIACRUNE'] = false
        g_RelicIsPureOneShot['DOUBLEEXISTENCERUNE'] = false
        g_RelicIsPureOneShot['MIMICRUNE'] = false
        g_RelicIsPureOneShot['TRIBUTERUNE'] = false
    end
    return g_RelicIsPureOneShot[relicType] == true
end

local GENERIC_MINOR_TRAITS = {
    MINOR_CIV_SCIENTIFIC_TRAIT   = true,
    MINOR_CIV_RELIGIOUS_TRAIT    = true,
    MINOR_CIV_TRADE_TRAIT        = true,
    MINOR_CIV_CULTURAL_TRAIT     = true,
    MINOR_CIV_MILITARISTIC_TRAIT = true,
    MINOR_CIV_INDUSTRIAL_TRAIT   = true,
}

local g_CivTraitIndex = nil
local function GetCityStateTrait(civType)
    if civType == nil or civType == '' then return nil end
    if g_CivTraitIndex == nil then
        g_CivTraitIndex = {}
        local leaderToCiv = {}
        for row in GameInfo.CivilizationLeaders() do
            if row.LeaderType ~= nil and row.CivilizationType ~= nil then
                leaderToCiv[row.LeaderType] = row.CivilizationType
            end
        end
        for row in GameInfo.LeaderTraits() do
            local lt, tt = row.LeaderType, row.TraitType
            local ct = lt ~= nil and leaderToCiv[lt] or nil
            if ct ~= nil and tt ~= nil and not GENERIC_MINOR_TRAITS[tt] and g_CivTraitIndex[ct] == nil then
                g_CivTraitIndex[ct] = tt
            end
        end
    end
    local tt = g_CivTraitIndex[civType]
    if tt ~= nil then return tt end
    local suffix = string.match(civType, '^CIVILIZATION_(.+)$')
    if suffix ~= nil then
        local cand = 'MINOR_CIV_' .. suffix .. '_TRAIT'
        if GameInfo.Traits[cand] ~= nil then return cand end
    end
    return nil
end

local function GetActiveSlotEntriesForLocal()
    local entries = {}
    local localPlayerID = Game.GetLocalPlayer()
    local pLocal = Players[localPlayerID]
    if pLocal == nil then return entries end

    local count = tonumber(pLocal:GetProperty(RELIC_COUNT_KEY) or 0) or 0
    if count > 0 then
        for i = 1, count do
            local rt = pLocal:GetProperty(RELIC_SLOT_PREFIX .. i)
            if rt ~= nil and GameInfo.Haikesi_Relics[rt] ~= nil then
                local meta = pLocal:GetProperty(RELIC_META_PREFIX .. i)
                table.insert(entries, {
                    slotIndex = i,
                    relicType = rt,
                    meta = (meta ~= nil and tostring(meta)) or '',
                })
            end
        end
    end
    if #entries > 0 then return entries end

    local prop = pLocal:GetProperty(RELICS_PROP_KEY) or ""
    if prop ~= "" then
        local idxToType = {}
        for row in GameInfo.Haikesi_Relics() do idxToType[row.Index] = row.RelicType end
        local slot = 0
        for idxStr in string.gmatch(prop, "[^|]+") do
            local rt = idxToType[tonumber(idxStr)]
            if rt ~= nil then
                slot = slot + 1
                table.insert(entries, { slotIndex = slot, relicType = rt, meta = '' })
            end
        end
    end
    return entries
end

local function UpdateHeaderAndConfirm()
    if m_PendingPayload == nil then return end
    local need = m_PendingPayload.needDiscard or 1
    Controls.DiscardTitle:SetText(Locale.Lookup("LOC_HAIKESI_DISCARD_TITLE", need, m_SelectedCount))
    Controls.ConfirmButton:SetDisabled(m_IsSubmitting or m_SelectedCount ~= need)
end

local function ToggleEntrySelection(itemKey, kind, index, relicType)
    if m_PendingPayload == nil or m_IsSubmitting then return end
    local inst = m_EntryInstances[itemKey]
    if inst == nil then return end

    local need = m_PendingPayload.needDiscard or 1
    if m_SelectedKeys[itemKey] ~= nil then
        m_SelectedKeys[itemKey] = nil
        m_SelectedCount = math.max(0, m_SelectedCount - 1)
        inst.Button:SetSelected(false)
        inst.SelectorBrace:SetColor(UI.GetColorValue(1, 1, 1, 0))
    else
        if m_SelectedCount >= need then
            -- If single-discard mode (need == 1), switch selection smoothly
            if need == 1 then
                for prevKey, _ in pairs(m_SelectedKeys) do
                    local prevInst = m_EntryInstances[prevKey]
                    if prevInst ~= nil then
                        prevInst.Button:SetSelected(false)
                        prevInst.SelectorBrace:SetColor(UI.GetColorValue(1, 1, 1, 0))
                    end
                    m_SelectedKeys[prevKey] = nil
                end
                m_SelectedCount = 0
            else
                return
            end
        end
        m_SelectedKeys[itemKey] = { kind = kind, index = index, relicType = relicType }
        m_SelectedCount = m_SelectedCount + 1
        inst.Button:SetSelected(true)
        inst.SelectorBrace:SetColor(UI.GetColorValue(1, 0.35, 0.25, 1))
    end
    UI.PlaySound("Main_Menu_Mouse_Over")
    UpdateHeaderAndConfirm()
end

local function AddDiscardRow(itemKey, kind, index, relicType, meta, isLockedBody)
    local relicDef = GameInfo.Haikesi_Relics[relicType]
    if relicDef == nil then return end

    local inst = m_EntryIM:GetInstance()
    if inst == nil then return end

    inst.RelicIcon:SetIcon(relicDef.Icon)

    local nameText = Locale.Lookup(relicDef.Name)
    local descText = Locale.Lookup(relicDef.Description) or ""

    if kind == "OLD" then
        if relicType == 'MIMICRUNE' then
            if meta ~= nil and meta ~= '' then
                local tInfo = GameInfo.Traits[meta]
                if tInfo ~= nil and tInfo.Name ~= nil then
                    nameText = nameText .. " · " .. Locale.Lookup(tInfo.Name)
                    if tInfo.Description ~= nil then
                        descText = Locale.Lookup(tInfo.Description)
                    end
                end
            else
                nameText = nameText .. " " .. Locale.Lookup("LOC_HAIKESI_DISCARD_TAG_PENDING_CHOICE")
            end
        elseif relicType == 'TRIBUTERUNE' then
            if meta ~= nil and meta ~= '' then
                local cInfo = GameInfo.Civilizations[meta]
                if cInfo ~= nil and cInfo.Name ~= nil then
                    nameText = nameText .. " · " .. Locale.Lookup(cInfo.Name)
                    local tt = GetCityStateTrait(meta)
                    local tInfo = tt ~= nil and GameInfo.Traits[tt] or nil
                    if tInfo ~= nil and tInfo.Description ~= nil then
                        descText = Locale.Lookup(tInfo.Description)
                    end
                end
            else
                nameText = nameText .. " " .. Locale.Lookup("LOC_HAIKESI_DISCARD_TAG_PENDING_CHOICE")
            end
        end
    end

    local tagText = ""
    if isLockedBody then
        tagText = Locale.Lookup("LOC_HAIKESI_DISCARD_TAG_DOUBLE_LOCKED")
    elseif kind == "NEW" then
        tagText = Locale.Lookup("LOC_HAIKESI_DISCARD_TAG_NEW")
    elseif IsRelicPureOneShot(relicType) then
        tagText = Locale.Lookup("LOC_HAIKESI_DISCARD_TAG_OLD_ONESHOT")
    else
        tagText = Locale.Lookup("LOC_HAIKESI_DISCARD_TAG_OLD_ONGOING")
    end
    if relicDef.IsRepeatable == 1 then
        tagText = tagText .. " " .. Locale.Lookup("LOC_HAIKESI_DISCARD_TAG_REPEATABLE")
    end

    inst.RelicName:SetText(nameText)
    inst.RelicTag:SetText(tagText)
    inst.RelicDesc:SetText(descText)

    inst.Button:SetSelected(false)
    inst.Button:SetDisabled(isLockedBody == true)
    inst.SelectorBrace:SetColor(UI.GetColorValue(1, 1, 1, 0))
    if not isLockedBody then
        inst.Button:RegisterCallback(Mouse.eLClick, function()
            ToggleEntrySelection(itemKey, kind, index, relicType)
        end)
    else
        inst.Button:ClearCallback(Mouse.eLClick)
    end

    m_EntryInstances[itemKey] = inst
end

local function PopulateList()
    m_EntryIM:ResetInstances()
    m_SelectedKeys = {}
    m_SelectedCount = 0
    m_EntryInstances = {}
    m_IsSubmitting = false

    if m_PendingPayload == nil then return end

    -- 1. Newly selected candidate cards first (player may discard newly picked cards!)
    -- 若主选为手快全拿(DOUBLEEXISTENCERUNE)并附带了其他新卡，或骰子狂人(DICEMANIACRUNE)附带了额外随机新卡，
    -- 禁止本轮单独舍弃其本体来规避副作用或白嫖附赠卡（如需放弃请点击返回重选或舍弃附赠卡）
    if m_PendingPayload.newCards ~= nil then
        local hasDoubleBundle = (#m_PendingPayload.newCards > 1 and m_PendingPayload.newCards[1].relicType == 'DOUBLEEXISTENCERUNE')
        local hasBonusCards = (m_PendingPayload.extraRelicTypes ~= nil and #m_PendingPayload.extraRelicTypes > 0)
        if not hasBonusCards and #m_PendingPayload.newCards > 1 then
            for _, c in ipairs(m_PendingPayload.newCards) do
                if c.isSelection == false then
                    hasBonusCards = true
                    break
                end
            end
        end
        for i, card in ipairs(m_PendingPayload.newCards) do
            local lockBody = (hasDoubleBundle and i == 1)
                or (hasBonusCards and card.relicType == 'DICEMANIACRUNE')
            AddDiscardRow("NEW_" .. i, "NEW", i, card.relicType, '', lockBody)
        end
    end

    -- 2. Existing active relic slots
    local existing = GetActiveSlotEntriesForLocal()
    for _, e in ipairs(existing) do
        AddDiscardRow("OLD_" .. e.slotIndex, "OLD", e.slotIndex, e.relicType, e.meta, false)
    end

    Controls.DiscardItemStack:CalculateSize()
    Controls.DiscardScroll:CalculateSize()
    Controls.DiscardScroll:SetScrollValue(0)
    UpdateHeaderAndConfirm()
end

local function ClosePopup()
    if UIManager:IsInPopupQueue(ContextPtr) then
        UIManager:DequeuePopup(ContextPtr)
        UI.PlaySound("UI_Screen_Close")
    end
    ContextPtr:SetHide(true)
end

local function OnConfirmDiscard()
    if m_PendingPayload == nil or m_IsSubmitting then return end
    local need = m_PendingPayload.needDiscard or 1
    if m_SelectedCount ~= need then return end

    m_IsSubmitting = true
    Controls.ConfirmButton:SetDisabled(true)

    local discardOldSlots = {}
    local discardNewIndices = {}
    local discardNewSet = {}
    local discardedRelicTypes = {}

    for _, sel in pairs(m_SelectedKeys) do
        if sel.kind == "OLD" then
            table.insert(discardOldSlots, sel.index)
            if sel.relicType ~= nil then
                discardedRelicTypes[sel.relicType] = true
            end
        elseif sel.kind == "NEW" then
            table.insert(discardNewIndices, sel.index)
            discardNewSet[sel.index] = true
        end
    end
    table.sort(discardOldSlots)
    table.sort(discardNewIndices)

    local param = m_PendingPayload.param
    param['DiscardOldSlots'] = discardOldSlots
    param['DiscardNewIndices'] = discardNewIndices

    local localPlayerID = Game.GetLocalPlayer()
    UI.RequestPlayerOperation(localPlayerID, PlayerOperations.EXECUTE_SCRIPT, param)

    -- Check which follow-up panels should open ONLY for RETAINED new cards
    local shouldOpenMimic = false
    local shouldOpenTribute = false
    if m_PendingPayload.newCards ~= nil then
        for i, card in ipairs(m_PendingPayload.newCards) do
            if not discardNewSet[i] then
                if card.relicType == 'MIMICRUNE' then
                    shouldOpenMimic = true
                elseif card.relicType == 'TRIBUTERUNE' then
                    shouldOpenTribute = true
                end
            end
        end
    end

    m_PendingPayload = nil
    m_SelectedKeys = {}
    m_SelectedCount = 0
    m_IsSubmitting = false

    LuaEvents.Haikesi_ClearPendingDiscard()
    LuaEvents.Haikesi_ClearPendingSelection()
    LuaEvents.Haikesi_DiscardConfirmed(discardedRelicTypes)

    UI.PlaySound("Confirm_Dedication")
    ClosePopup()

    if shouldOpenMimic then
        LuaEvents.Haikesi_OpenAbilityPanel()
    end
    if shouldOpenTribute then
        LuaEvents.Haikesi_OpenTributePanel()
    end
end

local function OnBackToSelection()
    m_PendingPayload = nil
    m_SelectedKeys = {}
    m_SelectedCount = 0
    m_IsSubmitting = false
    LuaEvents.Haikesi_ClearPendingDiscard()
    ClosePopup()
    LuaEvents.Haikesi_ResumeFromDiscard()
end

local function CloseToPending()
    ClosePopup()
    if m_PendingPayload ~= nil then
        LuaEvents.Haikesi_PendingDiscard()
    end
end

local function OnOpenDiscardPanel(payload)
    if payload ~= nil then
        m_PendingPayload = payload
    end
    if m_PendingPayload == nil then return end

    LuaEvents.Haikesi_ClearPendingDiscard()
    if not UIManager:IsInPopupQueue(ContextPtr) then
        local kParams = {}
        kParams.RenderAtCurrentParent = true
        kParams.InputAtCurrentParent = true
        kParams.AlwaysVisibleInQueue = true
        UIManager:QueuePopup(ContextPtr, PopupPriority.High, kParams)
        UI.PlaySound("UI_Screen_Open")
    else
        PopulateList()
    end
end

local function OnShow()
    PopulateList()
end

local function OnInputHandler(pInputStruct)
    if ContextPtr:IsHidden() then return false end
    if pInputStruct:GetMessageType() == KeyEvents.KeyUp then
        if pInputStruct:GetKey() == Keys.VK_ESCAPE then
            CloseToPending()
            return true
        end
    end
    return false
end

local function OnHaikesiPanelOpened()
    -- 若主选牌面板被重新打开，立即清理滞留的舍弃弹窗与载荷，彻底杜绝联机切回合双窗重复提交
    if m_PendingPayload ~= nil or not ContextPtr:IsHidden() or UIManager:IsInPopupQueue(ContextPtr) then
        ClosePopup()
        m_PendingPayload = nil
        m_SelectedKeys = {}
        m_SelectedCount = 0
        m_IsSubmitting = false
        LuaEvents.Haikesi_ClearPendingDiscard()
    end
end

local function OnLocalPlayerChanged()
    ClosePopup()
    m_PendingPayload = nil
    m_SelectedKeys = {}
    m_SelectedCount = 0
    m_IsSubmitting = false
    LuaEvents.Haikesi_ClearPendingDiscard()
end

local function OnShutdown()
    ClosePopup()
    LuaEvents.Haikesi_OpenDiscardPanel.Remove(OnOpenDiscardPanel)
    LuaEvents.HaikesiPanel_Opened.Remove(OnHaikesiPanelOpened)
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged)
    m_EntryIM:ResetInstances()
    m_PendingPayload = nil
    m_SelectedKeys = {}
    m_SelectedCount = 0
end

local function Initialize()
    ContextPtr:SetHide(true)
    ContextPtr:SetShowHandler(OnShow)
    ContextPtr:SetInputHandler(OnInputHandler, true)
    ContextPtr:SetShutdown(OnShutdown)

    Controls.ConfirmButton:RegisterCallback(Mouse.eLClick, OnConfirmDiscard)
    Controls.BackButton:RegisterCallback(Mouse.eLClick, OnBackToSelection)
    if Controls.ModalScreenClose ~= nil then
        Controls.ModalScreenClose:RegisterCallback(Mouse.eLClick, CloseToPending)
        Controls.ModalScreenClose:SetHide(false)
    end

    LuaEvents.Haikesi_OpenDiscardPanel.Add(OnOpenDiscardPanel)
    LuaEvents.HaikesiPanel_Opened.Add(OnHaikesiPanelOpened)
    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged)
end

function OnInit(isReload)
    if isReload then
        OnShutdown()
    end
    Initialize()
end

ContextPtr:SetInitHandler(OnInit)
