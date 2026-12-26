-- Haikesi_GamePlay_Script
-- Author: 千川白浪
-- DateCreated: 2025-7-14 16:00:00
--------------------------------------------------------------
-- 海克斯大乱斗 — 服务端 GamePlay 脚本
-- 负责处理海克斯遴选效果：持久化、Modifier 挂载、Lua 效果层
--------------------------------------------------------------

--||======================= Debug ========================||--

-- 内存 Map：RelicType → ModifierId[]（在 Initialize 中构建，支持按需懒构建）
local g_RelicModifierMap = nil

local function EnsureRelicModifierMap()
    if g_RelicModifierMap ~= nil then
        return g_RelicModifierMap
    end
    g_RelicModifierMap = {}
    local rowCount = 0
    for row in GameInfo.Haikesi_Relic_Modifiers() do
        if not g_RelicModifierMap[row.RelicType] then
            g_RelicModifierMap[row.RelicType] = {}
        end
        table.insert(g_RelicModifierMap[row.RelicType], row.ModifierId)
        rowCount = rowCount + 1
    end
    print("[Haikesi GamePlay] RelicModifierMap 构建完成，行数 = " .. rowCount)
    return g_RelicModifierMap
end

--||======================= Key ========================||--
local RelicsPropertyKey = 'PROP_NW_HAIKESI_RELICS'
local RelicsCountPropertyKey = 'PROP_NW_HAIKESI_RELIC_COUNT'
local RelicsSlotPropertyPrefix = 'PROP_NW_HAIKESI_RELIC_'
-- 仿生模仿 (MIMICRUNE) 能力选择相关：仅记录玩家最终选定的 Trait（tooltip 用）
local MimicTraitKey = 'PROP_NW_HAIKESI_MIMIC_TRAIT'
local QUANTUM_PROP_KEY = 'PROP_NW_HAIKESI_QUANTUM' 
local HAIKESI_DEBUG_PREREQS = false
local g_PrereqDebugPrinted = {}

local function DebugPrereqOnce(key, message)
    if not HAIKESI_DEBUG_PREREQS or g_PrereqDebugPrinted[key] then return end
    g_PrereqDebugPrinted[key] = true
    print(message)
end

local function GetPlayerConfigTypes(playerID)
    local pConfig = PlayerConfigurations[playerID]
    if not pConfig then return nil, nil end
    return pConfig:GetCivilizationTypeName(), pConfig:GetLeaderTypeName()
end

-- 将标准速度回合数缩放为当前游戏速度下的等效回合数
-- 基于 GameSpeeds.CostMultiplier（标准=100, 快速≈67, 史诗=150, 马拉松=300）
local function ScaleTurnForGameSpeed(standardTurn)
    if standardTurn == nil then return nil end
    local gameSpeedType = GameConfiguration.GetGameSpeedType()
    local speedInfo = GameInfo.GameSpeeds[gameSpeedType]
    local multiplier = (speedInfo and speedInfo.CostMultiplier or 100)
    return math.floor(standardTurn * multiplier / 100 + 0.5)
end

local function IsRelicSelectionOnly(relicType)
    local relicDef = GameInfo.Haikesi_Relics[relicType]
    return relicDef ~= nil and relicDef.SelectionOnly == 1
end

local function GetRelicTypeFromIndex(index)
    for row in GameInfo.Haikesi_Relics() do
        if row.Index == index then
            return row.RelicType
        end
    end
    return nil
end

local function GetSelectedRelicTypeListForPlayer(pPlayer)
    local relicTypes = {}
    local count = tonumber(pPlayer:GetProperty(RelicsCountPropertyKey) or 0) or 0
    if count > 0 then
        for i = 1, count do
            local relicType = pPlayer:GetProperty(RelicsSlotPropertyPrefix .. i)
            if relicType ~= nil and GameInfo.Haikesi_Relics[relicType] ~= nil then
                table.insert(relicTypes, relicType)
            end
        end
    end
    if #relicTypes > 0 then
        return relicTypes
    end

    local prop = pPlayer:GetProperty(RelicsPropertyKey) or ""
    if prop ~= "" then
        for idxStr in string.gmatch(prop, "[^|]+") do
            local idx = tonumber(idxStr)
            if idx ~= nil then
                local relicType = GetRelicTypeFromIndex(idx)
                if relicType ~= nil then
                    table.insert(relicTypes, relicType)
                end
            end
        end
    end
    return relicTypes
end

local function GetSelectedRelicTypesForPlayer(pPlayer)
    local selected = {}
    for _, relicType in ipairs(GetSelectedRelicTypeListForPlayer(pPlayer)) do
        selected[relicType] = true
    end
    return selected
end

local function IsTechnologyPrerequisiteMet(pPlayer, techType, allowInProgress)
    local tech = GameInfo.Technologies[techType]
    if tech == nil then return false end

    local pTechs = pPlayer:GetTechs()
    if pTechs == nil then return false end
    if pTechs:HasTech(tech.Index) then return true end

    return allowInProgress == 1
        and (pTechs:GetResearchingTech() == tech.Index or pTechs:IsResearchingTech(tech.Index))
end

-- 检查玩家是否拥有指定 Trait：通过 ModCore 绑定的 PROPERTY_<TraitType> 判断（O(1)）
-- ModCore 给每个文明/领袖 Trait set PROPERTY_<TraitType>=1；替代遍历 CivilizationTraits/LeaderTraits 的 O(n) 旧逻辑
local function PlayerHasTrait(playerID, traitType)
    if playerID == nil or playerID == PlayerTypes.NONE then return false end
    if traitType == nil then return false end
    local pPlayer = Players[playerID]
    if pPlayer == nil then return false end
    return (pPlayer:GetProperty('PROPERTY_' .. traitType) or 0) > 0
end

local function AreRelicPrerequisitesMet(pPlayer, relicType, selectedTypes)
    local tableAvailable = GameInfo.Haikesi_Relic_Prerequisites ~= nil
    local matchedRows = 0

    if tableAvailable then
        for req in GameInfo.Haikesi_Relic_Prerequisites() do
            if req.RelicType == relicType then
                matchedRows = matchedRows + 1
                if req.PrerequisiteKind == 'RELIC' then
                    if not selectedTypes[req.PrerequisiteType] then
                        return false
                    end
                elseif req.PrerequisiteKind == 'TECHNOLOGY' then
                    if not IsTechnologyPrerequisiteMet(pPlayer, req.PrerequisiteType, req.AllowInProgress) then
                        return false
                    end
                elseif req.PrerequisiteKind == 'TRAIT' then
                    local playerID = pPlayer:GetID()
                    local hasTrait = PlayerHasTrait(playerID, req.PrerequisiteType)
                    local civType, leaderType = GetPlayerConfigTypes(playerID)
                    DebugPrereqOnce('trait:' .. relicType .. ':' .. req.PrerequisiteType,
                        '[Haikesi GamePlay DEBUG] Trait prereq check relic=' .. tostring(relicType)
                        .. ' required=' .. tostring(req.PrerequisiteType)
                        .. ' player=' .. tostring(playerID)
                        .. ' civ=' .. tostring(civType)
                        .. ' leader=' .. tostring(leaderType)
                        .. ' result=' .. tostring(hasTrait))
                    if not hasTrait then
                        return false
                    end
                elseif req.PrerequisiteKind == 'EXCLUDE_TRAIT' then
                    local playerID = pPlayer:GetID()
                    local hasTrait = PlayerHasTrait(playerID, req.PrerequisiteType)
                    DebugPrereqOnce('exclude_trait:' .. relicType .. ':' .. req.PrerequisiteType,
                        '[Haikesi GamePlay DEBUG] ExcludeTrait check relic=' .. tostring(relicType)
                        .. ' trait=' .. tostring(req.PrerequisiteType)
                        .. ' player=' .. tostring(playerID)
                        .. ' hasTrait=' .. tostring(hasTrait))
                    if hasTrait then
                        return false  -- 拥有该 Trait → 排除出刷新池
                    end
                else
                    return false
                end
            end
        end
    end

    DebugPrereqOnce('rows:' .. relicType,
        '[Haikesi GamePlay DEBUG] Prereq rows for relic=' .. tostring(relicType)
        .. ' tableAvailable=' .. tostring(tableAvailable)
        .. ' matchedRows=' .. tostring(matchedRows))
    return true
end
local function CanGrantRelicFromBonus(pPlayer, relicType, selectedTypes)
    local relicDef = GameInfo.Haikesi_Relics[relicType]
    if relicDef == nil or relicDef.IsActive ~= 1 then return false end
    if relicDef.SelectionOnly == 1 then return false end
    if selectedTypes[relicType] and relicDef.IsRepeatable ~= 1 then return false end
    if pPlayer:GetProperty('PROP_NW_HAIKESI_LOCKED_' .. relicType) == 1 then return false end

    -- 回合限制检查（以标准速度为准）
    if relicDef.MinTurn ~= nil or relicDef.MaxTurn ~= nil then
        local currentTurn = Game.GetCurrentGameTurn()
        local scaledMin = ScaleTurnForGameSpeed(relicDef.MinTurn)
        local scaledMax = ScaleTurnForGameSpeed(relicDef.MaxTurn)
        if scaledMin ~= nil and currentTurn < scaledMin then return false end
        if scaledMax ~= nil and currentTurn > scaledMax then return false end
    end

    return AreRelicPrerequisitesMet(pPlayer, relicType, selectedTypes)
end

--||======================= Core: apply one relic to one player ========================||--
function ApplyRelicToPlayer(iPlayer, relicType, isSelection)
    local pPlayer = Players[iPlayer]
    if pPlayer == nil then
        print("[Haikesi GamePlay] invalid player id: " .. tostring(iPlayer))
        return false
    end

    local relicDef = GameInfo.Haikesi_Relics[relicType]
    if relicDef == nil then
        print("[Haikesi GamePlay] unknown relic type: " .. tostring(relicType))
        return false
    end
    if (not isSelection) and IsRelicSelectionOnly(relicType) then
        print("[Haikesi GamePlay] skipped selection-only bonus relic: " .. tostring(relicType))
        return false
    end

    local relicIndex = relicDef.Index
    local relicTypes = GetSelectedRelicTypeListForPlayer(pPlayer)
    table.insert(relicTypes, relicType)

    local relicIndexes = {}
    for _, selectedRelicType in ipairs(relicTypes) do
        local selectedRelicDef = GameInfo.Haikesi_Relics[selectedRelicType]
        if selectedRelicDef ~= nil then
            table.insert(relicIndexes, tostring(selectedRelicDef.Index))
        end
    end
    pPlayer:SetProperty(RelicsPropertyKey, table.concat(relicIndexes, "|"))
    pPlayer:SetProperty(RelicsCountPropertyKey, #relicTypes)
    pPlayer:SetProperty(RelicsSlotPropertyPrefix .. #relicTypes, relicType)

    local relicModifierMap = EnsureRelicModifierMap()
    local modifierIds = relicModifierMap[relicType]
    if modifierIds then
        for _, modId in ipairs(modifierIds) do
            pPlayer:AttachModifierByID(modId)
            print("[Haikesi GamePlay] attached Modifier: " .. modId .. " -> Player" .. iPlayer)
        end
    end

    Haikesi_ApplyLuaEffect(iPlayer, relicType)

    print("[Haikesi GamePlay] Player" .. iPlayer .. " gained relic " .. relicType .. " (Index=" .. relicIndex .. ")")
    return true
end

--||======================= Main Event Handler ========================||--
-- AI 专属海克斯池（仅 NW_HAIKESI_AI_RELIC 开关开启时，AI 随玩家同步触发选其一）
-- 服务端仅做校验：relicType 必须属于 AI 池且 AI 未选过；随机选择由房主 UI 端决定（经 EXECUTE_SCRIPT 下发）
local AI_RELIC_TYPES = {
    -- 赠建筑（3）
    'NW_AI_ECHO_GRANARY', 'NW_AI_ECHO_MONUMENT', 'NW_AI_ECHO_WATER_MILL',
    -- 深渊之力（3）
    'NW_AI_ABYSS_POWER_1', 'NW_AI_ABYSS_POWER_2', 'NW_AI_ABYSS_POWER_3',
    -- 深渊迅捷（3）
    'NW_AI_ABYSS_SPEED_1', 'NW_AI_ABYSS_SPEED_2', 'NW_AI_ABYSS_SPEED_3',
    -- 深渊系列（5）
    'NW_AI_ABYSS_GOLD', 'NW_AI_ABYSS_FAITH', 'NW_AI_ABYSS_BUILDER', 'NW_AI_ABYSS_TRADE', 'NW_AI_ABYSS_POP',
    -- 轮回（3）
    'NW_AI_ABYSS_REINCARNATION_1', 'NW_AI_ABYSS_REINCARNATION_2', 'NW_AI_ABYSS_REINCARNATION_3',
    -- 属性（6）
    'NW_AI_STATS_1', 'NW_AI_STATS_2', 'NW_AI_STATS_3', 'NW_AI_STATS_4', 'NW_AI_STATS_5', 'NW_AI_STATS_6',
    -- 回响（8）
    'NW_AI_ECHO_SETTLER', 'NW_AI_ECHO_BUILDER', 'NW_AI_ECHO_MELEE', 'NW_AI_ECHO_RANGED',
    'NW_AI_ECHO_LIGHT_CAVALRY', 'NW_AI_ECHO_HEAVY_CAVALRY', 'NW_AI_ECHO_ANTI_CAVALRY', 'NW_AI_ECHO_SIEGE',
}
local AI_RELIC_TYPE_SET = {}
for _, t in ipairs(AI_RELIC_TYPES) do AI_RELIC_TYPE_SET[t] = true end

-- 确定性选取负责下发 AI 海克斯的人类玩家 ID（0..63 中首位存活人类，与 UI 端算法 100% 一致）
-- 避免硬编码 iPlayer == 0（房主不在 0 号位或 0 号玩家阵亡/断线时 AI 停止获益）
local function GetAIRelicDispatcherPlayerID()
    for id = 0, 63 do
        local p = Players[id]
        if p ~= nil and p:IsHuman() and p:IsAlive() then
            return id
        end
    end
    return -1
end

function HaikesiSelectRelic(iPlayer, param)
    if param == nil or param.RelicType == nil then
        print("[Haikesi GamePlay] invalid HaikesiSelectRelic param")
        return
    end
    local pPlayer = Players[iPlayer]
    if pPlayer == nil then
        print("[Haikesi GamePlay] invalid player id: " .. tostring(iPlayer))
        return
    end
    local relicType = param.RelicType

    -- 量子计算额外选择：确认选牌时才原子扣减 PROP_NW_HAIKESI_QUANTUM（防止未确认前重载丢失机会）
    if param.IsQuantumPick == true then
        local qCount = tonumber(pPlayer:GetProperty(QUANTUM_PROP_KEY) or 0) or 0
        if qCount > 0 then
            pPlayer:SetProperty(QUANTUM_PROP_KEY, qCount - 1)
            print("[Haikesi GamePlay] 量子计算 玩家" .. iPlayer .. " 确认消费一次机会（剩余 " .. (qCount - 1) .. "）")
        end
    end

    if not ApplyRelicToPlayer(iPlayer, relicType, true) then
        return
    end

    -- 手快全拿(DOUBLEEXISTENCERUNE)：另外两张海克斯视为玩家选中(isSelection=true)，
    -- 与主选中一致信任 UI 下发；SelectionOnly 海克斯(如 MIMICRUNE)也能正确应用。
    -- 不能走 CanGrantRelicFromBonus —— 后者会因 SelectionOnly==1 拒绝 MIMICRUNE，
    -- 导致手快全拿附带获得的 cosplay 不挂 marker、能力窗无从触发。
    if param.ExtraSelectedRelicTypes ~= nil then
        for _, extraType in ipairs(param.ExtraSelectedRelicTypes) do
            if ApplyRelicToPlayer(iPlayer, extraType, true) then
                print("[Haikesi GamePlay] Player" .. iPlayer .. " 手快全拿附加选中 " .. extraType)
            else
                print("[Haikesi GamePlay] rejected 手快全拿附加 " .. tostring(extraType) .. " for Player" .. iPlayer)
            end
        end
    end

    -- 掷骰狂人(DICEMANIACRUNE)等：赠送海克斯走 bonus 校验(SelectionOnly 不可赠送)
    if param.ExtraRelicTypes ~= nil then
        for _, extraType in ipairs(param.ExtraRelicTypes) do
            local selectedTypes = GetSelectedRelicTypesForPlayer(pPlayer)
            if CanGrantRelicFromBonus(pPlayer, extraType, selectedTypes)
                and ApplyRelicToPlayer(iPlayer, extraType, false) then
                print("[Haikesi GamePlay] Player" .. iPlayer .. " bonus relic " .. extraType)
            else
                print("[Haikesi GamePlay] rejected invalid bonus relic " .. tostring(extraType) .. " for Player" .. iPlayer)
            end
        end
    end

    -- PVE + AI 海克斯开关开：仅由确定性首位存活人类玩家（通常为房主 Player0）在常规回合选牌时下发 AI 海克斯
    -- 量子计算触发的个人额外选择不向 AI 重复发卡；严格按 aiID = 0..63 升序遍历确保 DynamicModifier ID 跨端一致
    local aiDispatcherID = GetAIRelicDispatcherPlayerID()
    if iPlayer == aiDispatcherID and pPlayer:IsHuman()
        and param.IsQuantumPick ~= true
        and (GameConfiguration.GetValue('NW_HAIKESI_AI_RELIC') or false)
        and param.AIChoices ~= nil then
        for aiID = 0, 63 do
            local aiRelic = param.AIChoices[tostring(aiID)] or param.AIChoices[aiID]
            if aiRelic ~= nil then
                if not AI_RELIC_TYPE_SET[aiRelic] then
                    print("[Haikesi GamePlay] AIChoices 非法 relicType: " .. tostring(aiRelic))
                else
                    local pAI = Players[aiID]
                    if pAI ~= nil and not pAI:IsHuman() and not pAI:IsBarbarian() then
                        local selectedTypes = GetSelectedRelicTypesForPlayer(pAI)
                        if not selectedTypes[aiRelic] then
                            if ApplyRelicToPlayer(aiID, aiRelic, true) then
                                print("[Haikesi GamePlay] AI Player" .. aiID .. " gained AI relic " .. aiRelic)
                            end
                        else
                            print("[Haikesi GamePlay] AI Player" .. aiID .. " 已选过 " .. aiRelic .. "，跳过")
                        end
                    end
                end
            end
        end
    end
end

--||======================= MIMIC 能力选择确认 ========================||--
-- 玩家在能力选择 UI 点选某 Trait 后，UI 经 EXECUTE_SCRIPT(OnStart='HaikesiSelectAbility') 下发
-- 遍历该 Trait 的 TraitModifiers，逐个 AttachModifierByID 永久挂到玩家（含 ModCore 派生的
-- PROPERTY_<Trait> 标记 Modifier，使 PlayerHasTrait 对该 Trait 返回 true）
function HaikesiSelectAbility(iPlayer, param)
    if param == nil or param.TraitType == nil then
        print("[Haikesi GamePlay] invalid HaikesiSelectAbility param")
        return
    end
    local pPlayer = Players[iPlayer]
    if pPlayer == nil then return end
    local traitType = param.TraitType

    -- 遍历 TraitModifiers，Attach 该 Trait 的所有 Modifier
    local attached = 0
    for row in GameInfo.TraitModifiers() do
        if row.TraitType == traitType then
            pPlayer:AttachModifierByID(row.ModifierId)
            attached = attached + 1
        end
    end
    print("[Haikesi GamePlay] MIMIC 玩家" .. iPlayer .. " 获得能力 " .. traitType .. " (attached " .. attached .. " modifiers)")

    -- 记录选中的 Trait（已选海克斯 tooltip 追加用）
    -- Cosplay 模式允许重复选择评荐，故追加而非覆盖：多能力以 "|" 拼接
    local existing = pPlayer:GetProperty(MimicTraitKey)
    if existing == nil or existing == "" then
        pPlayer:SetProperty(MimicTraitKey, traitType)
    else
        pPlayer:SetProperty(MimicTraitKey, existing .. "|" .. traitType)
    end

    -- UI 关闭由本地能力窗自行处理（Gameplay 不通知 UI）
end
--||======================= Lua Effect ========================||--
-- 混合层：部分海克斯效果必须 Lua 实现（无原生 Modifier 对应）
-- 占位检测仅对残存占位项生效（目前已无残留）
local PLACEHOLDER_MODIFIER_ID = 'MODIFIER_NW_HAIKESI_PLACEHOLDER_UNIT'

-- 判断某海克斯是否仍为占位（即其 Modifier 列表里只有占位 Modifier）
local function IsRelicPlaceholder(relicType)
    local relicModifierMap = EnsureRelicModifierMap()
    local modifierIds = relicModifierMap[relicType]
    if not modifierIds or #modifierIds == 0 then
        return true  -- 无任何 Modifier 映射，按占位处理
    end
    for _, modId in ipairs(modifierIds) do
        if modId ~= PLACEHOLDER_MODIFIER_ID then
            return false  -- 存在非占位 Modifier，视为已迁移
        end
    end
    return true
end

-- DICEMANIAC 持久化 Key：记录该玩家是否拥有额外刷新
local DICEMANIAC_PROP_KEY = 'PROP_NW_HAIKESI_DICEMANIAC'

-- DOUBLEEXISTENCERUNE 持久化 Key：记录该玩家是否被禁止刷新海克斯
local NO_REROLL_PROP_KEY = 'PROP_NW_HAIKESI_NO_REROLL'

function Haikesi_ApplyLuaEffect(iPlayer, relicType)
    local pPlayer = Players[iPlayer]
    if pPlayer == nil then
        print("[Haikesi GamePlay] 错误: Haikesi_ApplyLuaEffect — 无效玩家ID: " .. tostring(iPlayer))
        return
    end

    -- ==============================
    -- CIRCLEOFDEATH 死亡之环
    -- 删除首都10环及以内全部非己方单位；删除首都15环以外全部己方单位（与中英文文案一致）
    -- ==============================
    if relicType == 'CIRCLEOFDEATHRUNE' then
        local pCapital = pPlayer:GetCities():GetCapitalCity()
        if pCapital == nil then
            print("[Haikesi GamePlay] CIRCLEOFDEATH 跳过 — 无首都")
            return
        end
        local capX, capY = pCapital:GetX(), pCapital:GetY()
        local unitsToKill = {}

        -- 非己方单位（含蛮族、城邦、其他文明）：首都 10 环以内
        for iOtherID = 0, 63 do
            if iOtherID ~= iPlayer then
                local pOther = Players[iOtherID]
                if pOther ~= nil then
                    local units = pOther:GetUnits()
                    if units ~= nil then
                        for _, unit in units:Members() do
                            if unit and Map.GetPlotDistance(capX, capY, unit:GetX(), unit:GetY()) <= 10 then
                                table.insert(unitsToKill, unit)
                            end
                        end
                    end
                end
            end
        end

        -- 己方单位：首都 15 环以外
        local myUnits = pPlayer:GetUnits()
        if myUnits ~= nil then
            for _, unit in myUnits:Members() do
                if unit and Map.GetPlotDistance(capX, capY, unit:GetX(), unit:GetY()) > 15 then
                    table.insert(unitsToKill, unit)
                end
            end
        end

        local killCount = 0
        for _, unit in ipairs(unitsToKill) do
            UnitManager.Kill(unit, true)
            killCount = killCount + 1
        end
        print("[Haikesi GamePlay] CIRCLEOFDEATH 删除 " .. killCount .. " 个单位")
        return
    end

    -- ==============================
    -- DICEMANIAC 掷骰狂人
    -- 后续选择海克斯时，所有海克斯可额外刷新一次（UI 读取 PROP 实现）
    -- ==============================
    if relicType == 'DICEMANIACRUNE' then
        pPlayer:SetProperty(DICEMANIAC_PROP_KEY, 1)
        -- The same-turn bonus relic is selected once in UI and passed through
        -- ExtraRelicTypes. Do not roll again here, or MP peers can persist a
        -- different relic list than the player confirmed.
        print("[Haikesi GamePlay] DICEMANIAC bonus reroll enabled (Player" .. iPlayer .. ")")
        return
    end

    -- ==============================
    -- DOUBLEEXISTENCERUNE 手快全拿
    -- "另外两个海克斯"由 UI 侧通过 ExtraRelicTypes 一并下发，服务端循环 ApplyRelicToPlayer 处理。
    -- 本分支只负责副作用：之后无法再刷新海克斯（UI 读取 NO_REROLL_PROP_KEY 锁定 RerollCard）。
    -- ==============================
    if relicType == 'DOUBLEEXISTENCERUNE' then
        pPlayer:SetProperty(NO_REROLL_PROP_KEY, 1)
        -- 全队锁定：同队所有人类玩家不再能刷出手快全选
        local myTeam = pPlayer:GetTeam()
        for i = 0, 63 do
            local pOther = Players[i]
            if pOther and pOther:IsHuman() and pOther:GetTeam() == myTeam then
                pOther:SetProperty('PROP_NW_HAIKESI_LOCKED_DOUBLEEXISTENCERUNE', 1)
            end
        end
        print("[Haikesi GamePlay] DOUBLEEXISTENCE — 刷新已锁定 (Player" .. iPlayer .. ")")
        return
    end

    -- ==============================
    -- HASTYSCRIBBLERUNE 潦草急就：清空当前所有金币（送大将军由 SQL GRANT 实现）
    -- 无原生"清零金币"Modifier，必须 Lua。GetTreasury():SetGoldBalance(0) 置零。
    -- ==============================
    if relicType == 'HASTYSCRIBBLERUNE' then
        local pTreasury = pPlayer:GetTreasury()
        if pTreasury and pTreasury.SetGoldBalance then
            pTreasury:SetGoldBalance(0)
            print("[Haikesi GamePlay] HASTYSCRIBBLE — 清空玩家" .. iPlayer .. " 金币")
        else
            print("[Haikesi GamePlay] 警告: GetTreasury().SetGoldBalance 不可用（HASTYSCRIBBLE）")
        end
        return
    end

    -- ==============================
    -- MIMICRUNE 仿生模仿：空 Marker 已在 ApplyRelicToPlayer 标记非占位
    -- 抽 8 项 + 弹能力窗 全在 UI 端（math.random），Gameplay 不参与
    -- 玩家在能力窗选定的 Trait 由 HaikesiSelectAbility 挂 Modifier
    -- ==============================
    if relicType == 'MIMICRUNE' then
        print("[Haikesi GamePlay] MIMIC 玩家" .. iPlayer .. " 触发能力选择（UI 端处理）")
        return
    end

    -- ==============================
    -- TRIBUTERUNE 进贡：城邦宗主国效果由 UI 面板选定后经 Haikesi_SelectTribute 下发
    -- ==============================
    if relicType == 'TRIBUTERUNE' then
        print("[Haikesi GamePlay] TRIBUTE 玩家" .. iPlayer .. " 触发城邦选择（UI 端处理）")
        return
    end

    -- ==============================
    -- QUANTUMCOMPUTINGRUNE 量子计算：每回合 10% 选择机会由 Haikesi_OnPlayerTurnStarted 处理
    -- ==============================
    if relicType == 'QUANTUMCOMPUTINGRUNE' then
        print("[Haikesi GamePlay] QUANTUM 玩家" .. iPlayer .. " 量子计算已启用（每回合 10% 选择机会）")
        return
    end

    -- ==============================
    -- TELEPORTATIONRUNE 海克斯传送阵：市中心传送由 Haikesi_Teleport UI + NW_Haikesi_Teleport 处理
    -- 显式 return 避免落入下方占位补偿分支误发 100 金币
    -- ==============================
    if relicType == 'TELEPORTATIONRUNE' then
        print("[Haikesi GamePlay] TELEPORTATION 玩家" .. iPlayer .. " 海克斯传送阵已启用")
        return
    end

    -- ==============================
    -- 占位补偿：无真实效果的海克斯补 100 金币过渡（目前已无残留占位）
    -- ==============================
    if not IsRelicPlaceholder(relicType) then
        return
    end
    pPlayer:GetTreasury():ChangeGoldBalance(100)
    print("[Haikesi GamePlay] Lua 占位补偿：玩家" .. iPlayer .. " 获得 100 金币 → " .. relicType)
end
--||======================= 量子计算：消费选择机会 ========================||--
-- UI 端不可直接 SetProperty（代理对象无写方法），由 Panel 经 EXECUTE_SCRIPT 下发请求，
-- 服务端在此扣减 PROP_NW_HAIKESI_QUANTUM。
function HaikesiConsumeQuantum(iPlayer, param)
    local pPlayer = Players[iPlayer]
    if pPlayer == nil then return end
    local n = tonumber(pPlayer:GetProperty(QUANTUM_PROP_KEY) or 0) or 0
    if n > 0 then
        pPlayer:SetProperty(QUANTUM_PROP_KEY, n - 1)
        print("[Haikesi GamePlay] 量子计算 玩家" .. iPlayer .. " 消费一次机会（剩余 " .. (n - 1) .. "）")
    end
end
--||======================= 进贡：城邦宗主国效果 ========================||--
-- 城邦效果结构 = 顶层 MODIFIER_ALL_PLAYERS_ATTACH_MODIFIER（条件 PLAYER_IS_SUZERAIN）+ 内层"真正效果"。
-- 直接挂顶层会把内层效果分发给全场玩家（全场生效）；SQL 只复制内层"真正效果"并写入映射表
-- NW_HAIKESI_TRIBUTE_EFFECTS（trait → 副本，参照 Team PVP 亚历山大 NW_TMPG_SUZERAIN 做法），
-- UI 面板选定城邦后经 EXECUTE_SCRIPT 下发，这里按 trait 取映射副本 Attach，只作用于选择玩家本人。
local TRIBUTE_PROP_PREFIX = 'PROP_NW_HAIKESI_TRIBUTE_'

-- 本局游戏是否已有该城邦
-- 【口径】不能用 PlayerConfigurations 0..63 全量扫：规则集里每个城邦都占一个槽位
-- （实测 48 个城邦 48 个槽位全带 CivilizationType），扫出来会"每个城邦都在本局"。
-- 原版 CityStates.lua / AssignStartingPlots.lua 同款口径是 PlayerManager.GetAliveMinors()（两环境可用）。
local function IsCityStateInGame(civType)
    if civType == nil or civType == '' then return false end
    if PlayerManager == nil or PlayerManager.GetAliveMinors == nil then
        print("[Haikesi GamePlay] 警告: PlayerManager.GetAliveMinors 不可用，跳过在场校验")
        return false
    end
    for _, pCityState in ipairs(PlayerManager.GetAliveMinors()) do
        local pc = PlayerConfigurations[pCityState:GetID()]
        local pcCivType = pc ~= nil and pc:GetCivilizationTypeName() or nil
        if pcCivType ~= nil and pcCivType == civType then
            return true
        end
    end
    return false
end

function Haikesi_SelectTribute(iPlayer, param)
    if param == nil or param.CivilizationType == nil then
        print("[Haikesi GamePlay] invalid HaikesiSelectTribute param")
        return
    end
    local pPlayer = Players[iPlayer]
    if pPlayer == nil then return end

    local civType = param.CivilizationType
    local civ = GameInfo.Civilizations[civType]
    -- 校验：必须是城邦 且 不在本局游戏内
    if civ == nil or civ.StartingCivilizationLevelType ~= 'CIVILIZATION_LEVEL_CITY_STATE' then
        print("[Haikesi GamePlay] TRIBUTE 非法城邦: " .. tostring(civType))
        return
    end
    if IsCityStateInGame(civType) then
        print("[Haikesi GamePlay] TRIBUTE 拒绝：城邦在本局游戏中: " .. tostring(civType))
        return
    end

    -- 泛型取该城邦的专属 trait（跳过 6 个城邦类型通用 trait，缺失时按命名约定兜底）
    local GENERIC_MINOR_TRAITS = {
        MINOR_CIV_SCIENTIFIC_TRAIT = true,
        MINOR_CIV_RELIGIOUS_TRAIT = true,
        MINOR_CIV_TRADE_TRAIT = true,
        MINOR_CIV_CULTURAL_TRAIT = true,
        MINOR_CIV_MILITARISTIC_TRAIT = true,
        MINOR_CIV_INDUSTRIAL_TRAIT = true,
    }
    local leaderType = nil
    for row in GameInfo.CivilizationLeaders() do
        local rowLeaderType, rowCivType = row.LeaderType, row.CivilizationType
        if rowCivType == civType then
            leaderType = rowLeaderType
            break
        end
    end
    local traitType = nil
    if leaderType ~= nil then
        for row in GameInfo.LeaderTraits() do
            local lt, tt = row.LeaderType, row.TraitType
            if lt == leaderType and tt ~= nil and not GENERIC_MINOR_TRAITS[tt] then
                traitType = tt
                break
            end
        end
    end
    if traitType == nil then
        local suffix = string.match(civType, '^CIVILIZATION_(.+)$')
        if suffix ~= nil then
            local candidate = 'MINOR_CIV_' .. suffix .. '_TRAIT'
            if GameInfo.Traits[candidate] ~= nil then
                traitType = candidate
            end
        end
    end
    if traitType == nil then
        print("[Haikesi GamePlay] TRIBUTE 城邦无专属 trait: " .. tostring(civType))
        return
    end

    -- Attach 该 trait 的内层"真正效果"副本（SQL 预生成映射 NW_HAIKESI_TRIBUTE_EFFECTS，
    -- 参照 Team PVP 亚历山大：只挂真正效果、不挂 ALL_PLAYERS_ATTACH 顶层包装）
    local attached = 0
    if GameInfo.NW_HAIKESI_TRIBUTE_EFFECTS ~= nil then
        for row in GameInfo.NW_HAIKESI_TRIBUTE_EFFECTS() do
            if row.TraitType == traitType then
                if GameInfo.Modifiers[row.ModifierId] ~= nil then
                    pPlayer:AttachModifierByID(row.ModifierId)
                    attached = attached + 1
                end
            end
        end
    else
        print("[Haikesi GamePlay] 警告: NW_HAIKESI_TRIBUTE_EFFECTS 表未定义")
    end
    print("[Haikesi GamePlay] TRIBUTE 玩家" .. iPlayer .. " 进贡城邦 " .. civType .. "（attached " .. attached .. " modifiers）")

    -- 记录已选城邦（tooltip 展示用）
    if pPlayer:GetProperty(TRIBUTE_PROP_PREFIX .. civType) == nil then
        pPlayer:SetProperty(TRIBUTE_PROP_PREFIX .. civType, 1)
    end
end

--||======================= 每回合：量子计算 ========================||--
-- 利滚利由 SQL modifier（MODIFIER_PLAYER_ADJUST_GOLD_INTEREST_PERCENT）原生处理，不走 Lua
function Haikesi_OnPlayerTurnStarted(playerID)          -- ← 补回这行
    local pPlayer = Players[playerID]
    if pPlayer == nil then return end
    local selected = GetSelectedRelicTypesForPlayer(pPlayer)
    if selected == nil or not selected['QUANTUMCOMPUTINGRUNE'] then return end

    -- 每回合 3% 概率获得一次海克斯选择机会（服务端 roll 保证各客户端一致，UI 端消费 PROP）
    if Game.GetRandNum(100, 'HaikesiQuantum') < 10 then
        local n = tonumber(pPlayer:GetProperty(QUANTUM_PROP_KEY) or 0) or 0
        pPlayer:SetProperty(QUANTUM_PROP_KEY, n + 1)
        print("[Haikesi GamePlay] 量子计算 玩家" .. playerID .. " 获得一次海克斯选择机会（累计 " .. (n + 1) .. "）")
    end
end

--||======================= 海克斯传送阵：单位传送 ========================||--
-- UI 端选定合法目标地块后经 EXECUTE_SCRIPT 下发；服务端 PlaceUnit 后清空移动力（传送全消耗）
-- （参考 Amphoreus 缇宝 NW_Teleport 写法）
function NW_Haikesi_Teleport(iPlayerID, params)
    if params == nil or Players[iPlayerID] == nil then
        print("[Haikesi GamePlay] NW_Haikesi_Teleport 非法参数")
        return
    end
    local pUnits = Players[iPlayerID]:GetUnits()
    local pUnit = pUnits ~= nil and pUnits:FindID(params.iUnit) or nil
    local pPlot = params.iPlot ~= nil and Map.GetPlotByIndex(params.iPlot) or nil
    if pUnit == nil or pPlot == nil then
        print("[Haikesi GamePlay] NW_Haikesi_Teleport 非法参数")
        return
    end
    UnitManager.PlaceUnit(pUnit, pPlot:GetX(), pPlot:GetY())
    UnitManager.ChangeMovesRemaining(pUnit, -pUnit:GetMovesRemaining())
end

--||======================= INIT ========================||--
local g_Initialized = false
function Initialize()
    if g_Initialized then return end
    g_Initialized = true

    -- 构建 RelicType → ModifierId[] 内存 Map（一次性，替代运行时全表遍历）
    EnsureRelicModifierMap()

    GameEvents.HaikesiSelectRelic.Add(HaikesiSelectRelic)
    GameEvents.HaikesiSelectAbility.Add(HaikesiSelectAbility)
    GameEvents.NW_Haikesi_Teleport.Add(NW_Haikesi_Teleport)
    GameEvents.HaikesiSelectTribute.Add(Haikesi_SelectTribute)
    GameEvents.PlayerTurnStarted.Add(Haikesi_OnPlayerTurnStarted)
    GameEvents.HaikesiConsumeQuantum.Add(HaikesiConsumeQuantum)

    print("[Haikesi GamePlay] Script 初始化完成")
end

-- 【联机防重载】GameplayScript 必须在脚本加载时立即注册 GameEvents，
-- 严禁延迟到客户端本地 UI 事件 Events.LoadScreenClose，否则先进入游戏的玩家发出
-- EXECUTE_SCRIPT 或首回合 PlayerTurnStarted 触发时，尚在加载页的客机会漏接事件导致 Desync。
Initialize()
