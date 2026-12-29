-- ===========================================================================
-- MP_QoL_Pack: Vampire Build Charge Recovery (Gameplay Script)
--
-- Empire-shared progress (max 3 build charges per Vampire; castle cap unchanged):
--   1) At least one Vampire stationed on an unpillaged owned/neutral
--      IMPROVEMENT_VAMPIRE_CASTLE at player turn start: +1 shared turn
--      (max +1 per turn empire-wide, cumulative, does not reset on leave).
--      Threshold scales with GameSpeed (Standard = 10 turns).
--   2) A Vampire kills a unit in combat: +1 shared kill (fixed 5 kills).
--   3) When a threshold is reached, every Vampire of that player currently
--      below 3 build charges receives +1 build charge deterministically.
--   4) When all Vampires are already at >= 3 charges, progress pauses
--      without losing accumulated turns/kills.
--
-- MP Lockstep Safety:
--   - Zero Game.GetLocalPlayer() calls.
--   - Deterministic unitID-sorted traversal before any state mutation.
--   - Registered immediately on script load (never deferred to LoadScreenClose).
-- ===========================================================================

local VAMPIRE_UNIT_INFO = GameInfo and GameInfo.Units and GameInfo.Units["UNIT_VAMPIRE"] or nil
local CASTLE_IMP_INFO   = GameInfo and GameInfo.Improvements and GameInfo.Improvements["IMPROVEMENT_VAMPIRE_CASTLE"] or nil

-- No-op cleanly when Secret Societies mode / Ethiopia DLC is not active.
if VAMPIRE_UNIT_INFO == nil or CASTLE_IMP_INFO == nil then
    return
end

local VAMPIRE_UNIT_INDEX    = VAMPIRE_UNIT_INFO.Index
local CASTLE_IMP_INDEX      = CASTLE_IMP_INFO.Index

local PROP_CASTLE_TURNS     = "PROP_MPPACK_VAMP_CASTLE_TURNS"
local PROP_KILLS            = "PROP_MPPACK_VAMP_KILLS"

local ABILITY_TARGET        = "ABILITY_MPPACK_VAMPIRE_CHARGE_TARGET"
local MODIFIER_GRANT_CHARGE = "MODIFIER_MPPACK_VAMPIRE_GRANT_CHARGE"

local MAX_VAMPIRE_CHARGES   = 3
local BASE_CASTLE_TURNS     = 10
local REQUIRED_KILLS        = 5

local function GetRequiredCastleTurns()
    local speedType = GameConfiguration and GameConfiguration.GetGameSpeedType and GameConfiguration.GetGameSpeedType() or nil
    local speedInfo = (speedType ~= nil and GameInfo and GameInfo.GameSpeeds) and GameInfo.GameSpeeds[speedType] or nil
    local mult = (speedInfo ~= nil and tonumber(speedInfo.CostMultiplier)) or 100
    return math.max(1, math.floor(BASE_CASTLE_TURNS * mult / 100 + 0.5))
end

local function GetSortedVampires(pPlayer)
    local result = {}
    if pPlayer == nil then return result end
    local pUnits = pPlayer:GetUnits()
    if pUnits == nil then return result end
    for _, pUnit in pUnits:Members() do
        if pUnit ~= nil and pUnit:GetUnitType() == VAMPIRE_UNIT_INDEX then
            result[#result + 1] = pUnit
        end
    end
    table.sort(result, function(a, b)
        return a:GetID() < b:GetID()
    end)
    return result
end

local function ClearTargetAbility(vampires)
    for _, pUnit in ipairs(vampires) do
        local pAbility = pUnit:GetAbility()
        if pAbility ~= nil then
            local cnt = pAbility:GetAbilityCount(ABILITY_TARGET)
            if cnt ~= nil and cnt > 0 then
                pAbility:ChangeAbilityCount(ABILITY_TARGET, -cnt)
            end
        end
    end
end

local function GrantOneChargeToEligibleVampires(pPlayer)
    local vampires = GetSortedVampires(pPlayer)
    if #vampires == 0 then return false end

    -- Clear any stray marker first for strict idempotency.
    ClearTargetAbility(vampires)

    local eligible = {}
    for _, pUnit in ipairs(vampires) do
        local charges = tonumber(pUnit:GetBuildCharges()) or 0
        if charges < MAX_VAMPIRE_CHARGES then
            eligible[#eligible + 1] = pUnit
        end
    end

    if #eligible == 0 then
        return false
    end

    for _, pUnit in ipairs(eligible) do
        local pAbility = pUnit:GetAbility()
        if pAbility ~= nil then
            pAbility:ChangeAbilityCount(ABILITY_TARGET, 1)
        end
    end

    pPlayer:AttachModifierByID(MODIFIER_GRANT_CHARGE)

    ClearTargetAbility(eligible)
    return true
end

local function OnPlayerTurnStarted(playerID)
    if playerID == nil or playerID < 0 then return end
    local pPlayer = Players[playerID]
    if pPlayer == nil or not pPlayer:IsAlive() then return end

    local vampires = GetSortedVampires(pPlayer)
    if #vampires == 0 then return end

    local hasEligible = false
    local hasVampireInCastle = false

    for _, pUnit in ipairs(vampires) do
        local charges = tonumber(pUnit:GetBuildCharges()) or 0
        if charges < MAX_VAMPIRE_CHARGES then
            hasEligible = true
        end
        if not hasVampireInCastle then
            local pPlot = Map.GetPlot(pUnit:GetX(), pUnit:GetY())
            if pPlot ~= nil
                and pPlot:GetImprovementType() == CASTLE_IMP_INDEX
                and not pPlot:IsImprovementPillaged()
            then
                local plotOwner = pPlot:GetOwner()
                if plotOwner == playerID or plotOwner == -1 then
                    hasVampireInCastle = true
                end
            end
        end
    end

    if not hasEligible or not hasVampireInCastle then
        return
    end

    local reqTurns = GetRequiredCastleTurns()
    local curTurns = (tonumber(pPlayer:GetProperty(PROP_CASTLE_TURNS)) or 0) + 1
    if curTurns >= reqTurns then
        pPlayer:SetProperty(PROP_CASTLE_TURNS, curTurns - reqTurns)
        GrantOneChargeToEligibleVampires(pPlayer)
    else
        pPlayer:SetProperty(PROP_CASTLE_TURNS, curTurns)
    end
end

local function OnUnitKilledInCombat(killedPlayerID, killedUnitID, killerPlayerID, killerUnitID)
    if killerPlayerID == nil or killerUnitID == nil or killerPlayerID < 0 then return end
    local pKillerPlayer = Players[killerPlayerID]
    if pKillerPlayer == nil or not pKillerPlayer:IsAlive() then return end

    local pUnits = pKillerPlayer:GetUnits()
    local pKillerUnit = (pUnits ~= nil) and pUnits:FindID(killerUnitID) or nil
    if pKillerUnit == nil or pKillerUnit:GetUnitType() ~= VAMPIRE_UNIT_INDEX then
        return
    end

    local vampires = GetSortedVampires(pKillerPlayer)
    local hasEligible = false
    for _, pUnit in ipairs(vampires) do
        if (tonumber(pUnit:GetBuildCharges()) or 0) < MAX_VAMPIRE_CHARGES then
            hasEligible = true
            break
        end
    end
    if not hasEligible then
        return
    end

    local curKills = (tonumber(pKillerPlayer:GetProperty(PROP_KILLS)) or 0) + 1
    if curKills >= REQUIRED_KILLS then
        pKillerPlayer:SetProperty(PROP_KILLS, curKills - REQUIRED_KILLS)
        GrantOneChargeToEligibleVampires(pKillerPlayer)
    else
        pKillerPlayer:SetProperty(PROP_KILLS, curKills)
    end
end

local g_Initialized = false
local function Initialize()
    if g_Initialized then return end
    g_Initialized = true
    GameEvents.PlayerTurnStarted.Add(OnPlayerTurnStarted)
    Events.UnitKilledInCombat.Add(OnUnitKilledInCombat)
end

-- Register immediately at GameplayScript load time for MP lockstep safety.
Initialize()
