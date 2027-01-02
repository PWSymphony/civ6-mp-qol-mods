-- ===========================================================================
-- MP_QoL_Pack: Safe Civilian Capture (Gameplay Script — Always ON)
--
-- Problem solved:
--   In vanilla Civilization VI, when a military unit stacked/linked with
--   another unit (civilian escort or support unit formation) moves onto /
--   attacks an enemy or barbarian Builder or Settler, the 1UPT/formation
--   collision destroys (kills) the target Builder/Settler instead of
--   capturing it.
--
-- Empirical engine behavior (verified via Phase 0 live Civ VI probe):
--   1. Events.UnitRemovedFromMap(victimPlayer, victimUnit) fires FIRST,
--      with killer + partner ALREADY positioned on the victim's plot.
--   2. Events.UnitKilledInCombat(victimPlayer, victimUnit, killerPlayer,
--      killerUnit) fires IMMEDIATELY AFTER (Events.UnitCaptured does NOT fire).
--   3. Normal deletions, founding cities, builder charge exhaustion, Circle
--      of Death, and natural disasters do NOT fire UnitKilledInCombat; ranged/
--      air/city attacks do NOT place killer onto (victim.x, victim.y).
--
-- Architecture (100% deterministic MP lockstep safe):
--   - Immediate Initialize() at script load (never deferred to LoadScreenClose).
--   - Zero Game.GetLocalPlayer(), zero Game.GetRandNum(), zero pairs() in
--     state mutations (strict 0..63 player loops and fixed 0..5 hex BFS).
--   - Only applies to UNIT_BUILDER and UNIT_SETTLER (plus UnitReplaces).
--   - Rescued unit is spawned for killerPlayer on the nearest deterministic
--     valid adjacent hex (land preferred, water only if embarkation unlocked,
--     BFS rings 1..5 -> fallback nearest friendly city, with InitUnit retry
--     fallback), moves zeroed, and Builder remaining charges bidirectionally
--     calibrated via binary-weighted unit-scoped abilities (clamped >= 1).
-- ===========================================================================

local TARGET_UNIT_TYPES = {}           -- [unitTypeName] = true
local BUILDER_UNIT_TYPES = {}          -- [unitTypeName] = true
local DEFENSIBLE_DISTRICT_INDICES = {} -- [districtIndex] = true
local CIV_HAS_MAORI_MANA = {}          -- [civTypeName] = true
local CIV_HAS_EARLY_OCEAN = {}         -- [civTypeName] = true

local FEATURE_ICE_INDEX = -1
local TERRAIN_OCEAN_INDEX = -1
local IMPROVEMENT_BARB_CAMP_INDEX = -1
local TECH_SHIPBUILDING_INDEX = -1

local g_Snap = {}              -- [playerID][unitID] = { unitType, isBuilder, x, y, charges }
local g_RecentlyRemoved = {}   -- [playerID][unitID] = { snap = ..., turn = ... }
local g_CapturedKeys = {}      -- ["oldOwner:uid"] = turn
local g_IsRescuing = false
local g_Initialized = false

local POS_WEIGHTS = {
    { bit = 16, ability = "ABILITY_MPPACK_SAFECAP_CHG_P16" },
    { bit = 8,  ability = "ABILITY_MPPACK_SAFECAP_CHG_P8"  },
    { bit = 4,  ability = "ABILITY_MPPACK_SAFECAP_CHG_P4"  },
    { bit = 2,  ability = "ABILITY_MPPACK_SAFECAP_CHG_P2"  },
    { bit = 1,  ability = "ABILITY_MPPACK_SAFECAP_CHG_P1"  },
}

local NEG_WEIGHTS = {
    { bit = 16, ability = "ABILITY_MPPACK_SAFECAP_CHG_M16" },
    { bit = 8,  ability = "ABILITY_MPPACK_SAFECAP_CHG_M8"  },
    { bit = 4,  ability = "ABILITY_MPPACK_SAFECAP_CHG_M4"  },
    { bit = 2,  ability = "ABILITY_MPPACK_SAFECAP_CHG_M2"  },
    { bit = 1,  ability = "ABILITY_MPPACK_SAFECAP_CHG_M1"  },
}

-- ===========================================================================
-- Static DB Caches & Unit Type Helper
-- ===========================================================================
local function GetUnitTypeIndex(pUnit)
    if pUnit == nil then return nil end
    if pUnit.GetType ~= nil then
        return pUnit:GetType()
    end
    if pUnit.GetUnitType ~= nil then
        return pUnit:GetUnitType()
    end
    return nil
end

local function BuildStaticCaches()
    TARGET_UNIT_TYPES = {
        UNIT_BUILDER = true,
        UNIT_SETTLER = true,
    }
    BUILDER_UNIT_TYPES = {
        UNIT_BUILDER = true,
    }
    DEFENSIBLE_DISTRICT_INDICES = {}
    CIV_HAS_MAORI_MANA = {}
    CIV_HAS_EARLY_OCEAN = {}

    if GameInfo.UnitReplaces then
        for row in GameInfo.UnitReplaces() do
            local repl = row.ReplacesUnitType
            local uniq = row.CivUniqueUnitType
            if uniq ~= nil then
                if repl == "UNIT_BUILDER" then
                    TARGET_UNIT_TYPES[uniq] = true
                    BUILDER_UNIT_TYPES[uniq] = true
                elseif repl == "UNIT_SETTLER" then
                    TARGET_UNIT_TYPES[uniq] = true
                end
            end
        end
    end

    -- All defensible districts (HitPoints > 0: City Center, Encampment, Ikanda, Thanh, Oppidum, etc.)
    if GameInfo.Districts then
        for row in GameInfo.Districts() do
            if row.Index ~= nil then
                local hp = tonumber(row.HitPoints) or 0
                if hp > 0 or row.DistrictType == "DISTRICT_ENCAMPMENT" then
                    DEFENSIBLE_DISTRICT_INDICES[row.Index] = true
                end
            end
        end
    end
    if GameInfo.DistrictReplaces and GameInfo.Districts then
        for row in GameInfo.DistrictReplaces() do
            if row.ReplacesDistrictType == "DISTRICT_ENCAMPMENT" and row.CivUniqueDistrictType ~= nil then
                local dInfo = GameInfo.Districts[row.CivUniqueDistrictType]
                if dInfo ~= nil and dInfo.Index ~= nil then
                    DEFENSIBLE_DISTRICT_INDICES[dInfo.Index] = true
                end
            end
        end
    end

    -- Civilization ocean-navigation traits (Maori Mana, Norway Knarr)
    if GameInfo.CivilizationTraits then
        for row in GameInfo.CivilizationTraits() do
            if row.CivilizationType ~= nil and row.TraitType ~= nil then
                if row.TraitType == "TRAIT_CIVILIZATION_MAORI_MANA" then
                    CIV_HAS_MAORI_MANA[row.CivilizationType] = true
                elseif row.TraitType == "TRAIT_CIVILIZATION_EARLY_OCEAN_NAVIGATION" then
                    CIV_HAS_EARLY_OCEAN[row.CivilizationType] = true
                end
            end
        end
    end

    local fIce = GameInfo.Features and GameInfo.Features["FEATURE_ICE"] or nil
    FEATURE_ICE_INDEX = fIce and fIce.Index or -1

    local tOcean = GameInfo.Terrains and GameInfo.Terrains["TERRAIN_OCEAN"] or nil
    TERRAIN_OCEAN_INDEX = tOcean and tOcean.Index or -1

    local iBarbCamp = GameInfo.Improvements and GameInfo.Improvements["IMPROVEMENT_BARBARIAN_CAMP"] or nil
    IMPROVEMENT_BARB_CAMP_INDEX = iBarbCamp and iBarbCamp.Index or -1

    local tShip = GameInfo.Technologies and GameInfo.Technologies["TECH_SHIPBUILDING"] or nil
    TECH_SHIPBUILDING_INDEX = tShip and tShip.Index or -1
end

local function GetTargetUnitTypeName(pUnit)
    local uTypeIdx = GetUnitTypeIndex(pUnit)
    if uTypeIdx == nil then return nil end
    local uInfo = GameInfo.Units[uTypeIdx]
    if uInfo == nil or uInfo.UnitType == nil then return nil end
    if TARGET_UNIT_TYPES[uInfo.UnitType] then
        return uInfo.UnitType
    end
    return nil
end

-- ===========================================================================
-- Deterministic Snapshot Management
-- ===========================================================================
local function UpdateUnitSnapshot(pUnit)
    if pUnit == nil then return end
    local unitType = GetTargetUnitTypeName(pUnit)
    if unitType == nil then return end

    local pid = pUnit:GetOwner()
    local uid = pUnit:GetID()
    if pid == nil or pid < 0 or uid == nil then return end

    local ux = pUnit:GetX()
    local uy = pUnit:GetY()
    if ux == nil or uy == nil or ux < 0 or uy < 0 then
        -- Dead/off-map units report (-9999, -9999); keep previous valid coordinates
        return
    end

    if g_Snap[pid] == nil then
        g_Snap[pid] = {}
    end

    local isBuilder = BUILDER_UNIT_TYPES[unitType] == true
    local charges = 0
    if isBuilder and pUnit.GetBuildCharges ~= nil then
        charges = tonumber(pUnit:GetBuildCharges()) or 0
    end

    g_Snap[pid][uid] = {
        unitType = unitType,
        isBuilder = isBuilder,
        x = ux,
        y = uy,
        charges = charges,
    }
end

local function RebuildPlayerSnapshots(pid)
    g_Snap[pid] = {}
    local pPlayer = Players[pid]
    if pPlayer == nil then return end
    local pUnits = pPlayer:GetUnits()
    if pUnits == nil then return end
    for _, pUnit in pUnits:Members() do
        if pUnit ~= nil and not pUnit:IsDead() then
            UpdateUnitSnapshot(pUnit)
        end
    end
end

local function RebuildAllSnapshots()
    g_Snap = {}
    for pid = 0, 63 do
        RebuildPlayerSnapshots(pid)
    end
end

-- ===========================================================================
-- Diplomacy, Embarkation, & Plot Validity Helpers (Deterministic)
-- ===========================================================================
local function IsHostileToOwner(playerID, otherPlayerID)
    if otherPlayerID == nil or otherPlayerID < 0 or otherPlayerID == playerID then
        return false
    end
    local pPlayer = Players[playerID]
    local pOther = Players[otherPlayerID]
    if pPlayer == nil or pOther == nil then
        return false
    end
    if otherPlayerID == 63 or (pOther.IsBarbarian ~= nil and pOther:IsBarbarian()) then
        return true
    end
    if playerID == 63 or (pPlayer.IsBarbarian ~= nil and pPlayer:IsBarbarian()) then
        return true
    end
    local pDiplo = pPlayer.GetDiplomacy and pPlayer:GetDiplomacy() or nil
    if pDiplo ~= nil and pDiplo.IsAtWarWith ~= nil and pDiplo:IsAtWarWith(otherPlayerID) then
        return true
    end
    return false
end

local function CanEnterOwnerTerritory(plotOwnerID, playerID)
    if plotOwnerID == nil or plotOwnerID == -1 or plotOwnerID == playerID then
        return true
    end
    local pPlayer = Players[playerID]
    local pOwner = Players[plotOwnerID]
    if pPlayer == nil or pOwner == nil then
        return false
    end
    -- Same team shares borders
    if pPlayer.GetTeam ~= nil and pOwner.GetTeam ~= nil and pPlayer:GetTeam() == pOwner:GetTeam() then
        return true
    end
    -- At war, Allied (always grants Open Borders), or Open Borders (note: HasOpenBordersFrom is UI-only in Civ 6)
    local pDiplo = pPlayer.GetDiplomacy and pPlayer:GetDiplomacy() or nil
    if pDiplo ~= nil then
        if pDiplo.IsAtWarWith ~= nil and pDiplo:IsAtWarWith(plotOwnerID) then
            return true
        end
        if pDiplo.HasAllied ~= nil and pDiplo:HasAllied(plotOwnerID) then
            return true
        end
        if pDiplo.HasOpenBordersFrom ~= nil and pDiplo:HasOpenBordersFrom(plotOwnerID) then
            return true
        end
    end
    -- City-State Suzerainty grants border passage
    if pOwner.GetInfluence ~= nil then
        local pInf = pOwner:GetInfluence()
        if pInf ~= nil and pInf.GetSuzerain ~= nil and pInf:GetSuzerain() == playerID then
            return true
        end
    end
    return false
end

local function GetEmbarkCapabilities(playerID, unitType)
    local pPlayer = Players[playerID]
    if pPlayer == nil then return false, false end

    local allowCoast = false
    local allowOcean = false

    -- Read-only deterministic civilization trait check (Maori / Norway)
    local pConfig = PlayerConfigurations[playerID]
    local civType = pConfig ~= nil and pConfig:GetCivilizationTypeName() or nil
    if civType ~= nil and CIV_HAS_MAORI_MANA[civType] then
        return true, true
    end

    local pTechs = pPlayer.GetTechs and pPlayer:GetTechs() or nil
    if pTechs ~= nil and GameInfo.Technologies ~= nil then
        for row in GameInfo.Technologies() do
            if row.Index ~= nil and pTechs:HasTech(row.Index) then
                if row.EmbarkAll == true or tonumber(row.EmbarkAll) == 1 then
                    allowCoast = true
                elseif row.EmbarkUnitType ~= nil and (row.EmbarkUnitType == unitType
                    or (BUILDER_UNIT_TYPES[unitType] and row.EmbarkUnitType == "UNIT_BUILDER")) then
                    allowCoast = true
                end
                if row.TechnologyType == "TECH_CARTOGRAPHY" then
                    allowOcean = true
                end
            end
        end
        if civType ~= nil and CIV_HAS_EARLY_OCEAN[civType]
            and TECH_SHIPBUILDING_INDEX >= 0 and pTechs:HasTech(TECH_SHIPBUILDING_INDEX) then
            allowOcean = true
        end
    end

    if allowOcean then
        allowCoast = true
    end
    return allowCoast, allowOcean
end

local function IsValidRescuePlot(pPlot, killerPlayerID, allowWater, allowCoast, allowOcean)
    if pPlot == nil then return false end
    if pPlot:IsImpassable() then return false end
    if pPlot.IsMountain ~= nil and pPlot:IsMountain() then return false end

    local featureIdx = pPlot:GetFeatureType()
    if FEATURE_ICE_INDEX >= 0 and featureIdx == FEATURE_ICE_INDEX then
        return false
    end

    -- Avoid spawning a 0-move civilian onto an unguarded Barbarian Camp
    if IMPROVEMENT_BARB_CAMP_INDEX >= 0 and pPlot:GetImprovementType() == IMPROVEMENT_BARB_CAMP_INDEX then
        return false
    end

    local isWater = pPlot:IsWater() or (pPlot.IsLake ~= nil and pPlot:IsLake())
    if isWater then
        if not allowWater then return false end
        local isOcean = (TERRAIN_OCEAN_INDEX >= 0 and pPlot:GetTerrainType() == TERRAIN_OCEAN_INDEX)
        if isOcean then
            if not allowOcean then return false end
        else
            if not allowCoast then return false end
        end
    end

    local plotOwner = pPlot:GetOwner()
    if not CanEnterOwnerTerritory(plotOwner, killerPlayerID) then
        return false
    end

    -- Never spawn into a foreign city center
    if pPlot.IsCity ~= nil and pPlot:IsCity() and plotOwner ~= killerPlayerID then
        return false
    end

    -- Avoid hostile foreign defensible districts (Encampment, Ikanda, Thanh, Oppidum, etc.)
    if plotOwner ~= killerPlayerID and IsHostileToOwner(killerPlayerID, plotOwner) then
        local dIdx = pPlot:GetDistrictType()
        if dIdx ~= nil and DEFENSIBLE_DISTRICT_INDICES[dIdx] then
            return false
        end
    end

    -- Unit occupancy rules:
    --   1) No civilian unit of ANY player (strict 1 civilian per tile)
    --   2) No alive unit of ANY foreign player (covers combat, naval, support, air, religious)
    local plotUnits = Units.GetUnitsInPlot(pPlot)
    if plotUnits ~= nil then
        for _, u in ipairs(plotUnits) do
            if u ~= nil and not u:IsDead() then
                local uOwner = u:GetOwner()
                if uOwner ~= killerPlayerID then
                    return false
                end
                local uTypeIdx = GetUnitTypeIndex(u)
                local uInfo = uTypeIdx ~= nil and GameInfo.Units[uTypeIdx] or nil
                if uInfo ~= nil and uInfo.FormationClass == "FORMATION_CLASS_CIVILIAN" then
                    return false
                end
            end
        end
    end

    return true
end

local function FindNearestFriendlyCityLandPlot(killerPlayerID, originX, originY, allowCoast, allowOcean)
    local pKillerPlayer = Players[killerPlayerID]
    local pCities = pKillerPlayer and pKillerPlayer:GetCities() or nil
    if pCities == nil then return nil end

    local cityList = {}
    for _, pCity in pCities:Members() do
        if pCity ~= nil then
            local cx, cy = pCity:GetX(), pCity:GetY()
            cityList[#cityList + 1] = {
                city = pCity,
                id = pCity:GetID(),
                dist = Map.GetPlotDistance(originX, originY, cx, cy),
            }
        end
    end
    table.sort(cityList, function(a, b)
        if a.dist ~= b.dist then return a.dist < b.dist end
        return a.id < b.id
    end)

    for _, entry in ipairs(cityList) do
        local cx, cy = entry.city:GetX(), entry.city:GetY()
        local cPlot = Map.GetPlot(cx, cy)
        if IsValidRescuePlot(cPlot, killerPlayerID, false, allowCoast, allowOcean) then
            return cPlot
        end
        for dir = 0, 5 do
            local adj = Map.GetAdjacentPlot(cx, cy, dir)
            if IsValidRescuePlot(adj, killerPlayerID, false, allowCoast, allowOcean) then
                return adj
            end
        end
    end
    return nil
end

-- Deterministic BFS around (originX, originY) up to maxRadius (handles world-wrap seamlessly).
-- Pass 1 searches land tiles only; Pass 2 (if capturer can embark) allows valid water tiles;
-- Pass 3 falls back to nearest friendly city land plot.
local function FindValidAdjacentPlot(killerPlayerID, originX, originY, unitType)
    local originPlot = Map.GetPlot(originX, originY)
    if originPlot == nil then return nil, false, false end

    local allowCoast, allowOcean = GetEmbarkCapabilities(killerPlayerID, unitType)
    local maxRadius = 5

    local function SearchBFS(allowWater)
        local originIdx = originPlot:GetIndex()
        local visited = { [originIdx] = true }
        local queue = { { plot = originPlot, dist = 0 } }
        local head = 1

        while head <= #queue do
            local cur = queue[head]
            head = head + 1

            if cur.dist < maxRadius then
                local cx = cur.plot:GetX()
                local cy = cur.plot:GetY()
                for dir = 0, 5 do
                    local adj = Map.GetAdjacentPlot(cx, cy, dir)
                    if adj ~= nil then
                        local adjIdx = adj:GetIndex()
                        if not visited[adjIdx] then
                            visited[adjIdx] = true
                            local nextDist = cur.dist + 1
                            if IsValidRescuePlot(adj, killerPlayerID, allowWater, allowCoast, allowOcean) then
                                return adj
                            end
                            if nextDist < maxRadius then
                                queue[#queue + 1] = { plot = adj, dist = nextDist }
                            end
                        end
                    end
                end
            end
        end
        return nil
    end

    -- Pass 1: Prefer land plots within 1..5 rings
    local found = SearchBFS(false)
    if found ~= nil then
        return found, allowCoast, allowOcean
    end

    -- Pass 2: Allow embarkable water plots within 1..5 rings
    if allowCoast then
        found = SearchBFS(true)
        if found ~= nil then
            return found, allowCoast, allowOcean
        end
    end

    -- Pass 3: Fallback to killer's nearest city land plot
    found = FindNearestFriendlyCityLandPlot(killerPlayerID, originX, originY, allowCoast, allowOcean)
    return found, allowCoast, allowOcean
end

-- ===========================================================================
-- Bidirectional Builder Charge Calibration (Exact preservation, clamped >= 1)
-- ===========================================================================
local function CalibrateBuilderCharges(pUnit, targetCharges)
    if pUnit == nil or pUnit.GetBuildCharges == nil or pUnit.GetAbility == nil then return end
    local pAbility = pUnit:GetAbility()
    if pAbility == nil or pAbility.ChangeAbilityCount == nil then return end

    local desired = math.max(1, tonumber(targetCharges) or 1)
    local current = tonumber(pUnit:GetBuildCharges()) or 0
    local delta = desired - current
    if delta == 0 then return end

    if delta > 0 then
        local rem = math.min(delta, 31)
        for _, w in ipairs(POS_WEIGHTS) do
            if rem >= w.bit then
                pAbility:ChangeAbilityCount(w.ability, 1)
                rem = rem - w.bit
            end
        end
    else
        -- Never reduce below 1 charge so the rescued Builder cannot vanish
        local maxSafeSub = math.max(0, current - 1)
        local rem = math.min(-delta, maxSafeSub, 31)
        for _, w in ipairs(NEG_WEIGHTS) do
            if rem >= w.bit then
                local before = tonumber(pUnit:GetBuildCharges()) or 0
                if before - w.bit >= 1 then
                    pAbility:ChangeAbilityCount(w.ability, 1)
                    rem = rem - w.bit
                end
            end
        end
    end
end

-- ===========================================================================
-- Escort / Stacked Partner Check on Target Plot
-- ===========================================================================
local function HasStackedPartnerOnPlot(pKiller, killerPlayerID, plotX, plotY)
    if pKiller == nil then return false end
    if pKiller.GetFormationUnitCount ~= nil and (pKiller:GetFormationUnitCount() or 1) > 1 then
        return true
    end
    local pPlot = Map.GetPlot(plotX, plotY)
    if pPlot == nil then return false end
    local killerID = pKiller:GetID()
    local plotUnits = Units.GetUnitsInPlot(pPlot)
    if plotUnits ~= nil then
        for _, u in ipairs(plotUnits) do
            if u ~= nil and not u:IsDead() and u:GetOwner() == killerPlayerID and u:GetID() ~= killerID then
                return true
            end
        end
    end
    return false
end

-- ===========================================================================
-- Event Handlers
-- ===========================================================================
local function OnUnitAddedToMap(playerID, unitID, x, y)
    local pUnit = UnitManager.GetUnit(playerID, unitID)
    if pUnit ~= nil and not pUnit:IsDead() then
        UpdateUnitSnapshot(pUnit)
    end
end

local function OnUnitMoved(playerID, unitID, x, y, locallyVisible, stateChange)
    local pUnit = UnitManager.GetUnit(playerID, unitID)
    if pUnit ~= nil and not pUnit:IsDead() then
        UpdateUnitSnapshot(pUnit)
    end
end

local function OnUnitTeleported(playerID, unitID, x, y)
    local pUnit = UnitManager.GetUnit(playerID, unitID)
    if pUnit ~= nil and not pUnit:IsDead() then
        UpdateUnitSnapshot(pUnit)
    end
end

local function OnUnitChargesChanged(playerID, unitID, newCharges, oldCharges)
    local pUnit = UnitManager.GetUnit(playerID, unitID)
    if pUnit ~= nil and not pUnit:IsDead() then
        UpdateUnitSnapshot(pUnit)
    elseif g_Snap[playerID] and g_Snap[playerID][unitID] and newCharges ~= nil then
        g_Snap[playerID][unitID].charges = tonumber(newCharges) or 0
    end
end

local function OnUnitCaptured(currentUnitOwner, unitID, owningPlayer, capturingPlayer)
    local turn = Game.GetCurrentGameTurn()
    if unitID == nil then return end

    -- Record ONLY the previous owner (never the new capturingPlayer) so same-turn
    -- recapture of the newly captured unit is never suppressed and hotjoin stays synced.
    if currentUnitOwner ~= nil and currentUnitOwner ~= capturingPlayer then
        g_CapturedKeys[tostring(currentUnitOwner) .. ":" .. tostring(unitID)] = turn
        if g_Snap[currentUnitOwner] then
            g_Snap[currentUnitOwner][unitID] = nil
        end
    end
    if owningPlayer ~= nil and owningPlayer ~= capturingPlayer then
        g_CapturedKeys[tostring(owningPlayer) .. ":" .. tostring(unitID)] = turn
        if g_Snap[owningPlayer] then
            g_Snap[owningPlayer][unitID] = nil
        end
    end

    -- Refresh snapshot immediately for the new owner
    if capturingPlayer ~= nil then
        local pNewOwnerUnit = UnitManager.GetUnit(capturingPlayer, unitID)
        if pNewOwnerUnit ~= nil and not pNewOwnerUnit:IsDead() then
            UpdateUnitSnapshot(pNewOwnerUnit)
        end
    end
end

local function OnUnitRemovedFromMap(playerID, unitID)
    local snap = g_Snap[playerID] and g_Snap[playerID][unitID] or nil
    if snap ~= nil then
        if g_RecentlyRemoved[playerID] == nil then
            g_RecentlyRemoved[playerID] = {}
        end
        g_RecentlyRemoved[playerID][unitID] = {
            snap = snap,
            turn = Game.GetCurrentGameTurn(),
        }
        g_Snap[playerID][unitID] = nil
    end
end

local function OnUnitKilledInCombat(killedPlayerID, killedUnitID, killerPlayerID, killerUnitID)
    if g_IsRescuing then return end
    if killedPlayerID == nil or killedUnitID == nil or killerPlayerID == nil or killerUnitID == nil then return end
    if killedPlayerID == killerPlayerID then return end
    if Players[killerPlayerID] == nil then return end

    local snap = nil
    if g_Snap[killedPlayerID] and g_Snap[killedPlayerID][killedUnitID] then
        snap = g_Snap[killedPlayerID][killedUnitID]
    elseif g_RecentlyRemoved[killedPlayerID] and g_RecentlyRemoved[killedPlayerID][killedUnitID] then
        snap = g_RecentlyRemoved[killedPlayerID][killedUnitID].snap
    end
    if snap == nil or not TARGET_UNIT_TYPES[snap.unitType] then
        return
    end
    if snap.x == nil or snap.y == nil or snap.x < 0 or snap.y < 0 then
        return
    end

    -- Never double-spawn if the unit was actually captured cleanly
    local capKey = tostring(killedPlayerID) .. ":" .. tostring(killedUnitID)
    if g_CapturedKeys[capKey] == Game.GetCurrentGameTurn() then
        return
    end

    -- Verify killer physically moved onto the victim's exact tile (excludes ranged/air/city/nuke kills)
    local pKiller = UnitManager.GetUnit(killerPlayerID, killerUnitID)
    if pKiller == nil or pKiller:IsDead() then
        return
    end
    if pKiller:GetX() ~= snap.x or pKiller:GetY() ~= snap.y then
        return
    end

    -- Verify killer was stacked / in formation with another friendly unit
    if not HasStackedPartnerOnPlot(pKiller, killerPlayerID, snap.x, snap.y) then
        return
    end

    -- Consume both snapshot & removed record immediately to prevent any duplicate handling
    if g_Snap[killedPlayerID] then
        g_Snap[killedPlayerID][killedUnitID] = nil
    end
    if g_RecentlyRemoved[killedPlayerID] then
        g_RecentlyRemoved[killedPlayerID][killedUnitID] = nil
    end

    local dstPlot, allowCoast, allowOcean = FindValidAdjacentPlot(killerPlayerID, snap.x, snap.y, snap.unitType)
    if dstPlot == nil then
        print(string.format("[MPPack SafeCapture] No valid adjacent plot for rescued %s (P%d -> P%d from %d,%d)",
            snap.unitType, killedPlayerID, killerPlayerID, snap.x, snap.y))
        return
    end

    g_IsRescuing = true
    local ok, err = pcall(function()
        local finalPlot = dstPlot
        local pNewUnit = UnitManager.InitUnit(killerPlayerID, snap.unitType, finalPlot:GetX(), finalPlot:GetY())
        if pNewUnit == nil then
            -- Fallback retry at nearest friendly city land plot if primary plot (e.g. water) rejected InitUnit
            local cityPlot = FindNearestFriendlyCityLandPlot(killerPlayerID, snap.x, snap.y, allowCoast, allowOcean)
            if cityPlot ~= nil and cityPlot:GetIndex() ~= finalPlot:GetIndex() then
                finalPlot = cityPlot
                pNewUnit = UnitManager.InitUnit(killerPlayerID, snap.unitType, finalPlot:GetX(), finalPlot:GetY())
            end
        end
        if pNewUnit == nil then
            print(string.format("[MPPack SafeCapture] InitUnit returned nil for %s (P%d -> P%d)",
                snap.unitType, killedPlayerID, killerPlayerID))
            return
        end

        -- Zero remaining moves to match vanilla captured civilian behavior
        local moves = pNewUnit:GetMovesRemaining() or 0
        if moves > 0 then
            UnitManager.ChangeMovesRemaining(pNewUnit, -moves)
        end

        if snap.isBuilder then
            CalibrateBuilderCharges(pNewUnit, snap.charges)
        end

        UpdateUnitSnapshot(pNewUnit)
        print(string.format("[MPPack SafeCapture] Rescued %s (P%d -> P%d) from (%d,%d) to (%d,%d), charges=%s",
            snap.unitType, killedPlayerID, killerPlayerID, snap.x, snap.y,
            finalPlot:GetX(), finalPlot:GetY(),
            snap.isBuilder and tostring(pNewUnit:GetBuildCharges()) or "N/A"))
    end)
    g_IsRescuing = false

    if not ok then
        print("[MPPack SafeCapture] Error rescuing civilian: " .. tostring(err))
    end
end

local function OnPlayerTurnStarted(playerID)
    if playerID == nil or playerID < 0 or playerID > 63 then return end
    RebuildPlayerSnapshots(playerID)
    -- Prune stale removed/captured records older than current turn (local memory cleanup only)
    local curTurn = Game.GetCurrentGameTurn()
    if g_RecentlyRemoved[playerID] then
        for uid, rec in pairs(g_RecentlyRemoved[playerID]) do
            if rec.turn < curTurn then
                g_RecentlyRemoved[playerID][uid] = nil
            end
        end
    end
    for k, t in pairs(g_CapturedKeys) do
        if t < curTurn then
            g_CapturedKeys[k] = nil
        end
    end
end

-- ===========================================================================
-- Initialization (Immediate at script load for MP lockstep safety)
-- ===========================================================================
local function Initialize()
    if g_Initialized then return end
    g_Initialized = true

    BuildStaticCaches()
    RebuildAllSnapshots()

    Events.UnitAddedToMap.Add(OnUnitAddedToMap)
    Events.UnitMoved.Add(OnUnitMoved)
    if Events.UnitTeleported ~= nil then
        Events.UnitTeleported.Add(OnUnitTeleported)
    end
    if Events.UnitChargesChanged ~= nil then
        Events.UnitChargesChanged.Add(OnUnitChargesChanged)
    end
    Events.UnitCaptured.Add(OnUnitCaptured)
    Events.UnitRemovedFromMap.Add(OnUnitRemovedFromMap)
    Events.UnitKilledInCombat.Add(OnUnitKilledInCombat)
    GameEvents.PlayerTurnStarted.Add(OnPlayerTurnStarted)

    print("[MPPack SafeCapture] Initialized (Builder & Settler escort-capture protection active)")
end

Initialize()
