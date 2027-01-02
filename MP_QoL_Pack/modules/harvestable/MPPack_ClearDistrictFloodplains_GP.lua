-- ===========================================================================
-- MP_QoL_Pack: Clear Floodplains Under Non-Dam Districts (Gameplay Script)
-- Gated by Lobby Toggle: EnableRemoveFeatures
--
-- Invoked via official lockstep sync channel:
--   UI.RequestPlayerOperation(playerID, PlayerOperations.EXECUTE_SCRIPT, {
--       OnStart = "MPPack_ClearDistrictFloodplains",
--       iUnit   = unitID,
--       iPlot   = plotIndex,
--   })
--
-- Requirements verified server-side on all clients deterministically:
--   1) Player is alive, has an active turn, and has researched TECH_IRRIGATION
--   2) Unit belongs to player, is UNIT_BUILDER (or replaces UNIT_BUILDER),
--      has BuildCharges > 0 and MovesRemaining > 0, and stands on iPlot
--   3) Plot belongs to player, has a Floodplains feature, and has a District
--   4) District / Wonder does NOT require or specifically whitelist that
--      Floodplains feature (protects Dam, Great Bath, Etemenanki, and modded
--      equivalents via both *_RequiredFeatures and Building_ValidFeatures)
--   5) Charge deduction is executed and VERIFIED BEFORE removing Floodplains
--      (for charges > 1), guaranteeing zero free-clear exploit.
-- ===========================================================================

local TECH_IRRIGATION_INFO  = GameInfo and GameInfo.Technologies and GameInfo.Technologies["TECH_IRRIGATION"] or nil
local TECH_IRRIGATION_INDEX = TECH_IRRIGATION_INFO and TECH_IRRIGATION_INFO.Index or nil

local PROP_SPEND_SLOT       = "PROP_MPPACK_BUILDER_SPEND_SLOT"
local ABILITY_PREFIX        = "ABILITY_MPPACK_BUILDER_SPEND_"
local MAX_SPEND_SLOTS       = 32

local FLOODPLAIN_FEATURES = {}
local FLOODPLAIN_INDEX_LIST = {}
local function BuildFloodplainSet()
    local names = {
        "FEATURE_FLOODPLAINS",
        "FEATURE_FLOODPLAINS_GRASSLAND",
        "FEATURE_FLOODPLAINS_PLAINS",
    }
    for _, name in ipairs(names) do
        local row = GameInfo and GameInfo.Features and GameInfo.Features[name] or nil
        if row ~= nil then
            FLOODPLAIN_FEATURES[row.Index] = name
            FLOODPLAIN_INDEX_LIST[#FLOODPLAIN_INDEX_LIST + 1] = row.Index
        end
    end
end

local BUILDER_UNIT_INDICES = {}
local function BuildBuilderUnitSet()
    local base = GameInfo and GameInfo.Units and GameInfo.Units["UNIT_BUILDER"] or nil
    if base ~= nil then
        BUILDER_UNIT_INDICES[base.Index] = true
    end
    if GameInfo and GameInfo.UnitReplaces then
        for row in GameInfo.UnitReplaces() do
            if row.ReplacesUnitType == "UNIT_BUILDER" then
                local u = GameInfo.Units[row.CivUniqueUnitType]
                if u ~= nil then
                    BUILDER_UNIT_INDICES[u.Index] = true
                end
            end
        end
    end
end

local DISTRICT_PROTECTED_FEATURE = {}
local WONDER_PROTECTED_FEATURE = {}
local DISTRICT_WONDER_INDEX = nil
local function BuildProtectedRequirements()
    local wonderDist = GameInfo and GameInfo.Districts and GameInfo.Districts["DISTRICT_WONDER"] or nil
    DISTRICT_WONDER_INDEX = wonderDist and wonderDist.Index or nil

    if GameInfo and GameInfo.District_RequiredFeatures then
        for row in GameInfo.District_RequiredFeatures() do
            local d = GameInfo.Districts[row.DistrictType]
            local f = GameInfo.Features[row.FeatureType]
            if d ~= nil and f ~= nil then
                DISTRICT_PROTECTED_FEATURE[d.Index .. ":" .. f.Index] = true
            end
        end
    end
    if GameInfo and GameInfo.Building_RequiredFeatures then
        for row in GameInfo.Building_RequiredFeatures() do
            local b = GameInfo.Buildings[row.BuildingType]
            local f = GameInfo.Features[row.FeatureType]
            if b ~= nil and f ~= nil then
                WONDER_PROTECTED_FEATURE[b.Index .. ":" .. f.Index] = true
            end
        end
    end
    -- Great Bath & Etemenanki use Building_ValidFeatures (OR whitelist) in XP2/DLC
    if GameInfo and GameInfo.Building_ValidFeatures then
        for row in GameInfo.Building_ValidFeatures() do
            local b = GameInfo.Buildings[row.BuildingType]
            local f = GameInfo.Features[row.FeatureType]
            if b ~= nil and f ~= nil and FLOODPLAIN_FEATURES[f.Index] then
                WONDER_PROTECTED_FEATURE[b.Index .. ":" .. f.Index] = true
            end
        end
    end
    -- Explicit fallback protection for Dam and any unique district replacing Dam
    local damRow = GameInfo and GameInfo.Districts and GameInfo.Districts["DISTRICT_DAM"] or nil
    if damRow ~= nil then
        for _, fIdx in ipairs(FLOODPLAIN_INDEX_LIST) do
            DISTRICT_PROTECTED_FEATURE[damRow.Index .. ":" .. fIdx] = true
        end
    end
    if GameInfo and GameInfo.DistrictReplaces then
        for row in GameInfo.DistrictReplaces() do
            if row.ReplacesDistrictType == "DISTRICT_DAM" then
                local d = GameInfo.Districts[row.CivUniqueDistrictType]
                if d ~= nil then
                    for _, fIdx in ipairs(FLOODPLAIN_INDEX_LIST) do
                        DISTRICT_PROTECTED_FEATURE[d.Index .. ":" .. fIdx] = true
                    end
                end
            end
        end
    end

    -- Explicit fallback protection for Floodplains-dependent wonders
    local explicitWonders = { "BUILDING_GREAT_BATH", "BUILDING_ETEMENANKI" }
    for _, bType in ipairs(explicitWonders) do
        local b = GameInfo and GameInfo.Buildings and GameInfo.Buildings[bType] or nil
        if b ~= nil then
            for _, fIdx in ipairs(FLOODPLAIN_INDEX_LIST) do
                WONDER_PROTECTED_FEATURE[b.Index .. ":" .. fIdx] = true
            end
        end
    end
end

local function SpendOneBuildChargeVerified(pUnit, chargesBefore)
    local pAbility = pUnit:GetAbility()
    if pAbility == nil then return false, chargesBefore end

    local nextSlot = (tonumber(pUnit:GetProperty(PROP_SPEND_SLOT)) or 0) + 1
    if nextSlot > MAX_SPEND_SLOTS then
        return false, chargesBefore
    end

    local abilityType = ABILITY_PREFIX .. string.format("%02d", nextSlot)
    local prevCount = pAbility:GetAbilityCount(abilityType) or 0
    if prevCount > 0 then
        pAbility:ChangeAbilityCount(abilityType, -prevCount)
    end
    pAbility:ChangeAbilityCount(abilityType, 1)

    local chargesAfter = tonumber(pUnit:GetBuildCharges()) or 0
    if chargesAfter < chargesBefore then
        pUnit:SetProperty(PROP_SPEND_SLOT, nextSlot)
        return true, chargesAfter
    end

    -- Deduction did not take effect: revert cleanly and refuse to clear for free.
    local curCount = pAbility:GetAbilityCount(abilityType) or 0
    if curCount > 0 then
        pAbility:ChangeAbilityCount(abilityType, -curCount)
    end
    print("[MPPack ClearDistrictFloodplains] Warning: -1 build charge modifier did not decrement charges (before=" .. tostring(chargesBefore) .. ", after=" .. tostring(chargesAfter) .. "); aborting clear.")
    return false, chargesAfter
end

local function OnClearDistrictFloodplains(playerID, params)
    if TECH_IRRIGATION_INDEX == nil then return end
    if playerID == nil or playerID < 0 or type(params) ~= "table" then return end

    local pPlayer = Players[playerID]
    if pPlayer == nil or not pPlayer:IsAlive() or not pPlayer:IsTurnActive() then return end

    local pTechs = pPlayer:GetTechs()
    if pTechs == nil or not pTechs:HasTech(TECH_IRRIGATION_INDEX) then return end

    local unitID = tonumber(params.iUnit)
    local plotIndex = tonumber(params.iPlot)
    if unitID == nil or plotIndex == nil then return end

    local pUnits = pPlayer:GetUnits()
    local pUnit = (pUnits ~= nil) and pUnits:FindID(unitID) or nil
    -- Gameplay-context Unit exposes GetType(); GetUnitType() is nil here (UI-only).
    local unitTypeIndex = nil
    if pUnit ~= nil then
        if pUnit.GetType ~= nil then
            unitTypeIndex = pUnit:GetType()
        elseif pUnit.GetUnitType ~= nil then
            unitTypeIndex = pUnit:GetUnitType()
        end
    end
    if unitTypeIndex == nil or not BUILDER_UNIT_INDICES[unitTypeIndex] then return end

    local chargesBefore = tonumber(pUnit:GetBuildCharges()) or 0
    local movesRemaining = tonumber(pUnit:GetMovesRemaining()) or 0
    if chargesBefore <= 0 or movesRemaining <= 0 then return end

    local pPlot = Map.GetPlotByIndex(plotIndex)
    if pPlot == nil then return end
    if pPlot:GetX() ~= pUnit:GetX() or pPlot:GetY() ~= pUnit:GetY() then return end
    if pPlot:GetOwner() ~= playerID then return end

    local featureIndex = pPlot:GetFeatureType()
    if featureIndex == nil or not FLOODPLAIN_FEATURES[featureIndex] then return end

    local districtIndex = pPlot:GetDistrictType()
    if districtIndex == nil or districtIndex == -1 then return end

    -- Protect Dam and any district requiring this Floodplains feature.
    if DISTRICT_PROTECTED_FEATURE[districtIndex .. ":" .. featureIndex] then
        return
    end

    -- Protect Great Bath, Etemenanki, and any wonder requiring/whitelisting Floodplains.
    -- Fail-closed on unfinished / unidentified wonder plots (GetWonderType() == -1
    -- or IsWonderComplete() == false) so newly placed Great Bath / Etemenanki foundations
    -- can never have their Floodplains cleared.
    if DISTRICT_WONDER_INDEX ~= nil and districtIndex == DISTRICT_WONDER_INDEX then
        local wonderIndex = pPlot:GetWonderType()
        if wonderIndex == nil or wonderIndex == -1 then
            return
        end
        if pPlot.IsWonderComplete ~= nil and not pPlot:IsWonderComplete() then
            return
        end
        if WONDER_PROTECTED_FEATURE[wonderIndex .. ":" .. featureIndex] then
            return
        end
    end

    -- Last charge: remove feature and consume Builder directly (100% guaranteed).
    if chargesBefore <= 1 then
        TerrainBuilder.SetFeatureType(pPlot, -1)
        UnitManager.Kill(pUnit)
        return
    end

    -- Multi-charge Builder: deduct and VERIFY 1 charge BEFORE clearing feature.
    local spent, chargesAfter = SpendOneBuildChargeVerified(pUnit, chargesBefore)
    if not spent then
        return
    end

    TerrainBuilder.SetFeatureType(pPlot, -1)

    if chargesAfter <= 0 then
        UnitManager.Kill(pUnit)
    else
        local remMoves = tonumber(pUnit:GetMovesRemaining()) or 0
        if remMoves > 0 then
            UnitManager.ChangeMovesRemaining(pUnit, -remMoves)
        end
    end
end

local g_Initialized = false
local function Initialize()
    if g_Initialized then return end
    g_Initialized = true
    BuildFloodplainSet()
    BuildBuilderUnitSet()
    BuildProtectedRequirements()
    GameEvents.MPPack_ClearDistrictFloodplains.Add(OnClearDistrictFloodplains)
end

-- Register immediately on GameplayScript load for MP lockstep safety.
Initialize()
