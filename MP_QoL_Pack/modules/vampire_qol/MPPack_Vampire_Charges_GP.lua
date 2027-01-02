-- ===========================================================================
-- MP_QoL_Pack: Vampire Build Charge Recovery & Hard Castle Cap (Gameplay)
--
-- Empire-shared progress (active once Sanguine Pact Tier 2 / Vampire Castles
-- are unlocked; max 3 build charges per Vampire; vanilla castle cap 2/3/4
-- strictly hard-enforced via reversible ABILITY_MPPACK_VAMP_CASTLE_CAP_LOCK):
--   1) At least one Vampire stationed on an unpillaged owned/neutral
--      IMPROVEMENT_VAMPIRE_CASTLE at player turn start: +1 shared turn
--      (max +1 per turn empire-wide, cumulative, does not reset on leave).
--      Threshold scales with GameSpeed (Standard = 10 turns).
--   2) A Vampire kills a unit in combat: +1 shared kill (fixed 5 kills).
--   3) When a threshold is reached, every Vampire of that player currently
--      below effectiveChargeCap = min(3, max(0, castleCap - ownedCastles))
--      receives +1 build charge via its own unit-scoped one-shot permanent
--      ability slot (zero cross-unit contamination).
--   4) Once ownedCastles >= castleCap, ABILITY_MPPACK_VAMP_CASTLE_CAP_LOCK
--      immediately locks all Vampires to 0 build charges so total castles can
--      never exceed the vanilla 2/3/4 tier cap. Removing a castle or promoting
--      to a higher Sanguine Pact tier immediately unlocks charges again.
--   5) When all Vampires are already at >= effectiveChargeCap (or castle cap
--      is reached), progress pauses without losing accumulated turns/kills.
--
-- MP Lockstep Safety:
--   - Zero Game.GetLocalPlayer() calls.
--   - Deterministic unitID-sorted and playerID-sorted traversal before any
--     state mutation.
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
local PROP_CASTLE_CAP              = "PROP_MPPACK_VAMP_CASTLE_CAP"
local PROP_CASTLE_CAP_LATCHED      = "PROP_MPPACK_VAMP_CASTLE_CAP_LATCHED"
local PROP_CASTLE_OWNED            = "PROP_MPPACK_VAMP_CASTLE_OWNED"
local PROP_CASTLE_TURNS            = "PROP_MPPACK_VAMP_CASTLE_TURNS"
local PROP_LAST_CASTLE_TURN        = "PROP_MPPACK_VAMP_LAST_CASTLE_TURN"
local PROP_KILLS                   = "PROP_MPPACK_VAMP_KILLS"
local PROP_UNIT_GRANT_SLOT         = "PROP_MPPACK_VAMP_GRANT_SLOT"

local ABILITY_PREFIX               = "ABILITY_MPPACK_VAMP_CHARGE_"
local ABILITY_CASTLE_CAP_LOCK      = "ABILITY_MPPACK_VAMP_CASTLE_CAP_LOCK"
local MAX_ABILITY_SLOTS            = 96

local MAX_VAMPIRE_CHARGES          = 3
local BASE_CASTLE_TURNS            = 10
local REQUIRED_KILLS               = 5

local function IsPlayerOwnedCastlePlot(pPlot, playerID)
    if pPlot == nil or playerID == nil or playerID < 0 then return false end
    if pPlot:GetImprovementType() ~= CASTLE_IMP_INDEX then return false end
    local impOwner = (pPlot.GetImprovementOwner ~= nil) and pPlot:GetImprovementOwner() or -1
    if impOwner == playerID then
        return true
    end
    if impOwner == -1 and pPlot:GetOwner() == playerID then
        return true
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

local function CountPlayerVampireCastles(playerID)
    if playerID == nil or playerID < 0 or Map == nil or Map.GetPlotCount == nil then
        return 0
    end
    local count = 0
    local plotCount = Map.GetPlotCount()
    for i = 0, plotCount - 1 do
        local pPlot = Map.GetPlotByIndex(i)
        if IsPlayerOwnedCastlePlot(pPlot, playerID) then
            count = count + 1
        end
    end
    return count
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
-- (Vampire Castles). Deterministic property check + persistent latch so
-- spending all charges down to 0 never reverts the unlocked state.
local function HasUnlockedVampireCastles(pPlayer, vampires, ownedCastles)
    if pPlayer == nil then return false end
    if (tonumber(pPlayer:GetProperty(PROP_CASTLE_UNLOCKED_LATCHED)) or 0) > 0 then
        return true
    end

    local unlocked = false
    if (tonumber(pPlayer:GetProperty(PROP_CASTLE_UNLOCKED)) or 0) > 0 then
        unlocked = true
    elseif (tonumber(pPlayer:GetProperty(PROP_CASTLE_CAP)) or 0) > 0 then
        unlocked = true
    elseif (ownedCastles or 0) > 0 then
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

local function GetVampireCastleCap(pPlayer, vampires, ownedCastles)
    if pPlayer == nil then return 0 end
    local capProp = math.floor(tonumber(pPlayer:GetProperty(PROP_CASTLE_CAP)) or 0)
    local latched = math.floor(tonumber(pPlayer:GetProperty(PROP_CASTLE_CAP_LATCHED)) or 0)
    if capProp > 0 then
        local best = math.max(capProp, latched)
        if best > latched then
            pPlayer:SetProperty(PROP_CASTLE_CAP_LATCHED, best)
        end
        return best
    end
    -- Legacy mid-game save fallback if PROP_CASTLE_CAP was not yet attached when Tier 2+ was taken:
    -- infer from current owned castles + max vanilla charges (minimum 2 once unlocked) and latch
    -- monotonically so demolishing a castle at Tier 3/4 while locked never lowers the cap.
    if HasUnlockedVampireCastles(pPlayer, vampires, ownedCastles) then
        local maxCharges = 0
        if vampires ~= nil then
            for _, pUnit in ipairs(vampires) do
                local c = math.max(0, math.floor(tonumber(pUnit:GetBuildCharges()) or 0))
                if c > maxCharges then
                    maxCharges = c
                end
            end
        end
        local inferred = math.max(2, math.min(4, (ownedCastles or 0) + maxCharges))
        local best = math.max(latched, inferred)
        if best > latched then
            pPlayer:SetProperty(PROP_CASTLE_CAP_LATCHED, best)
        end
        return best
    end
    return latched
end

local function SetUnitCastleCapLock(pUnit, locked)
    if pUnit == nil or pUnit.GetAbility == nil then return end
    local pAbility = pUnit:GetAbility()
    if pAbility == nil then return end
    local curCount = pAbility:GetAbilityCount(ABILITY_CASTLE_CAP_LOCK) or 0
    if locked then
        if curCount == 0 then
            pAbility:ChangeAbilityCount(ABILITY_CASTLE_CAP_LOCK, 1)
        elseif curCount > 1 then
            pAbility:ChangeAbilityCount(ABILITY_CASTLE_CAP_LOCK, -(curCount - 1))
        end
    else
        if curCount > 0 then
            pAbility:ChangeAbilityCount(ABILITY_CASTLE_CAP_LOCK, -curCount)
        end
    end
end

-- Synchronizes owned castle count and hard-enforces the vanilla 2/3/4 castle cap
-- by toggling the reversible ABILITY_MPPACK_VAMP_CASTLE_CAP_LOCK on all player Vampires.
-- Returns: unlocked, castleCap, ownedCastles, effectiveChargeCap
local function SyncPlayerCastleCapState(pPlayer, vampires)
    if pPlayer == nil then
        return false, 0, 0, 0
    end
    vampires = vampires or GetSortedVampires(pPlayer)
    local playerID = pPlayer:GetID()
    local ownedCastles = CountPlayerVampireCastles(playerID)
    if (tonumber(pPlayer:GetProperty(PROP_CASTLE_OWNED)) or -1) ~= ownedCastles then
        pPlayer:SetProperty(PROP_CASTLE_OWNED, ownedCastles)
    end

    local unlocked = HasUnlockedVampireCastles(pPlayer, vampires, ownedCastles)
    local castleCap = GetVampireCastleCap(pPlayer, vampires, ownedCastles)
    local atCap = unlocked and castleCap > 0 and ownedCastles >= castleCap

    for _, pUnit in ipairs(vampires) do
        SetUnitCastleCapLock(pUnit, atCap)
    end

    local remainingSlots = (unlocked and castleCap > 0) and math.max(0, castleCap - ownedCastles) or 0
    local effectiveChargeCap = math.min(MAX_VAMPIRE_CHARGES, remainingSlots)
    return unlocked, castleCap, ownedCastles, effectiveChargeCap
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

local function GrantOneChargeToEligibleVampires(pPlayer, vampires, effectiveChargeCap)
    vampires = vampires or GetSortedVampires(pPlayer)
    if #vampires == 0 or (effectiveChargeCap or 0) <= 0 then return false end

    local grantedAny = false
    for _, pUnit in ipairs(vampires) do
        local charges = tonumber(pUnit:GetBuildCharges()) or 0
        if charges < effectiveChargeCap then
            if GrantOneChargeToUnit(pUnit) then
                grantedAny = true
            end
        end
    end
    return grantedAny
end

local function SyncAllVampirePlayersDeterministic()
    if PlayerManager == nil or PlayerManager.GetAliveMajorIDs == nil then return end
    local ids = PlayerManager.GetAliveMajorIDs()
    if ids == nil then return end
    local sorted = {}
    for _, pid in ipairs(ids) do
        sorted[#sorted + 1] = pid
    end
    table.sort(sorted)
    for _, pid in ipairs(sorted) do
        local pPlayer = Players[pid]
        if pPlayer ~= nil and pPlayer:IsAlive() then
            local vampires = GetSortedVampires(pPlayer)
            if #vampires > 0 then
                SyncPlayerCastleCapState(pPlayer, vampires)
            end
        end
    end
end

local function OnPlayerTurnStarted(playerID)
    if playerID == nil or playerID < 0 then return end
    local pPlayer = Players[playerID]
    if pPlayer == nil or not pPlayer:IsAlive() then return end

    local vampires = GetSortedVampires(pPlayer)
    if #vampires == 0 then return end

    local unlocked, _, _, effectiveChargeCap = SyncPlayerCastleCapState(pPlayer, vampires)
    if not unlocked or effectiveChargeCap <= 0 then return end

    -- Same-turn idempotency guard (prevents double-count on dynamic turn switches / reload)
    local curGameTurn = (Game.GetCurrentGameTurn ~= nil) and Game.GetCurrentGameTurn() or -1
    if curGameTurn >= 0 and (tonumber(pPlayer:GetProperty(PROP_LAST_CASTLE_TURN)) or -1) == curGameTurn then
        return
    end

    local hasEligible = false
    local hasVampireInCastle = false

    for _, pUnit in ipairs(vampires) do
        local charges = tonumber(pUnit:GetBuildCharges()) or 0
        if charges < effectiveChargeCap then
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
        if GrantOneChargeToEligibleVampires(pPlayer, vampires, effectiveChargeCap) then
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
    local unlocked, _, _, effectiveChargeCap = SyncPlayerCastleCapState(pKillerPlayer, vampires)
    if not unlocked or effectiveChargeCap <= 0 then
        return
    end

    local hasEligible = false
    for _, pUnit in ipairs(vampires) do
        if (tonumber(pUnit:GetBuildCharges()) or 0) < effectiveChargeCap then
            hasEligible = true
            break
        end
    end
    if not hasEligible then
        return
    end

    local curKills = (tonumber(pKillerPlayer:GetProperty(PROP_KILLS)) or 0) + 1
    if curKills >= REQUIRED_KILLS then
        if GrantOneChargeToEligibleVampires(pKillerPlayer, vampires, effectiveChargeCap) then
            pKillerPlayer:SetProperty(PROP_KILLS, math.max(0, curKills - REQUIRED_KILLS))
        else
            pKillerPlayer:SetProperty(PROP_KILLS, math.min(curKills, REQUIRED_KILLS))
        end
    else
        pKillerPlayer:SetProperty(PROP_KILLS, curKills)
    end
end

local function OnImprovementAddedToMap(locX, locY, eImprovementType, eOwner)
    if eImprovementType ~= CASTLE_IMP_INDEX then return end
    local targetOwner = eOwner
    local pPlot = Map.GetPlot(locX, locY)
    if pPlot ~= nil and pPlot.GetImprovementOwner ~= nil then
        local impOwner = pPlot:GetImprovementOwner()
        if impOwner ~= nil and impOwner >= 0 then
            targetOwner = impOwner
        end
    end
    if targetOwner ~= nil and targetOwner >= 0 then
        local pPlayer = Players[targetOwner]
        if pPlayer ~= nil and pPlayer:IsAlive() then
            SyncPlayerCastleCapState(pPlayer)
        end
    else
        SyncAllVampirePlayersDeterministic()
    end
end

local function OnImprovementRemovedFromMap(locX, locY, eOwner)
    if eOwner ~= nil and eOwner >= 0 then
        local pPlayer = Players[eOwner]
        if pPlayer ~= nil and pPlayer:IsAlive() then
            local vampires = GetSortedVampires(pPlayer)
            if #vampires > 0 then
                SyncPlayerCastleCapState(pPlayer, vampires)
            end
        end
    else
        -- Castle removed on neutral territory: resync any major player with Vampires
        SyncAllVampirePlayersDeterministic()
    end
end

local function OnUnitAddedToMap(playerID, unitID)
    if playerID == nil or playerID < 0 or unitID == nil then return end
    local pPlayer = Players[playerID]
    if pPlayer == nil or not pPlayer:IsAlive() then return end
    local pUnits = pPlayer:GetUnits()
    local pUnit = (pUnits ~= nil) and pUnits:FindID(unitID) or nil
    if pUnit ~= nil and GetUnitTypeIndex(pUnit) == VAMPIRE_UNIT_INDEX then
        SyncPlayerCastleCapState(pPlayer)
    end
end

local function OnGovernorPromoted(playerID)
    if playerID == nil or playerID < 0 then return end
    local pPlayer = Players[playerID]
    if pPlayer == nil or not pPlayer:IsAlive() then return end
    local vampires = GetSortedVampires(pPlayer)
    if #vampires > 0 then
        SyncPlayerCastleCapState(pPlayer, vampires)
    end
end

local g_Initialized = false
local function Initialize()
    if g_Initialized then return end
    g_Initialized = true
    GameEvents.PlayerTurnStarted.Add(OnPlayerTurnStarted)
    Events.UnitKilledInCombat.Add(OnUnitKilledInCombat)
    if Events.ImprovementAddedToMap ~= nil then
        Events.ImprovementAddedToMap.Add(OnImprovementAddedToMap)
    end
    if Events.ImprovementRemovedFromMap ~= nil then
        Events.ImprovementRemovedFromMap.Add(OnImprovementRemovedFromMap)
    end
    if Events.UnitAddedToMap ~= nil then
        Events.UnitAddedToMap.Add(OnUnitAddedToMap)
    end
    if Events.GovernorPromoted ~= nil then
        Events.GovernorPromoted.Add(OnGovernorPromoted)
    end
end

-- Register immediately at GameplayScript load time for MP lockstep safety.
Initialize()
