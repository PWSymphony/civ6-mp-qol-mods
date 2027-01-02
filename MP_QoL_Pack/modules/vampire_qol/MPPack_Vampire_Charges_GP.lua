-- ===========================================================================
-- MP_QoL_Pack: Vampire Build Charge Recovery (Gameplay Script)
--
-- Empire-shared progress (active once Sanguine Pact Tier 2 / Vampire Castles
-- are unlocked; max 3 build charges per Vampire; castle cap unchanged):
--   1) At least one Vampire stationed on an unpillaged owned/neutral
--      IMPROVEMENT_VAMPIRE_CASTLE at player turn start: +1 shared turn
--      (max +1 per turn empire-wide, cumulative, does not reset on leave).
--      Threshold scales with GameSpeed (Standard = 10 turns).
--   2) A Vampire kills a unit in combat: +1 shared kill (fixed 5 kills).
--   3) When a threshold is reached, every Vampire of that player currently
--      below 3 build charges receives +1 build charge via its own unit-scoped
--      one-shot permanent ability slot (zero cross-unit contamination).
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

local PROP_CASTLE_UNLOCKED         = "PROP_MPPACK_VAMP_CASTLE_UNLOCKED"
local PROP_CASTLE_UNLOCKED_LATCHED = "PROP_MPPACK_VAMP_CASTLE_UNLOCKED_LATCHED"
local PROP_CASTLE_TURNS            = "PROP_MPPACK_VAMP_CASTLE_TURNS"
local PROP_LAST_CASTLE_TURN        = "PROP_MPPACK_VAMP_LAST_CASTLE_TURN"
local PROP_KILLS                   = "PROP_MPPACK_VAMP_KILLS"
local PROP_UNIT_GRANT_SLOT         = "PROP_MPPACK_VAMP_GRANT_SLOT"

local ABILITY_PREFIX               = "ABILITY_MPPACK_VAMP_CHARGE_"
local MAX_ABILITY_SLOTS            = 96

local MAX_VAMPIRE_CHARGES          = 3
local BASE_CASTLE_TURNS            = 10
local REQUIRED_KILLS               = 5

local CASTLE_UNLOCK_PROMO_INDICES  = {}

local function BuildCastleUnlockPromotions()
    CASTLE_UNLOCK_PROMO_INDICES = {}
    local seen = {}
    local function AddPromoByType(promoType)
        if promoType == nil or seen[promoType] then return end
        local row = GameInfo and GameInfo.GovernorPromotions and GameInfo.GovernorPromotions[promoType] or nil
        if row ~= nil and row.Index ~= nil then
            seen[promoType] = true
            CASTLE_UNLOCK_PROMO_INDICES[#CASTLE_UNLOCK_PROMO_INDICES + 1] = row.Index
        end
    end

    AddPromoByType("GOVERNOR_PROMOTION_SANGUINE_PACT_2")

    if GameInfo and GameInfo.ModifierArguments and GameInfo.GovernorPromotionModifiers then
        local directMods = {}
        for row in GameInfo.ModifierArguments() do
            if row.Value == "IMPROVEMENT_VAMPIRE_CASTLE" and row.ModifierId ~= nil then
                directMods[row.ModifierId] = true
            end
        end
        local parentMods = {}
        for row in GameInfo.ModifierArguments() do
            if row.Name == "ModifierId" and row.Value ~= nil and directMods[row.Value] and row.ModifierId ~= nil then
                parentMods[row.ModifierId] = true
            end
        end
        for row in GameInfo.GovernorPromotionModifiers() do
            if row.ModifierId ~= nil and (directMods[row.ModifierId] or parentMods[row.ModifierId]) then
                AddPromoByType(row.GovernorPromotionType)
            end
        end
    end
end

local function HasCastleUnlockPromotion(pPlayer)
    if pPlayer == nil or pPlayer.GetGovernors == nil or #CASTLE_UNLOCK_PROMO_INDICES == 0 then
        return false
    end
    local okGovs, pGovs = pcall(function() return pPlayer:GetGovernors() end)
    if not okGovs or pGovs == nil or pGovs.GetGovernorList == nil then
        return false
    end
    local okList, hasGovs, govList = pcall(function() return pGovs:GetGovernorList() end)
    if not okList or not hasGovs or govList == nil then
        return false
    end
    for _, pGov in ipairs(govList) do
        if pGov ~= nil and pGov.HasPromotion ~= nil then
            for _, promoIndex in ipairs(CASTLE_UNLOCK_PROMO_INDICES) do
                if pGov:HasPromotion(promoIndex) then
                    return true
                end
            end
        end
    end
    return false
end

local function IsValidOwnOrNeutralCastlePlot(pPlot, playerID)
    if pPlot == nil then return false end
    if pPlot:GetImprovementType() ~= CASTLE_IMP_INDEX then return false end
    if pPlot:IsImprovementPillaged() then return false end
    local plotOwner = pPlot:GetOwner()
    if plotOwner == playerID then
        return true
    end
    if plotOwner == -1 then
        if pPlot.GetImprovementOwner ~= nil then
            local impOwner = pPlot:GetImprovementOwner()
            return impOwner == playerID or impOwner == -1
        end
        return true
    end
    return false
end

local function GetRequiredCastleTurns()
    local speedType = GameConfiguration and GameConfiguration.GetGameSpeedType and GameConfiguration.GetGameSpeedType() or nil
    local speedInfo = (speedType ~= nil and GameInfo and GameInfo.GameSpeeds) and GameInfo.GameSpeeds[speedType] or nil
    local mult = (speedInfo ~= nil and tonumber(speedInfo.CostMultiplier)) or 100
    return math.max(1, math.floor(BASE_CASTLE_TURNS * mult / 100 + 0.5))
end

-- Gameplay-context Unit exposes GetType(); GetUnitType() is nil here (UI-only).
local function GetUnitTypeIndex(pUnit)
    if pUnit == nil then return nil end
    if pUnit.GetType ~= nil then return pUnit:GetType() end
    if pUnit.GetUnitType ~= nil then return pUnit:GetUnitType() end
    return nil
end

local function GetSortedVampires(pPlayer)
    local result = {}
    if pPlayer == nil then return result end
    local pUnits = pPlayer:GetUnits()
    if pUnits == nil then return result end
    for _, pUnit in pUnits:Members() do
        if pUnit ~= nil and GetUnitTypeIndex(pUnit) == VAMPIRE_UNIT_INDEX then
            result[#result + 1] = pUnit
        end
    end
    table.sort(result, function(a, b)
        return a:GetID() < b:GetID()
    end)
    return result
end

-- Recovery activates only once the player has unlocked Sanguine Pact Tier 2
-- (Vampire Castles). Multi-source deterministic check + persistent latch so
-- spending all charges down to 0 never reverts the unlocked state.
local function HasUnlockedVampireCastles(pPlayer, vampires)
    if pPlayer == nil then return false end
    if (tonumber(pPlayer:GetProperty(PROP_CASTLE_UNLOCKED_LATCHED)) or 0) > 0 then
        return true
    end

    local unlocked = false
    if (tonumber(pPlayer:GetProperty(PROP_CASTLE_UNLOCKED)) or 0) > 0 then
        unlocked = true
    elseif HasCastleUnlockPromotion(pPlayer) then
        unlocked = true
    elseif vampires ~= nil then
        local playerID = pPlayer:GetID()
        for _, pUnit in ipairs(vampires) do
            if (tonumber(pUnit:GetBuildCharges()) or 0) > 0 then
                unlocked = true
                break
            end
            local pPlot = Map.GetPlot(pUnit:GetX(), pUnit:GetY())
            if IsValidOwnOrNeutralCastlePlot(pPlot, playerID) then
                unlocked = true
                break
            end
        end
    end

    if unlocked then
        pPlayer:SetProperty(PROP_CASTLE_UNLOCKED_LATCHED, 1)
    end
    return unlocked
end

local function FormatSlotAbility(slotIndex)
    return ABILITY_PREFIX .. string.format("%02d", slotIndex)
end

local function GrantOneChargeToUnit(pUnit)
    local pAbility = pUnit:GetAbility()
    if pAbility == nil then return false end

    local nextSlot = (tonumber(pUnit:GetProperty(PROP_UNIT_GRANT_SLOT)) or 0) + 1
    if nextSlot > MAX_ABILITY_SLOTS then
        print("[MPPack VampireCharges] Info: Unit " .. tostring(pUnit:GetID()) .. " reached max " .. tostring(MAX_ABILITY_SLOTS) .. " recovery grants.")
        return false
    end

    local chargesBefore = tonumber(pUnit:GetBuildCharges()) or 0
    local abilityType = FormatSlotAbility(nextSlot)
    local curCount = pAbility:GetAbilityCount(abilityType) or 0
    if curCount > 0 then
        pAbility:ChangeAbilityCount(abilityType, -curCount)
    end
    pAbility:ChangeAbilityCount(abilityType, 1)

    local chargesAfter = tonumber(pUnit:GetBuildCharges()) or 0
    if chargesAfter > chargesBefore then
        pUnit:SetProperty(PROP_UNIT_GRANT_SLOT, nextSlot)
        return true
    end

    -- Grant did not take effect: revert cleanly without advancing slot or consuming progress.
    local postCount = pAbility:GetAbilityCount(abilityType) or 0
    if postCount > 0 then
        pAbility:ChangeAbilityCount(abilityType, -postCount)
    end
    print("[MPPack VampireCharges] Warning: +1 build charge modifier did not increment charges (before=" .. tostring(chargesBefore) .. ", after=" .. tostring(chargesAfter) .. ").")
    return false
end

local function GrantOneChargeToEligibleVampires(pPlayer, vampires)
    vampires = vampires or GetSortedVampires(pPlayer)
    if #vampires == 0 then return false end

    local grantedAny = false
    for _, pUnit in ipairs(vampires) do
        local charges = tonumber(pUnit:GetBuildCharges()) or 0
        if charges < MAX_VAMPIRE_CHARGES then
            if GrantOneChargeToUnit(pUnit) then
                grantedAny = true
            end
        end
    end
    return grantedAny
end

local function OnPlayerTurnStarted(playerID)
    if playerID == nil or playerID < 0 then return end
    local pPlayer = Players[playerID]
    if pPlayer == nil or not pPlayer:IsAlive() then return end

    local vampires = GetSortedVampires(pPlayer)
    if #vampires == 0 then return end
    if not HasUnlockedVampireCastles(pPlayer, vampires) then return end

    -- Same-turn idempotency guard (prevents double-count on dynamic turn switches / reload)
    local curGameTurn = (Game.GetCurrentGameTurn ~= nil) and Game.GetCurrentGameTurn() or -1
    if curGameTurn >= 0 and (tonumber(pPlayer:GetProperty(PROP_LAST_CASTLE_TURN)) or -1) == curGameTurn then
        return
    end

    local hasEligible = false
    local hasVampireInCastle = false

    for _, pUnit in ipairs(vampires) do
        local charges = tonumber(pUnit:GetBuildCharges()) or 0
        if charges < MAX_VAMPIRE_CHARGES then
            hasEligible = true
        end
        if not hasVampireInCastle then
            local pPlot = Map.GetPlot(pUnit:GetX(), pUnit:GetY())
            if IsValidOwnOrNeutralCastlePlot(pPlot, playerID) then
                hasVampireInCastle = true
            end
        end
    end

    if not hasEligible or not hasVampireInCastle then
        return
    end

    if curGameTurn >= 0 then
        pPlayer:SetProperty(PROP_LAST_CASTLE_TURN, curGameTurn)
    end

    local reqTurns = GetRequiredCastleTurns()
    local curTurns = (tonumber(pPlayer:GetProperty(PROP_CASTLE_TURNS)) or 0) + 1
    if curTurns >= reqTurns then
        if GrantOneChargeToEligibleVampires(pPlayer, vampires) then
            pPlayer:SetProperty(PROP_CASTLE_TURNS, math.max(0, curTurns - reqTurns))
        else
            pPlayer:SetProperty(PROP_CASTLE_TURNS, math.min(curTurns, reqTurns))
        end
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
    if pKillerUnit == nil or GetUnitTypeIndex(pKillerUnit) ~= VAMPIRE_UNIT_INDEX then
        return
    end

    local vampires = GetSortedVampires(pKillerPlayer)
    if not HasUnlockedVampireCastles(pKillerPlayer, vampires) then
        return
    end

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
        if GrantOneChargeToEligibleVampires(pKillerPlayer, vampires) then
            pKillerPlayer:SetProperty(PROP_KILLS, math.max(0, curKills - REQUIRED_KILLS))
        else
            pKillerPlayer:SetProperty(PROP_KILLS, math.min(curKills, REQUIRED_KILLS))
        end
    else
        pKillerPlayer:SetProperty(PROP_KILLS, curKills)
    end
end

local g_Initialized = false
local function Initialize()
    if g_Initialized then return end
    g_Initialized = true
    BuildCastleUnlockPromotions()
    GameEvents.PlayerTurnStarted.Add(OnPlayerTurnStarted)
    Events.UnitKilledInCombat.Add(OnUnitKilledInCombat)
end

-- Register immediately at GameplayScript load time for MP lockstep safety.
Initialize()
