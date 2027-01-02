-- Haikesi_GamePlay_Script
-- Author: 千川白浪 (MP_QoL_Pack Cap & Discard Architecture Upgrade)
-- DateCreated: 2025-7-14 16:00:00
--------------------------------------------------------------
-- 海克斯大乱斗 — 服务端 GamePlay 脚本
-- 负责处理海克斯遴选、数量上限、超限舍弃与效果消除、首都门控同步、
-- 仿生模仿/进贡消除、Lua 确定性效果层及 AI 同步舍弃
--------------------------------------------------------------

--||======================= Property Keys ========================||--
local RelicsPropertyKey       = 'PROP_NW_HAIKESI_RELICS'
local RelicsCountPropertyKey  = 'PROP_NW_HAIKESI_RELIC_COUNT'
local RelicsSlotPropertyPrefix = 'PROP_NW_HAIKESI_RELIC_'
local RelicsMetaPropertyPrefix = 'PROP_NW_HAIKESI_RELIC_META_'
local MimicTraitKey           = 'PROP_NW_HAIKESI_MIMIC_TRAIT'
local PendingMimicKey         = 'PROP_NW_HAIKESI_PENDING_MIMIC'
local PendingTributeKey       = 'PROP_NW_HAIKESI_PENDING_TRIBUTE'
local TRIBUTE_PROP_PREFIX     = 'PROP_NW_HAIKESI_TRIBUTE_'
local QUANTUM_PROP_KEY        = 'PROP_NW_HAIKESI_QUANTUM'
local DICEMANIAC_PROP_KEY     = 'PROP_NW_HAIKESI_DICEMANIAC'
local NO_REROLL_PROP_KEY      = 'PROP_NW_HAIKESI_NO_REROLL'
local CAP_PLOT_PROP_KEY       = 'PROP_NW_HAIKESI_CAP_PLOT'
local CAP_KEYS_PROP_KEY       = 'PROP_NW_HAIKESI_CAP_KEYS'
local LOCKED_PROP_PREFIX      = 'PROP_NW_HAIKESI_LOCKED_'
local ATTACHED_PROP_PREFIX    = 'PROP_NW_HK_ATT_'
local CNTR_USED_PROP_PREFIX   = 'PROP_NW_HK_CNTR_USED_'

local PLACEHOLDER_MODIFIER_ID = 'MODIFIER_NW_HAIKESI_PLACEHOLDER_UNIT'
local HAIKESI_DEBUG_PREREQS   = false
local g_PrereqDebugPrinted    = {}

--||======================= Static Registry Caches ========================||--
local g_RelicModifierMap   = nil  -- [RelicType] = { ModifierId, ... }
local g_RelicRegMap        = nil  -- [RelicType] = { { ModifierId, Mode, GatePrefix, PropName, MaxLayers }, ... }
local g_TributeRegMap      = nil  -- [TraitType] = { { ModifierId, Mode, GateModifier, PropName }, ... }
local g_MimicRegMap        = nil  -- [TraitType] = { { ModifierId, Mode, GateModifier, PropName }, ... }
local g_CivToCityStateTrait = nil -- [CivType] = TraitType

-- AI 专属海克斯池（与 Haikesi_Panel.lua 及 Haikesi_AI_Relics.sql 严格一致）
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

-- AI 舍弃优先级（数值越小越优先被舍弃；同优先级按槽位先后 FIFO，100% 确定性）
local AI_DISCARD_PRIORITY = {
    -- 第 1 优先：纯一次性已兑现卡（丢弃零持续损失）
    NW_AI_ABYSS_GOLD            = 1,
    NW_AI_ABYSS_FAITH           = 1,
    NW_AI_ABYSS_BUILDER         = 1,
    NW_AI_ABYSS_POP             = 1,
    NW_AI_ABYSS_REINCARNATION_1 = 1,
    -- 第 2 优先：早期赠建筑卡（已有城市建筑保留）
    NW_AI_ECHO_GRANARY          = 2,
    NW_AI_ECHO_MONUMENT         = 2,
    NW_AI_ECHO_WATER_MILL       = 2,
    NW_AI_ABYSS_REINCARNATION_3 = 2,
    -- 第 3 优先：混合辅助卡
    NW_AI_ABYSS_TRADE           = 3,
    NW_AI_ABYSS_REINCARNATION_2 = 3,
    -- 第 4 优先：核心持续战力/速度/属性/产兵回响（默认 4）
}

local function IsLegacyCaplessSave()
    -- 仅升级前旧存档缺少 NW_HAIKESI_MAX_RELICS 配置（nil）；新局必有默认值 10 或显式值（含 0）
    return GameConfiguration.GetValue('NW_HAIKESI_MAX_RELICS') == nil
end

local function GetMaxRelicsCap()
    local raw = GameConfiguration.GetValue('NW_HAIKESI_MAX_RELICS')
    if raw == nil then return 0 end -- 旧存档默认兼容无上限
    local n = tonumber(raw)
    if n == nil or n <= 0 then return 0 end
    return math.floor(n)
end

local function DebugPrereqOnce(key, message)
    if not HAIKESI_DEBUG_PREREQS or g_PrereqDebugPrinted[key] then return end
    g_PrereqDebugPrinted[key] = true
    print(message)
end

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

local function EnsureCapRegistries()
    if g_RelicRegMap ~= nil then return end
    g_RelicRegMap = {}
    g_TributeRegMap = {}
    g_MimicRegMap = {}

    if GameInfo.Haikesi_Cap_Modifier_Registry ~= nil then
        for row in GameInfo.Haikesi_Cap_Modifier_Registry() do
            local rt = row.RelicType
            if rt ~= nil then
                if g_RelicRegMap[rt] == nil then g_RelicRegMap[rt] = {} end
                table.insert(g_RelicRegMap[rt], {
                    ModifierId = row.ModifierId,
                    Mode       = row.Mode,
                    GatePrefix = row.GatePrefix,
                    PropName   = row.PropName,
                    MaxLayers  = tonumber(row.MaxLayers) or 1,
                })
            end
        end
    end

    if GameInfo.Haikesi_Cap_Tribute_Registry ~= nil then
        for row in GameInfo.Haikesi_Cap_Tribute_Registry() do
            local tt = row.TraitType
            if tt ~= nil then
                if g_TributeRegMap[tt] == nil then g_TributeRegMap[tt] = {} end
                table.insert(g_TributeRegMap[tt], {
                    ModifierId   = row.ModifierId,
                    Mode         = row.Mode,
                    GateModifier = row.GateModifier,
                    PropName     = row.PropName,
                })
            end
        end
    end

    if GameInfo.Haikesi_Cap_Mimic_Registry ~= nil then
        for row in GameInfo.Haikesi_Cap_Mimic_Registry() do
            local tt = row.TraitType
            if tt ~= nil then
                if g_MimicRegMap[tt] == nil then g_MimicRegMap[tt] = {} end
                table.insert(g_MimicRegMap[tt], {
                    ModifierId   = row.ModifierId,
                    Mode         = row.Mode,
                    GateModifier = row.GateModifier,
                    PropName     = row.PropName,
                })
            end
        end
    end
end

local GENERIC_MINOR_TRAITS = {
    MINOR_CIV_SCIENTIFIC_TRAIT   = true,
    MINOR_CIV_RELIGIOUS_TRAIT    = true,
    MINOR_CIV_TRADE_TRAIT        = true,
    MINOR_CIV_CULTURAL_TRAIT     = true,
    MINOR_CIV_MILITARISTIC_TRAIT = true,
    MINOR_CIV_INDUSTRIAL_TRAIT   = true,
}

local function ResolveCityStateTrait(civType)
    if civType == nil or civType == '' then return nil end
    if g_CivToCityStateTrait == nil then
        g_CivToCityStateTrait = {}
        local civToLeader = {}
        for row in GameInfo.CivilizationLeaders() do
            if row.CivilizationType ~= nil and row.LeaderType ~= nil and civToLeader[row.CivilizationType] == nil then
                civToLeader[row.CivilizationType] = row.LeaderType
            end
        end
        local leaderToTrait = {}
        for row in GameInfo.LeaderTraits() do
            if row.LeaderType ~= nil and row.TraitType ~= nil and not GENERIC_MINOR_TRAITS[row.TraitType] then
                if leaderToTrait[row.LeaderType] == nil then
                    leaderToTrait[row.LeaderType] = row.TraitType
                end
            end
        end
        for row in GameInfo.Civilizations() do
            local ct = row.CivilizationType
            if ct ~= nil and row.StartingCivilizationLevelType == 'CIVILIZATION_LEVEL_CITY_STATE' then
                local lt = civToLeader[ct]
                local tt = lt ~= nil and leaderToTrait[lt] or nil
                if tt == nil then
                    local suffix = string.match(ct, '^CIVILIZATION_(.+)$')
                    if suffix ~= nil then
                        local candidate = 'MINOR_CIV_' .. suffix .. '_TRAIT'
                        if GameInfo.Traits[candidate] ~= nil then
                            tt = candidate
                        end
                    end
                end
                if tt ~= nil then
                    g_CivToCityStateTrait[ct] = tt
                end
            end
        end
    end
    return g_CivToCityStateTrait[civType]
end

local function GetPlayerConfigTypes(playerID)
    local pConfig = PlayerConfigurations[playerID]
    if not pConfig then return nil, nil end
    return pConfig:GetCivilizationTypeName(), pConfig:GetLeaderTypeName()
end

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

--||======================= Active Slot Persistence ========================||--
local function GetActiveSlotEntries(pPlayer)
    local entries = {}
    local count = tonumber(pPlayer:GetProperty(RelicsCountPropertyKey) or 0) or 0
    if count > 0 then
        for i = 1, count do
            local relicType = pPlayer:GetProperty(RelicsSlotPropertyPrefix .. i)
            if relicType ~= nil and GameInfo.Haikesi_Relics[relicType] ~= nil then
                local meta = pPlayer:GetProperty(RelicsMetaPropertyPrefix .. i)
                table.insert(entries, {
                    relicType = relicType,
                    meta = (meta ~= nil and tostring(meta)) or '',
                })
            end
        end
    end
    if #entries > 0 then
        return entries
    end

    -- Legacy fallback: old index string
    local prop = pPlayer:GetProperty(RelicsPropertyKey) or ""
    if prop ~= "" then
        for idxStr in string.gmatch(prop, "[^|]+") do
            local idx = tonumber(idxStr)
            if idx ~= nil then
                local relicType = GetRelicTypeFromIndex(idx)
                if relicType ~= nil then
                    table.insert(entries, { relicType = relicType, meta = '' })
                end
            end
        end
    end
    return entries
end

local function SaveActiveSlotEntries(pPlayer, entries, prevCount)
    local oldCount = math.max(tonumber(prevCount) or 0, tonumber(pPlayer:GetProperty(RelicsCountPropertyKey) or 0) or 0)
    local newCount = #entries
    local relicIndexes = {}

    for i = 1, newCount do
        local e = entries[i]
        pPlayer:SetProperty(RelicsSlotPropertyPrefix .. i, e.relicType)
        pPlayer:SetProperty(RelicsMetaPropertyPrefix .. i, e.meta or '')
        local relicDef = GameInfo.Haikesi_Relics[e.relicType]
        if relicDef ~= nil then
            table.insert(relicIndexes, tostring(relicDef.Index))
        end
    end

    -- Explicitly clear trailing stale slots
    for i = newCount + 1, oldCount do
        pPlayer:SetProperty(RelicsSlotPropertyPrefix .. i, nil)
        pPlayer:SetProperty(RelicsMetaPropertyPrefix .. i, nil)
    end

    pPlayer:SetProperty(RelicsCountPropertyKey, newCount)
    pPlayer:SetProperty(RelicsPropertyKey, table.concat(relicIndexes, "|"))
end

local function GetSelectedRelicTypeListForPlayer(pPlayer)
    local entries = GetActiveSlotEntries(pPlayer)
    local relicTypes = {}
    for _, e in ipairs(entries) do
        table.insert(relicTypes, e.relicType)
    end
    return relicTypes
end

local function GetSelectedRelicTypesForPlayer(pPlayer)
    local selected = {}
    for _, e in ipairs(GetActiveSlotEntries(pPlayer)) do
        selected[e.relicType] = true
    end
    return selected
end

local function CountRelicTypeForPlayer(pPlayer, targetRelicType)
    local c = 0
    for _, e in ipairs(GetActiveSlotEntries(pPlayer)) do
        if e.relicType == targetRelicType then
            c = c + 1
        end
    end
    return c
end

local function HasActiveRelic(pPlayer, relicType)
    return CountRelicTypeForPlayer(pPlayer, relicType) > 0
end

--||======================= Capital Plot Gate Synchronization ========================||--
local function AttachModifierOnce(pPlayer, modId)
    local key = ATTACHED_PROP_PREFIX .. modId
    if (pPlayer:GetProperty(key) or 0) > 0 then
        return false
    end
    if GameInfo.Modifiers[modId] == nil then
        return false
    end
    pPlayer:AttachModifierByID(modId)
    pPlayer:SetProperty(key, 1)
    return true
end

local function AttachNextCounterModifier(pPlayer, prefix, maxLayers)
    local usedKey = CNTR_USED_PROP_PREFIX .. prefix
    local used = tonumber(pPlayer:GetProperty(usedKey) or 0) or 0
    local nextLayer = used + 1
    if maxLayers ~= nil and maxLayers > 1 then
        if nextLayer > maxLayers then
            nextLayer = maxLayers
        end
        local modId = prefix .. tostring(nextLayer)
        if GameInfo.Modifiers[modId] ~= nil then
            pPlayer:AttachModifierByID(modId)
            pPlayer:SetProperty(usedKey, nextLayer)
            return true
        end
    else
        local modId = (maxLayers == 1) and (prefix .. "1") or prefix
        if GameInfo.Modifiers[modId] ~= nil then
            pPlayer:AttachModifierByID(modId)
            pPlayer:SetProperty(usedKey, nextLayer)
            return true
        end
    end
    return false
end

local function SyncPlayerCapitalGateProperties(playerID)
    if IsLegacyCaplessSave() then return end
    if playerID == nil or playerID < 0 or playerID > 63 then return end
    local pPlayer = Players[playerID]
    if pPlayer == nil then return end

    EnsureCapRegistries()

    local entries = GetActiveSlotEntries(pPlayer)
    local relicCounts = {}
    local activeMimicTraits = {}
    local activeTributeTraits = {}

    for _, e in ipairs(entries) do
        relicCounts[e.relicType] = (relicCounts[e.relicType] or 0) + 1
        if e.relicType == 'MIMICRUNE' and e.meta ~= nil and e.meta ~= '' then
            activeMimicTraits[e.meta] = 1
        elseif e.relicType == 'TRIBUTERUNE' and e.meta ~= nil and e.meta ~= '' then
            local tt = ResolveCityStateTrait(e.meta)
            if tt ~= nil then
                activeTributeTraits[tt] = 1
            end
        end
    end

    -- Legacy fallback for pre-upgrade MIMIC / TRIBUTE entries without slot meta
    local traitProp = pPlayer:GetProperty(MimicTraitKey)
    if traitProp ~= nil and traitProp ~= '' and (relicCounts['MIMICRUNE'] or 0) > 0 then
        local hasAnyMeta = false
        for _, e in ipairs(entries) do
            if e.relicType == 'MIMICRUNE' and e.meta ~= '' then hasAnyMeta = true; break end
        end
        if not hasAnyMeta then
            for tt in string.gmatch(traitProp, "[^|]+") do
                activeMimicTraits[tt] = 1
            end
        end
    end

    local desired = {}
    local desiredKeys = {}
    local function SetDesired(propName, val)
        if propName == nil or val == nil or val <= 0 then return end
        if desired[propName] == nil then
            table.insert(desiredKeys, propName)
        end
        desired[propName] = val
    end

    -- 1. Regular & AI Relics (deterministic sorted order)
    local relicTypeList = {}
    for rt, _ in pairs(relicCounts) do
        table.insert(relicTypeList, rt)
    end
    table.sort(relicTypeList)
    for _, rt in ipairs(relicTypeList) do
        local regs = g_RelicRegMap[rt]
        if regs ~= nil then
            for _, reg in ipairs(regs) do
                if reg.Mode == 'CAP_GATE' and reg.PropName ~= nil then
                    local cnt = math.min(relicCounts[rt], reg.MaxLayers)
                    SetDesired(reg.PropName, cnt)
                    -- Ensure threshold layers 1..cnt are attached (idempotent)
                    for layer = 1, cnt do
                        AttachModifierOnce(pPlayer, reg.GatePrefix .. tostring(layer))
                    end
                end
            end
        end
    end

    -- 2. MIMIC Traits (deterministic sorted order)
    local mimicList = {}
    for tt, _ in pairs(activeMimicTraits) do
        table.insert(mimicList, tt)
    end
    table.sort(mimicList)
    for _, tt in ipairs(mimicList) do
        local regs = g_MimicRegMap[tt]
        if regs ~= nil then
            for _, reg in ipairs(regs) do
                if reg.Mode == 'CAP_GATE' and reg.PropName ~= nil then
                    SetDesired(reg.PropName, 1)
                    AttachModifierOnce(pPlayer, reg.GateModifier)
                end
            end
        end
    end

    -- 3. TRIBUTE City-State Traits (deterministic sorted order)
    local tributeList = {}
    for tt, _ in pairs(activeTributeTraits) do
        table.insert(tributeList, tt)
    end
    table.sort(tributeList)
    for _, tt in ipairs(tributeList) do
        local regs = g_TributeRegMap[tt]
        if regs ~= nil then
            for _, reg in ipairs(regs) do
                if reg.Mode == 'CAP_GATE' and reg.PropName ~= nil then
                    SetDesired(reg.PropName, 1)
                    AttachModifierOnce(pPlayer, reg.GateModifier)
                end
            end
        end
    end

    table.sort(desiredKeys)

    local oldPlotIdx = tonumber(pPlayer:GetProperty(CAP_PLOT_PROP_KEY) or -1) or -1
    local oldKeysStr = pPlayer:GetProperty(CAP_KEYS_PROP_KEY) or ""
    local oldKeys = {}
    if oldKeysStr ~= "" then
        for k in string.gmatch(oldKeysStr, "[^|]+") do
            table.insert(oldKeys, k)
        end
    end

    local pCap = pPlayer:GetCities() and pPlayer:GetCities():GetCapitalCity() or nil
    local newPlot = (pCap ~= nil) and Map.GetPlot(pCap:GetX(), pCap:GetY()) or nil
    local newPlotIdx = (newPlot ~= nil) and newPlot:GetIndex() or -1

    -- If capital moved or was lost, zero ALL previously stamped keys on old capital plot
    if oldPlotIdx >= 0 and oldPlotIdx ~= newPlotIdx then
        local oldPlot = Map.GetPlotByIndex(oldPlotIdx)
        if oldPlot ~= nil then
            for _, k in ipairs(oldKeys) do
                oldPlot:SetProperty(k, 0)
            end
        end
    end

    if newPlot ~= nil then
        -- If staying on same capital plot, zero any key no longer in desired
        if oldPlotIdx == newPlotIdx then
            for _, k in ipairs(oldKeys) do
                if desired[k] == nil then
                    newPlot:SetProperty(k, 0)
                end
            end
        end
        -- Stamp all currently desired gate properties onto capital plot
        for _, k in ipairs(desiredKeys) do
            newPlot:SetProperty(k, desired[k])
        end
        pPlayer:SetProperty(CAP_PLOT_PROP_KEY, newPlotIdx)
        pPlayer:SetProperty(CAP_KEYS_PROP_KEY, table.concat(desiredKeys, "|"))
    else
        pPlayer:SetProperty(CAP_PLOT_PROP_KEY, -1)
        pPlayer:SetProperty(CAP_KEYS_PROP_KEY, "")
    end
end

--||======================= Prerequisites ========================||--
local function IsTechnologyPrerequisiteMet(pPlayer, techType, allowInProgress)
    local tech = GameInfo.Technologies[techType]
    if tech == nil then return false end
    local pTechs = pPlayer:GetTechs()
    if pTechs == nil then return false end
    if pTechs:HasTech(tech.Index) then return true end
    return allowInProgress == 1
        and (pTechs:GetResearchingTech() == tech.Index or pTechs:IsResearchingTech(tech.Index))
end

local function PlayerHasTrait(playerID, traitType)
    if playerID == nil or playerID == PlayerTypes.NONE or traitType == nil then return false end
    local pPlayer = Players[playerID]
    if pPlayer == nil then return false end
    return (pPlayer:GetProperty('PROPERTY_' .. traitType) or 0) > 0
end

local function PlayerNativelyHasTrait(playerID, traitType)
    if playerID == nil or traitType == nil then return false end
    local civType, leaderType = GetPlayerConfigTypes(playerID)
    if civType ~= nil then
        for row in GameInfo.CivilizationTraits() do
            if row.CivilizationType == civType and row.TraitType == traitType then
                return true
            end
        end
    end
    if leaderType ~= nil then
        for row in GameInfo.LeaderTraits() do
            if row.LeaderType == leaderType and row.TraitType == traitType then
                return true
            end
        end
    end
    return false
end

local function AreRelicPrerequisitesMet(pPlayer, relicType, selectedTypes)
    local tableAvailable = GameInfo.Haikesi_Relic_Prerequisites ~= nil
    if tableAvailable then
        for req in GameInfo.Haikesi_Relic_Prerequisites() do
            if req.RelicType == relicType then
                if req.PrerequisiteKind == 'RELIC' then
                    if not selectedTypes[req.PrerequisiteType] then return false end
                elseif req.PrerequisiteKind == 'TECHNOLOGY' then
                    if not IsTechnologyPrerequisiteMet(pPlayer, req.PrerequisiteType, req.AllowInProgress) then return false end
                elseif req.PrerequisiteKind == 'TRAIT' then
                    if not PlayerHasTrait(pPlayer:GetID(), req.PrerequisiteType) then return false end
                elseif req.PrerequisiteKind == 'EXCLUDE_TRAIT' then
                    if PlayerHasTrait(pPlayer:GetID(), req.PrerequisiteType) then return false end
                else
                    return false
                end
            end
        end
    end
    return true
end

local function CanGrantRelicFromBonus(pPlayer, relicType, selectedTypes)
    local relicDef = GameInfo.Haikesi_Relics[relicType]
    if relicDef == nil or relicDef.IsActive ~= 1 then return false end
    if relicDef.SelectionOnly == 1 then return false end
    if selectedTypes[relicType] and relicDef.IsRepeatable ~= 1 then return false end
    if pPlayer:GetProperty(LOCKED_PROP_PREFIX .. relicType) == 1 then return false end

    if relicDef.MinTurn ~= nil or relicDef.MaxTurn ~= nil then
        local currentTurn = Game.GetCurrentGameTurn()
        local scaledMin = ScaleTurnForGameSpeed(relicDef.MinTurn)
        local scaledMax = ScaleTurnForGameSpeed(relicDef.MaxTurn)
        if scaledMin ~= nil and currentTurn < scaledMin then return false end
        if scaledMax ~= nil and currentTurn > scaledMax then return false end
    end

    return AreRelicPrerequisitesMet(pPlayer, relicType, selectedTypes)
end

--||======================= Event-Triggered Lua Relics (No Capital-Move Exploit) ========================||--
local function FindStrongestUnlockedUnitForClass(pPlayer, promotionClass)
    local pTechs = pPlayer:GetTechs()
    local pCulture = pPlayer:GetCulture()
    local civType = GetPlayerConfigTypes(pPlayer:GetID())
    local playerTraits = {}
    if civType ~= nil then
        for row in GameInfo.CivilizationTraits() do
            if row.CivilizationType == civType and row.TraitType ~= nil then
                playerTraits[row.TraitType] = true
            end
        end
    end
    local _, leaderType = GetPlayerConfigTypes(pPlayer:GetID())
    if leaderType ~= nil then
        for row in GameInfo.LeaderTraits() do
            if row.LeaderType == leaderType and row.TraitType ~= nil then
                playerTraits[row.TraitType] = true
            end
        end
    end

    -- Map base unit -> civ unique override if owned
    local uniqueOverride = {}
    if GameInfo.UnitReplaces then
        for row in GameInfo.UnitReplaces() do
            local uInfo = GameInfo.Units[row.CivUniqueUnitType]
            if uInfo ~= nil and (uInfo.TraitType == nil or playerTraits[uInfo.TraitType]) then
                uniqueOverride[row.ReplacesUnitType] = row.CivUniqueUnitType
            end
        end
    end

    local bestUnitType = nil
    local bestStrength = -1
    for u in GameInfo.Units() do
        if u.PromotionClass == promotionClass
            and (tonumber(u.Cost) or 0) > 0
            and u.CanTrain ~= false and tonumber(u.CanTrain) ~= 0 then
            local traitOk = (u.TraitType == nil or playerTraits[u.TraitType] == true)
            if traitOk then
                local techOk = true
                if u.PrereqTech ~= nil then
                    local ti = GameInfo.Technologies[u.PrereqTech]
                    techOk = (ti ~= nil and pTechs ~= nil and pTechs:HasTech(ti.Index))
                end
                local civicOk = true
                if u.PrereqCivic ~= nil then
                    local ci = GameInfo.Civics[u.PrereqCivic]
                    civicOk = (ci ~= nil and pCulture ~= nil and pCulture:HasCivic(ci.Index))
                end
                if techOk and civicOk then
                    local candidateType = uniqueOverride[u.UnitType] or u.UnitType
                    local candInfo = GameInfo.Units[candidateType] or u
                    local str = math.max(tonumber(candInfo.Combat) or 0, tonumber(candInfo.RangedCombat) or 0)
                    if str > bestStrength or (str == bestStrength and bestUnitType ~= nil and candidateType < bestUnitType) then
                        bestStrength = str
                        bestUnitType = candidateType
                    end
                end
            end
        end
    end
    return bestUnitType
end

local function GrantDistrictTriggerReward(playerID, districtTypeStr, plotX, plotY)
    local pPlayer = Players[playerID]
    if pPlayer == nil then return end
    local pPlot = Map.GetPlot(plotX, plotY)
    if pPlot == nil then return end

    if districtTypeStr == 'DISTRICT_COTHON' and HasActiveRelic(pPlayer, 'DUALWIELDRUNE') then
        local markKey = 'PROP_NW_HK_COTH_' .. tostring(playerID)
        if (pPlot:GetProperty(markKey) or 0) == 0 then
            local pInf = pPlayer:GetInfluence()
            if pInf ~= nil and pInf.ChangeTokensToGive ~= nil then
                pPlot:SetProperty(markKey, 1)
                pInf:ChangeTokensToGive(1)
            end
        end
    elseif districtTypeStr == 'DISTRICT_ROYAL_NAVY_DOCKYARD' and HasActiveRelic(pPlayer, 'DRAWYOURSWORDRUNE') then
        local markKey = 'PROP_NW_HK_DOCK_' .. tostring(playerID)
        if (pPlot:GetProperty(markKey) or 0) == 0 then
            pPlot:SetProperty(markKey, 1)
            local unitType = FindStrongestUnlockedUnitForClass(pPlayer, 'PROMOTION_CLASS_NAVAL_RANGED') or 'UNIT_QUADRIREME'
            local pNewUnit = UnitManager.InitUnitValidAdjacentHex(playerID, unitType, plotX, plotY, 2)
            if pNewUnit ~= nil and pNewUnit.GetAbility ~= nil and GameInfo.UnitAbilities['ABILITY_NW_HK_DOCKYARD_SEA_MOVE'] ~= nil then
                local pAb = pNewUnit:GetAbility()
                if pAb ~= nil then
                    pAb:ChangeAbilityCount('ABILITY_NW_HK_DOCKYARD_SEA_MOVE', 1)
                end
            end
        end
    elseif districtTypeStr == 'DISTRICT_ACROPOLIS' and HasActiveRelic(pPlayer, 'FEYMAGICRUNE') then
        local markKey = 'PROP_NW_HK_ACRO_' .. tostring(playerID)
        if (pPlot:GetProperty(markKey) or 0) == 0 then
            pPlot:SetProperty(markKey, 1)
            local unitType = FindStrongestUnlockedUnitForClass(pPlayer, 'PROMOTION_CLASS_ANTI_CAVALRY') or 'UNIT_SPEARMAN'
            UnitManager.InitUnitValidAdjacentHex(playerID, unitType, plotX, plotY, 1)
        end
    end
end

local function ScanExistingCompletedDistrictsForRelic(playerID, targetDistrictType)
    local pPlayer = Players[playerID]
    if pPlayer == nil then return end
    local dInfo = GameInfo.Districts[targetDistrictType]
    if dInfo == nil then return end
    local targetIdx = dInfo.Index
    local pDistricts = pPlayer:GetDistricts()
    if pDistricts == nil then return end

    -- Sort deterministically by plotIndex before granting
    local matched = {}
    for _, pDist in pDistricts:Members() do
        if pDist ~= nil and pDist:GetType() == targetIdx and pDist:IsComplete() then
            local dx, dy = pDist:GetX(), pDist:GetY()
            local pPlot = Map.GetPlot(dx, dy)
            if pPlot ~= nil then
                table.insert(matched, { idx = pPlot:GetIndex(), x = dx, y = dy })
            end
        end
    end
    table.sort(matched, function(a, b) return a.idx < b.idx end)
    for _, m in ipairs(matched) do
        GrantDistrictTriggerReward(playerID, targetDistrictType, m.x, m.y)
    end
end

local function OnDistrictBuildProgressChanged(playerID, districtID, cityID, x, y, districtType, era, civ, percentComplete)
    if IsLegacyCaplessSave() then return end
    if percentComplete ~= 100 then return end
    local dInfo = GameInfo.Districts[districtType]
    if dInfo == nil or dInfo.DistrictType == nil then return end
    GrantDistrictTriggerReward(playerID, dInfo.DistrictType, x, y)
end

local g_TechPrereqMap = nil
local function GetTechPrereqMap()
    if g_TechPrereqMap ~= nil then return g_TechPrereqMap end
    g_TechPrereqMap = {}
    if GameInfo.TechnologyPrereqs ~= nil then
        for row in GameInfo.TechnologyPrereqs() do
            local tInfo = GameInfo.Technologies[row.Technology]
            local pInfo = GameInfo.Technologies[row.PrereqTech]
            if tInfo ~= nil and pInfo ~= nil then
                if g_TechPrereqMap[tInfo.Index] == nil then g_TechPrereqMap[tInfo.Index] = {} end
                table.insert(g_TechPrereqMap[tInfo.Index], pInfo.Index)
            end
        end
    end
    return g_TechPrereqMap
end

local g_CivicPrereqMap = nil
local function GetCivicPrereqMap()
    if g_CivicPrereqMap ~= nil then return g_CivicPrereqMap end
    g_CivicPrereqMap = {}
    if GameInfo.CivicPrereqs ~= nil then
        for row in GameInfo.CivicPrereqs() do
            local cInfo = GameInfo.Civics[row.Civic]
            local pInfo = GameInfo.Civics[row.PrereqCivic]
            if cInfo ~= nil and pInfo ~= nil then
                if g_CivicPrereqMap[cInfo.Index] == nil then g_CivicPrereqMap[cInfo.Index] = {} end
                table.insert(g_CivicPrereqMap[cInfo.Index], pInfo.Index)
            end
        end
    end
    return g_CivicPrereqMap
end

local function GrantRandomUnresearchedTech(pPlayer)
    local pTechs = pPlayer:GetTechs()
    if pTechs == nil then return end
    local prereqMap = GetTechPrereqMap()
    local researchable = {}
    local fallback = {}
    for row in GameInfo.Technologies() do
        if row.Index ~= nil and not pTechs:HasTech(row.Index) and row.Repeatable ~= true and tonumber(row.Repeatable) ~= 1 then
            local prereqs = prereqMap[row.Index]
            local prereqsMet = true
            if prereqs ~= nil then
                for _, reqIdx in ipairs(prereqs) do
                    if not pTechs:HasTech(reqIdx) then
                        prereqsMet = false
                        break
                    end
                end
            end
            if prereqsMet then
                table.insert(researchable, row.Index)
            else
                table.insert(fallback, row.Index)
            end
        end
    end
    local candidates = (#researchable > 0) and researchable or fallback
    table.sort(candidates)
    if #candidates == 0 then return end
    local pick = candidates[Game.GetRandNum(#candidates, 'HaikesiMadScientistTech') + 1]
    local cost = pTechs:GetResearchCost(pick)
    pTechs:SetResearchProgress(pick, cost)
end

local function GrantRandomUnresearchedCivic(pPlayer)
    local pCulture = pPlayer:GetCulture()
    if pCulture == nil then return end
    local prereqMap = GetCivicPrereqMap()
    local researchable = {}
    local fallback = {}
    for row in GameInfo.Civics() do
        if row.Index ~= nil and not pCulture:HasCivic(row.Index) and row.Repeatable ~= true and tonumber(row.Repeatable) ~= 1 then
            local prereqs = prereqMap[row.Index]
            local prereqsMet = true
            if prereqs ~= nil then
                for _, reqIdx in ipairs(prereqs) do
                    if not pCulture:HasCivic(reqIdx) then
                        prereqsMet = false
                        break
                    end
                end
            end
            if prereqsMet then
                table.insert(researchable, row.Index)
            else
                table.insert(fallback, row.Index)
            end
        end
    end
    local candidates = (#researchable > 0) and researchable or fallback
    table.sort(candidates)
    if #candidates == 0 then return end
    local pick = candidates[Game.GetRandNum(#candidates, 'HaikesiStarlightCivic') + 1]
    local cost = pCulture:GetCultureCost(pick)
    pCulture:SetCulturalProgress(pick, cost)
end

local function OnUnitGreatPersonCreated(playerID, unitID, greatPersonClassID, greatPersonIndividualID)
    if IsLegacyCaplessSave() then return end
    local pPlayer = Players[playerID]
    if pPlayer == nil then return end
    local gpClass = GameInfo.GreatPersonClasses[greatPersonClassID]
    if gpClass ~= nil and gpClass.GreatPersonClassType == 'GREAT_PERSON_CLASS_SCIENTIST' then
        if HasActiveRelic(pPlayer, 'MADSCIENTISTRUNE') then
            GrantRandomUnresearchedTech(pPlayer)
        end
    end
    if HasActiveRelic(pPlayer, 'STARLIGHTSPLENDORRUNE') then
        GrantRandomUnresearchedCivic(pPlayer)
    end
end

local function OnCityAddedToMap(playerID, cityID, cityX, cityY)
    if IsLegacyCaplessSave() then return end
    local pPlayer = Players[playerID]
    if pPlayer == nil then return end

    -- Sync capital plot gates (handles Turn 1 first settle before capital existed!)
    SyncPlayerCapitalGateProperties(playerID)
end

-- MAYABUPGRADERUNE: only newly founded cities (GameEvents.CityBuilt, never on save-reload or capture)
-- within 6 tiles of capital (excluding capital itself) receive 1 Builder.
local function OnCityBuilt(playerID, cityID, cityX, cityY)
    if IsLegacyCaplessSave() then return end
    local pPlayer = Players[playerID]
    if pPlayer == nil then return end

    SyncPlayerCapitalGateProperties(playerID)

    if HasActiveRelic(pPlayer, 'MAYABUPGRADERUNE') then
        local pCap = pPlayer:GetCities():GetCapitalCity()
        local pPlot = Map.GetPlot(cityX, cityY)
        if pCap ~= nil and pCap:GetID() ~= cityID and pPlot ~= nil then
            local markKey = 'PROP_NW_HK_MAYAB_' .. tostring(playerID)
            if (pPlot:GetProperty(markKey) or 0) == 0 then
                local dist = Map.GetPlotDistance(pCap:GetX(), pCap:GetY(), cityX, cityY)
                if dist <= 6 then
                    pPlot:SetProperty(markKey, 1)
                    UnitManager.InitUnitValidAdjacentHex(playerID, 'UNIT_BUILDER', cityX, cityY, 2)
                end
            end
        end
    end
end

local function OnCityConquered(newPlayerID, oldPlayerID, newCityID, cityX, cityY)
    SyncPlayerCapitalGateProperties(oldPlayerID)
    SyncPlayerCapitalGateProperties(newPlayerID)
end

local function OnCapitalCityChanged(playerID, cityID)
    SyncPlayerCapitalGateProperties(playerID)
end

local function OnCityProjectCompleted(playerID, cityID, projectIndex, buildingIndex, x, y, isCancelled)
    if not isCancelled then
        SyncPlayerCapitalGateProperties(playerID)
    end
end

--||======================= Core: Apply & Remove One Relic ========================||--
local function IsRelicPlaceholder(relicType)
    local relicModifierMap = EnsureRelicModifierMap()
    local modifierIds = relicModifierMap[relicType]
    if not modifierIds or #modifierIds == 0 then
        return true
    end
    for _, modId in ipairs(modifierIds) do
        if modId ~= PLACEHOLDER_MODIFIER_ID then
            return false
        end
    end
    return true
end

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

    EnsureCapRegistries()

    local entries = GetActiveSlotEntries(pPlayer)
    local prevCount = #entries
    table.insert(entries, { relicType = relicType, meta = '' })
    SaveActiveSlotEntries(pPlayer, entries, prevCount)

    -- Apply modifiers according to Haikesi_Cap_Modifier_Registry classification (legacy saves keep direct raw-attach)
    local regs = (not IsLegacyCaplessSave()) and g_RelicRegMap[relicType] or nil
    if regs ~= nil then
        for _, reg in ipairs(regs) do
            if reg.Mode == 'ONE_SHOT' or reg.Mode == 'COUNTER' then
                if GameInfo.Modifiers[reg.ModifierId] ~= nil then
                    pPlayer:AttachModifierByID(reg.ModifierId)
                end
            elseif reg.Mode == 'CAP_GATE' then
                -- Gate layers are lazily attached & activated in SyncPlayerCapitalGateProperties
            elseif reg.Mode == 'LUA_HANDLED' then
                -- Handled deterministically in Lua hooks
            end
        end
    else
        -- Legacy save or missing registry fallback: raw-attach original modifiers
        local relicModifierMap = EnsureRelicModifierMap()
        local modifierIds = relicModifierMap[relicType]
        if modifierIds then
            for _, modId in ipairs(modifierIds) do
                pPlayer:AttachModifierByID(modId)
            end
        end
    end

    -- Track pending MIMIC / TRIBUTE selections via independent counters
    if relicType == 'MIMICRUNE' then
        local pm = tonumber(pPlayer:GetProperty(PendingMimicKey) or 0) or 0
        pPlayer:SetProperty(PendingMimicKey, pm + 1)
    elseif relicType == 'TRIBUTERUNE' then
        local pt = tonumber(pPlayer:GetProperty(PendingTributeKey) or 0) or 0
        pPlayer:SetProperty(PendingTributeKey, pt + 1)
    end

    -- Immediate district scans for event-triggered relics (non-legacy only; legacy already attached raw SQL)
    if not IsLegacyCaplessSave() then
        if relicType == 'DUALWIELDRUNE' then
            ScanExistingCompletedDistrictsForRelic(iPlayer, 'DISTRICT_COTHON')
        elseif relicType == 'DRAWYOURSWORDRUNE' then
            ScanExistingCompletedDistrictsForRelic(iPlayer, 'DISTRICT_ROYAL_NAVY_DOCKYARD')
        elseif relicType == 'FEYMAGICRUNE' then
            ScanExistingCompletedDistrictsForRelic(iPlayer, 'DISTRICT_ACROPOLIS')
        end
    end

    Haikesi_ApplyLuaEffect(iPlayer, relicType)
    SyncPlayerCapitalGateProperties(iPlayer)

    print("[Haikesi GamePlay] Player" .. iPlayer .. " gained relic " .. relicType .. " (Index=" .. relicDef.Index .. ")")
    return true
end

local function RemoveTokenFromPipeString(str, tokenToRemove)
    if str == nil or str == '' then return '' end
    local kept = {}
    local removed = false
    for tok in string.gmatch(str, "[^|]+") do
        if not removed and tok == tokenToRemove then
            removed = true
        else
            table.insert(kept, tok)
        end
    end
    return table.concat(kept, "|")
end

-- Discard an existing active relic slot (1-based index):
--   - Removes ongoing effects immediately (CAP_GATE -> property decrement/0, COUNTER -> negative counter, Lua flags -> 0)
--   - Preserves all past one-time impacts (gold/faith/units/techs/civics/pop/envoys/buildings)
--   - Locks non-repeatable relics (IsRepeatable ~= 1) via PROP_NW_HAIKESI_LOCKED_<RelicType> = 1
local function RemoveRelicSlotFromPlayer(iPlayer, slotIndex)
    local pPlayer = Players[iPlayer]
    if pPlayer == nil then return false end

    EnsureCapRegistries()

    local entries = GetActiveSlotEntries(pPlayer)
    local oldCount = #entries
    if slotIndex == nil or slotIndex < 1 or slotIndex > oldCount then
        return false
    end

    local removed = entries[slotIndex]
    local relicType = removed.relicType
    local meta = removed.meta or ''
    table.remove(entries, slotIndex)
    SaveActiveSlotEntries(pPlayer, entries, oldCount)

    local relicDef = GameInfo.Haikesi_Relics[relicType]

    -- 1. Lock non-repeatable relics permanently (strictly follows DB IsRepeatable)
    if relicDef == nil or relicDef.IsRepeatable ~= 1 then
        pPlayer:SetProperty(LOCKED_PROP_PREFIX .. relicType, 1)
    end

    -- 2. Apply COUNTER negative offsets for Player-level numeric modifiers (e.g., Great Person points)
    local regs = g_RelicRegMap[relicType]
    if regs ~= nil then
        for _, reg in ipairs(regs) do
            if reg.Mode == 'COUNTER' then
                AttachNextCounterModifier(pPlayer, reg.GatePrefix, reg.MaxLayers)
            end
        end
    end

    -- 3. Clear Lua-driven ongoing effects when no remaining copy is held
    if relicType == 'DOUBLEEXISTENCERUNE' then
        -- Discarding 手快全拿 removes its "no reroll" penalty, while keeping team-wide lock so it cannot roll again
        if not HasActiveRelic(pPlayer, 'DOUBLEEXISTENCERUNE') then
            pPlayer:SetProperty(NO_REROLL_PROP_KEY, 0)
        end
        pPlayer:SetProperty(LOCKED_PROP_PREFIX .. 'DOUBLEEXISTENCERUNE', 1)
    elseif relicType == 'DICEMANIACRUNE' then
        if not HasActiveRelic(pPlayer, 'DICEMANIACRUNE') then
            pPlayer:SetProperty(DICEMANIAC_PROP_KEY, 0)
        end
    elseif relicType == 'MIMICRUNE' then
        if meta ~= '' then
            -- Clear imitated Trait's ongoing effects (CAP_GATE via Sync + COUNTER + PROPERTY_<Trait>)
            local mRegs = g_MimicRegMap[meta]
            if mRegs ~= nil then
                for _, reg in ipairs(mRegs) do
                    if reg.Mode == 'COUNTER' then
                        AttachNextCounterModifier(pPlayer, reg.GateModifier, 0)
                    end
                end
            end
            -- Clear PROPERTY_<Trait> marker if player doesn't still hold another copy or natively own it
            local stillHas = false
            for _, e in ipairs(entries) do
                if e.relicType == 'MIMICRUNE' and e.meta == meta then stillHas = true; break end
            end
            if not stillHas and not PlayerNativelyHasTrait(iPlayer, meta) then
                pPlayer:SetProperty('PROPERTY_' .. meta, 0)
            end
            local updatedTraitStr = RemoveTokenFromPipeString(pPlayer:GetProperty(MimicTraitKey), meta)
            pPlayer:SetProperty(MimicTraitKey, updatedTraitStr)
        else
            local pm = tonumber(pPlayer:GetProperty(PendingMimicKey) or 0) or 0
            if pm > 0 then
                pPlayer:SetProperty(PendingMimicKey, pm - 1)
            end
        end
    elseif relicType == 'TRIBUTERUNE' then
        if meta ~= '' then
            local stillHas = false
            for _, e in ipairs(entries) do
                if e.relicType == 'TRIBUTERUNE' and e.meta == meta then stillHas = true; break end
            end
            local traitType = ResolveCityStateTrait(meta)
            if traitType ~= nil then
                local tRegs = g_TributeRegMap[traitType]
                if tRegs ~= nil then
                    for _, reg in ipairs(tRegs) do
                        if reg.Mode == 'COUNTER' then
                            AttachNextCounterModifier(pPlayer, reg.GateModifier, 0)
                        end
                    end
                end
                if not stillHas and not PlayerNativelyHasTrait(iPlayer, traitType) then
                    pPlayer:SetProperty('PROPERTY_' .. traitType, 0)
                end
            end
            if not stillHas then
                pPlayer:SetProperty(TRIBUTE_PROP_PREFIX .. meta, nil)
            end
        else
            local pt = tonumber(pPlayer:GetProperty(PendingTributeKey) or 0) or 0
            if pt > 0 then
                pPlayer:SetProperty(PendingTributeKey, pt - 1)
            end
        end
    end

    -- 4. Immediately reconcile capital plot gate properties
    SyncPlayerCapitalGateProperties(iPlayer)

    print(string.format("[Haikesi GamePlay] Player%d discarded slot %d (%s, meta=%s)", iPlayer, slotIndex, relicType, meta))
    return true
end

-- Deterministic AI discard selection (lowest priority score discarded first; FIFO tie-break)
local function PickAIDiscardSlot(pAI)
    local entries = GetActiveSlotEntries(pAI)
    if #entries == 0 then return nil end

    local bestSlot = 1
    local bestPri = AI_DISCARD_PRIORITY[entries[1].relicType] or 4
    for i = 2, #entries do
        local pri = AI_DISCARD_PRIORITY[entries[i].relicType] or 4
        if pri < bestPri then
            bestPri = pri
            bestSlot = i
        end
    end
    return bestSlot
end

local function GetAIRelicDispatcherPlayerID()
    for id = 0, 63 do
        local p = Players[id]
        if p ~= nil and p:IsHuman() and p:IsAlive() then
            return id
        end
    end
    return -1
end

--||======================= Main Event Handler: Atomic Select + Discard ========================||--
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

    -- 量子计算额外选择：确认选牌时原子扣减 PROP_NW_HAIKESI_QUANTUM
    if param.IsQuantumPick == true then
        local qCount = tonumber(pPlayer:GetProperty(QUANTUM_PROP_KEY) or 0) or 0
        if qCount > 0 then
            pPlayer:SetProperty(QUANTUM_PROP_KEY, qCount - 1)
            print("[Haikesi GamePlay] 量子计算 玩家" .. iPlayer .. " 确认消费一次机会（剩余 " .. (qCount - 1) .. "）")
        end
    end

    -- 1. Build ordered candidate new cards: [1]=main, then ExtraSelected, then ExtraBonus
    local candidateNew = {}
    local mainType = param.RelicType
    if GameInfo.Haikesi_Relics[mainType] == nil then
        print("[Haikesi GamePlay] unknown main relicType: " .. tostring(mainType))
        return
    end
    table.insert(candidateNew, { relicType = mainType, isSelection = true })

    local doubleBundleEndIdx = 1
    if param.ExtraSelectedRelicTypes ~= nil then
        for _, extraType in ipairs(param.ExtraSelectedRelicTypes) do
            if GameInfo.Haikesi_Relics[extraType] ~= nil then
                table.insert(candidateNew, { relicType = extraType, isSelection = true })
                doubleBundleEndIdx = #candidateNew
            end
        end
    end

    local bonusStartIdx = #candidateNew + 1
    if param.ExtraRelicTypes ~= nil then
        local preSelected = GetSelectedRelicTypesForPlayer(pPlayer)
        for _, c in ipairs(candidateNew) do preSelected[c.relicType] = true end
        for _, extraType in ipairs(param.ExtraRelicTypes) do
            if CanGrantRelicFromBonus(pPlayer, extraType, preSelected) then
                table.insert(candidateNew, { relicType = extraType, isSelection = false })
                preSelected[extraType] = true
            end
        end
    end
    local bonusEndIdx = #candidateNew

    -- 2. Parse DiscardNewIndices (Rule 1A: discarded new cards do NOT execute Apply; lock if non-repeatable)
    local discardNewSet = {}
    if param.DiscardNewIndices ~= nil then
        for _, idx in ipairs(param.DiscardNewIndices) do
            local n = tonumber(idx)
            if n ~= nil and n >= 1 and n <= #candidateNew then
                discardNewSet[n] = true
            end
        end
    end

    -- 服务端反漏洞：若主选为手快全拿(DOUBLEEXISTENCERUNE)且客户端试图单独取消其本体，则连带取消其附带新卡，禁止零代价白嫖双卡
    if mainType == 'DOUBLEEXISTENCERUNE' and discardNewSet[1] and doubleBundleEndIdx > 1 then
        for i = 2, doubleBundleEndIdx do
            discardNewSet[i] = true
        end
    end

    -- 服务端反漏洞：若骰子狂人(DICEMANIACRUNE)携带了附赠新卡(ExtraRelicTypes)，且本轮所有骰子狂人本体都被取消，
    -- 则连带取消对应附赠新卡，禁止查看附赠卡后舍弃骰子狂人本体白嫖附赠卡
    if bonusEndIdx >= bonusStartIdx then
        local hasDiceInSelection = false
        local allDiceDiscarded = true
        for i = 1, bonusStartIdx - 1 do
            if candidateNew[i].relicType == 'DICEMANIACRUNE' then
                hasDiceInSelection = true
                if not discardNewSet[i] then
                    allDiceDiscarded = false
                end
            end
        end
        if hasDiceInSelection and allDiceDiscarded then
            for i = bonusStartIdx, bonusEndIdx do
                discardNewSet[i] = true
            end
        end
    end

    local keptNew = {}
    for idx, card in ipairs(candidateNew) do
        if discardNewSet[idx] then
            local rDef = GameInfo.Haikesi_Relics[card.relicType]
            if rDef == nil or rDef.IsRepeatable ~= 1 then
                pPlayer:SetProperty(LOCKED_PROP_PREFIX .. card.relicType, 1)
            end
            if card.relicType == 'DOUBLEEXISTENCERUNE' then
                local myTeam = pPlayer:GetTeam()
                for pid = 0, 63 do
                    local pOther = Players[pid]
                    if pOther and pOther:IsHuman() and pOther:GetTeam() == myTeam then
                        pOther:SetProperty(LOCKED_PROP_PREFIX .. 'DOUBLEEXISTENCERUNE', 1)
                    end
                end
            end
            print("[Haikesi GamePlay] Player" .. iPlayer .. " cancelled newly picked relic " .. card.relicType)
        else
            table.insert(keptNew, card)
        end
    end

    -- 3. Execute requested old-slot discards (deduplicated & sorted descending so indices stay stable)
    local cap = GetMaxRelicsCap()
    local curEntries = GetActiveSlotEntries(pPlayer)
    local curCount = #curEntries

    local oldSlotsToDiscard = {}
    local seenOldSlot = {}
    if param.DiscardOldSlots ~= nil then
        for _, s in ipairs(param.DiscardOldSlots) do
            local sn = tonumber(s)
            if sn ~= nil and sn >= 1 and sn <= curCount and not seenOldSlot[sn] then
                seenOldSlot[sn] = true
                table.insert(oldSlotsToDiscard, sn)
            end
        end
    end
    table.sort(oldSlotsToDiscard, function(a, b) return a > b end)

    for _, slotIdx in ipairs(oldSlotsToDiscard) do
        RemoveRelicSlotFromPlayer(iPlayer, slotIdx)
    end

    -- Server authority safety: enforce cap even if malformed packet had too few discards
    if cap > 0 then
        local remainingCount = #GetActiveSlotEntries(pPlayer)
        while remainingCount + #keptNew > cap and remainingCount > 0 do
            RemoveRelicSlotFromPlayer(iPlayer, 1)
            remainingCount = #GetActiveSlotEntries(pPlayer)
        end
        while #keptNew > cap do
            table.remove(keptNew)
        end
    end

    -- 4. Apply all retained new cards
    for _, card in ipairs(keptNew) do
        ApplyRelicToPlayer(iPlayer, card.relicType, card.isSelection)
    end

    -- 5. AI Relics + Deterministic AI Cap Discard (strictly aiID = 0..63 ascending)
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
                        local aiSelected = GetSelectedRelicTypesForPlayer(pAI)
                        local aiLocked = (pAI:GetProperty(LOCKED_PROP_PREFIX .. aiRelic) == 1)
                        if (not aiSelected[aiRelic]) and (not aiLocked) then
                            if cap > 0 then
                                local aiCount = #GetActiveSlotEntries(pAI)
                                while aiCount + 1 > cap and aiCount > 0 do
                                    local dropSlot = PickAIDiscardSlot(pAI)
                                    if dropSlot == nil then break end
                                    RemoveRelicSlotFromPlayer(aiID, dropSlot)
                                    aiCount = #GetActiveSlotEntries(pAI)
                                end
                            end
                            if ApplyRelicToPlayer(aiID, aiRelic, true) then
                                print("[Haikesi GamePlay] AI Player" .. aiID .. " gained AI relic " .. aiRelic)
                            end
                        else
                            print("[Haikesi GamePlay] AI Player" .. aiID .. " 已选/已锁 " .. aiRelic .. "，跳过")
                        end
                    end
                end
            end
        end
    end
end

--||======================= MIMIC 能力选择确认 ========================||--
function HaikesiSelectAbility(iPlayer, param)
    if param == nil or param.TraitType == nil then
        print("[Haikesi GamePlay] invalid HaikesiSelectAbility param")
        return
    end
    local pPlayer = Players[iPlayer]
    if pPlayer == nil then return end
    local traitType = param.TraitType

    EnsureCapRegistries()

    -- Bind traitType to the first unassigned MIMICRUNE slot
    local entries = GetActiveSlotEntries(pPlayer)
    local bound = false
    for i, e in ipairs(entries) do
        if e.relicType == 'MIMICRUNE' and (e.meta == nil or e.meta == '') then
            e.meta = traitType
            pPlayer:SetProperty(RelicsMetaPropertyPrefix .. i, traitType)
            bound = true
            break
        end
    end

    -- 服务端权威校验：非旧档且无待绑定 MIMICRUNE 槽位（例如已舍弃待选槽后滞后发包）直接拒绝
    if not bound and not IsLegacyCaplessSave() then
        print("[Haikesi GamePlay] MIMIC 拒绝：玩家" .. iPlayer .. " 无待绑定 MIMICRUNE 槽位")
        return
    end

    -- Decrement independent pending counter
    local pm = tonumber(pPlayer:GetProperty(PendingMimicKey) or 0) or 0
    if pm > 0 then
        pPlayer:SetProperty(PendingMimicKey, pm - 1)
    end

    -- Apply Trait modifiers via Haikesi_Cap_Mimic_Registry (legacy saves keep raw-attach)
    local attached = 0
    local mRegs = (not IsLegacyCaplessSave()) and g_MimicRegMap[traitType] or nil
    if mRegs ~= nil and #mRegs > 0 then
        for _, reg in ipairs(mRegs) do
            if reg.Mode == 'ONE_SHOT' or reg.Mode == 'COUNTER' then
                if GameInfo.Modifiers[reg.ModifierId] ~= nil then
                    pPlayer:AttachModifierByID(reg.ModifierId)
                    attached = attached + 1
                end
            elseif reg.Mode == 'PROP_MARKER' then
                pPlayer:SetProperty('PROPERTY_' .. traitType, 1)
            elseif reg.Mode == 'CAP_GATE' then
                if AttachModifierOnce(pPlayer, reg.GateModifier) then
                    attached = attached + 1
                end
            end
        end
    else
        -- Fallback for any non-standard trait not in registry
        for row in GameInfo.TraitModifiers() do
            if row.TraitType == traitType then
                pPlayer:AttachModifierByID(row.ModifierId)
                attached = attached + 1
            end
        end
    end
    pPlayer:SetProperty('PROPERTY_' .. traitType, 1)

    local existing = pPlayer:GetProperty(MimicTraitKey)
    if existing == nil or existing == "" then
        pPlayer:SetProperty(MimicTraitKey, traitType)
    else
        pPlayer:SetProperty(MimicTraitKey, existing .. "|" .. traitType)
    end

    SyncPlayerCapitalGateProperties(iPlayer)
    print(string.format("[Haikesi GamePlay] MIMIC 玩家%d 获得能力 %s (bound=%s, attached=%d)",
        iPlayer, traitType, tostring(bound), attached))
end

--||======================= Lua Effect ========================||--
function Haikesi_ApplyLuaEffect(iPlayer, relicType)
    local pPlayer = Players[iPlayer]
    if pPlayer == nil then return end

    if relicType == 'CIRCLEOFDEATHRUNE' then
        local pCapital = pPlayer:GetCities():GetCapitalCity()
        if pCapital == nil then return end
        local capX, capY = pCapital:GetX(), pCapital:GetY()
        local unitsToKill = {}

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

    if relicType == 'DICEMANIACRUNE' then
        pPlayer:SetProperty(DICEMANIAC_PROP_KEY, 1)
        return
    end

    if relicType == 'DOUBLEEXISTENCERUNE' then
        pPlayer:SetProperty(NO_REROLL_PROP_KEY, 1)
        local myTeam = pPlayer:GetTeam()
        for i = 0, 63 do
            local pOther = Players[i]
            if pOther and pOther:IsHuman() and pOther:GetTeam() == myTeam then
                pOther:SetProperty(LOCKED_PROP_PREFIX .. 'DOUBLEEXISTENCERUNE', 1)
            end
        end
        return
    end

    if relicType == 'HASTYSCRIBBLERUNE' then
        local pTreasury = pPlayer:GetTreasury()
        if pTreasury and pTreasury.SetGoldBalance then
            pTreasury:SetGoldBalance(0)
        end
        return
    end

    if relicType == 'MIMICRUNE'
        or relicType == 'TRIBUTERUNE'
        or relicType == 'QUANTUMCOMPUTINGRUNE'
        or relicType == 'TELEPORTATIONRUNE'
        or relicType == 'COMPOUNDINTERESTRUNE'
        or relicType == 'DUALWIELDRUNE'
        or relicType == 'DRAWYOURSWORDRUNE'
        or relicType == 'FEYMAGICRUNE'
        or relicType == 'MADSCIENTISTRUNE'
        or relicType == 'STARLIGHTSPLENDORRUNE'
        or relicType == 'MAYABUPGRADERUNE' then
        return
    end

    if not IsRelicPlaceholder(relicType) then
        return
    end
    pPlayer:GetTreasury():ChangeGoldBalance(100)
end

--||======================= 量子计算：消费选择机会 ========================||--
function HaikesiConsumeQuantum(iPlayer, param)
    local pPlayer = Players[iPlayer]
    if pPlayer == nil then return end
    local n = tonumber(pPlayer:GetProperty(QUANTUM_PROP_KEY) or 0) or 0
    if n > 0 then
        pPlayer:SetProperty(QUANTUM_PROP_KEY, n - 1)
    end
end

--||======================= 进贡：城邦宗主国效果 ========================||--
local function IsCityStateInGame(civType)
    if civType == nil or civType == '' then return false end
    if PlayerManager == nil or PlayerManager.GetAliveMinors == nil then return false end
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
    if param == nil or param.CivilizationType == nil then return end
    local pPlayer = Players[iPlayer]
    if pPlayer == nil then return end

    local civType = param.CivilizationType
    local civ = GameInfo.Civilizations[civType]
    if civ == nil or civ.StartingCivilizationLevelType ~= 'CIVILIZATION_LEVEL_CITY_STATE' then return end
    if IsCityStateInGame(civType) then return end

    local traitType = ResolveCityStateTrait(civType)
    if traitType == nil then return end

    EnsureCapRegistries()

    -- Bind civType to the first unassigned TRIBUTERUNE slot
    local entries = GetActiveSlotEntries(pPlayer)
    local bound = false
    for i, e in ipairs(entries) do
        if e.relicType == 'TRIBUTERUNE' and (e.meta == nil or e.meta == '') then
            e.meta = civType
            pPlayer:SetProperty(RelicsMetaPropertyPrefix .. i, civType)
            bound = true
            break
        end
    end

    -- 服务端权威校验：非旧档且无待绑定 TRIBUTERUNE 槽位（例如已舍弃待选槽后滞后发包）直接拒绝
    if not bound and not IsLegacyCaplessSave() then
        print("[Haikesi GamePlay] TRIBUTE 拒绝：玩家" .. iPlayer .. " 无待绑定 TRIBUTERUNE 槽位")
        return
    end

    local pt = tonumber(pPlayer:GetProperty(PendingTributeKey) or 0) or 0
    if pt > 0 then
        pPlayer:SetProperty(PendingTributeKey, pt - 1)
    end

    local attached = 0
    local tRegs = (not IsLegacyCaplessSave()) and g_TributeRegMap[traitType] or nil
    if tRegs ~= nil and #tRegs > 0 then
        for _, reg in ipairs(tRegs) do
            if reg.Mode == 'ONE_SHOT' or reg.Mode == 'COUNTER' then
                if GameInfo.Modifiers[reg.ModifierId] ~= nil then
                    pPlayer:AttachModifierByID(reg.ModifierId)
                    attached = attached + 1
                end
            elseif reg.Mode == 'PROP_MARKER' then
                pPlayer:SetProperty('PROPERTY_' .. traitType, 1)
            elseif reg.Mode == 'CAP_GATE' then
                if AttachModifierOnce(pPlayer, reg.GateModifier) then
                    attached = attached + 1
                end
            end
        end
    elseif GameInfo.NW_HAIKESI_TRIBUTE_EFFECTS ~= nil then
        for row in GameInfo.NW_HAIKESI_TRIBUTE_EFFECTS() do
            if row.TraitType == traitType and GameInfo.Modifiers[row.ModifierId] ~= nil then
                pPlayer:AttachModifierByID(row.ModifierId)
                attached = attached + 1
            end
        end
    end

    if pPlayer:GetProperty(TRIBUTE_PROP_PREFIX .. civType) == nil then
        pPlayer:SetProperty(TRIBUTE_PROP_PREFIX .. civType, 1)
    end

    SyncPlayerCapitalGateProperties(iPlayer)
    print(string.format("[Haikesi GamePlay] TRIBUTE 玩家%d 进贡城邦 %s (attached=%d)", iPlayer, civType, attached))
end

--||======================= 每回合：量子计算 + 利滚利 + 首都门控兜底 ========================||--
function Haikesi_OnPlayerTurnStarted(playerID)
    local pPlayer = Players[playerID]
    if pPlayer == nil then return end

    -- 首都地块门控每回合兜底校准（覆盖任意迁都/丢城边界）
    SyncPlayerCapitalGateProperties(playerID)

    local selected = GetSelectedRelicTypesForPlayer(pPlayer)
    if selected == nil then return end

    -- 利滚利(COMPOUNDINTERESTRUNE)：持卡期间每回合获得国库 4% 金币利息，舍弃即停（旧档沿用原 SQL 不重复结算）
    if (not IsLegacyCaplessSave()) and selected['COMPOUNDINTERESTRUNE'] then
        local pTreasury = pPlayer:GetTreasury()
        if pTreasury ~= nil then
            local bal = pTreasury:GetGoldBalance() or 0
            if bal > 0 then
                local interest = math.floor(bal * 0.04)
                if interest > 0 then
                    pTreasury:ChangeGoldBalance(interest)
                end
            end
        end
    end

    -- 量子计算(QUANTUMCOMPUTINGRUNE)：每回合 10% 概率获得一次额外选择机会，舍弃即停
    if selected['QUANTUMCOMPUTINGRUNE'] then
        if Game.GetRandNum(100, 'HaikesiQuantum') < 10 then
            local n = tonumber(pPlayer:GetProperty(QUANTUM_PROP_KEY) or 0) or 0
            pPlayer:SetProperty(QUANTUM_PROP_KEY, n + 1)
        end
    end
end

--||======================= 海克斯传送阵：单位传送（带完整服务端校验） ========================||--
function NW_Haikesi_Teleport(iPlayerID, params)
    if params == nil or Players[iPlayerID] == nil then return end
    local pPlayer = Players[iPlayerID]
    if not HasActiveRelic(pPlayer, 'TELEPORTATIONRUNE') then
        print("[Haikesi GamePlay] NW_Haikesi_Teleport 拒绝：玩家未持有海克斯传送阵")
        return
    end
    local pUnits = pPlayer:GetUnits()
    local pUnit = pUnits ~= nil and pUnits:FindID(params.iUnit) or nil
    local pPlot = params.iPlot ~= nil and Map.GetPlotByIndex(params.iPlot) or nil
    if pUnit == nil or pPlot == nil then return end

    -- 服务端完整校验（防止同时回合联机延迟到达的非法传送或 1UPT 堆叠）
    local unitInfo = GameInfo.Units[pUnit:GetType()]
    if unitInfo == nil or unitInfo.IgnoreMoves == true or unitInfo.IgnoreMoves == 1 then return end
    if (tonumber(pUnit:GetMovesRemaining()) or 0) <= 0 then return end

    local cityCenterInfo = GameInfo.Districts['DISTRICT_CITY_CENTER']
    local cityCenterIdx = cityCenterInfo and cityCenterInfo.Index or -1

    -- 起点必须是己方市中心
    local curPlot = Map.GetPlot(pUnit:GetX(), pUnit:GetY())
    if curPlot == nil or curPlot:GetIndex() == pPlot:GetIndex() then return end
    local curDist = CityManager.GetDistrictAt(curPlot)
    if curDist == nil or curDist:GetOwner() ~= iPlayerID or curDist:GetType() ~= cityCenterIdx then
        return
    end

    -- 终点必须是己方市中心
    local destDist = CityManager.GetDistrictAt(pPlot)
    if destDist == nil or destDist:GetOwner() ~= iPlayerID or destDist:GetType() ~= cityCenterIdx then
        return
    end

    -- 域匹配：海军单位需沿海市中心，陆地/空军单位需非水域
    if unitInfo.Domain == 'DOMAIN_SEA' then
        if not pPlot:IsCoastalLand() then return end
    else
        if pPlot:IsWater() then return end
    end

    -- 1UPT 校验：目标地块不能存在相同 FormationClass 单位
    local formationClass = unitInfo.FormationClass
    local destUnits = Units.GetUnitsInPlot(pPlot)
    if destUnits ~= nil then
        for _, u in ipairs(destUnits) do
            if u ~= nil and u:GetID() ~= pUnit:GetID() then
                local uInfo = GameInfo.Units[u:GetType()]
                if uInfo ~= nil and uInfo.FormationClass == formationClass then
                    return
                end
            end
        end
    end

    UnitManager.PlaceUnit(pUnit, pPlot:GetX(), pPlot:GetY())
    UnitManager.ChangeMovesRemaining(pUnit, -pUnit:GetMovesRemaining())
end

--||======================= INIT ========================||--
local g_Initialized = false
function Initialize()
    if g_Initialized then return end
    g_Initialized = true

    EnsureRelicModifierMap()
    EnsureCapRegistries()

    GameEvents.HaikesiSelectRelic.Add(HaikesiSelectRelic)
    GameEvents.HaikesiSelectAbility.Add(HaikesiSelectAbility)
    GameEvents.NW_Haikesi_Teleport.Add(NW_Haikesi_Teleport)
    GameEvents.HaikesiSelectTribute.Add(Haikesi_SelectTribute)
    GameEvents.PlayerTurnStarted.Add(Haikesi_OnPlayerTurnStarted)
    GameEvents.HaikesiConsumeQuantum.Add(HaikesiConsumeQuantum)

    -- Capital gate sync & event-triggered Lua relics
    Events.CityAddedToMap.Add(OnCityAddedToMap)
    if GameEvents.CityBuilt ~= nil then
        GameEvents.CityBuilt.Add(OnCityBuilt)
    end
    GameEvents.CityConquered.Add(OnCityConquered)
    if Events.CapitalCityChanged ~= nil then
        Events.CapitalCityChanged.Add(OnCapitalCityChanged)
    end
    if Events.CityProjectCompleted ~= nil then
        Events.CityProjectCompleted.Add(OnCityProjectCompleted)
    end
    if Events.DistrictBuildProgressChanged ~= nil then
        Events.DistrictBuildProgressChanged.Add(OnDistrictBuildProgressChanged)
    end
    if Events.UnitGreatPersonCreated ~= nil then
        Events.UnitGreatPersonCreated.Add(OnUnitGreatPersonCreated)
    end

    print("[Haikesi GamePlay] Script 初始化完成（含上限与舍弃门控引擎）")
end

-- 【联机防重载】GameplayScript 必须在脚本加载时立即注册 GameEvents
Initialize()
