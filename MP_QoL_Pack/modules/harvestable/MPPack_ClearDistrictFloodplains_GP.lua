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
--   1) Player has researched TECH_IRRIGATION
--   2) Unit belongs to player, is UNIT_BUILDER (or replaces UNIT_BUILDER),
--      has BuildCharges > 0 and MovesRemaining > 0, and stands on iPlot
--   3) Plot belongs to player, has a Floodplains feature, and has a District
--   4) District (and Wonder, if DISTRICT_WONDER) does NOT require that
--      Floodplains feature (protects Dam, Great Bath, and modded equivalents)
-- ===========================================================================

local TECH_IRRIGATION_INFO = GameInfo and GameInfo.Technologies and GameInfo.Technologies["TECH_IRRIGATION"] or nil
local TECH_IRRIGATION_INDEX = TECH_IRRIGATION_INFO and TECH_IRRIGATION_INFO.Index or nil

local ABILITY_SPEND_TARGET = "ABILITY_MPPACK_BUILDER_SPEND_CHARGE_TARGET"
local MODIFIER_SPEND_CHARGE = "MODIFIER_MPPACK_BUILDER_SPEND_CHARGE"

local FLOODPLAIN_FEATURES = {}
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

local DISTRICT_REQUIRES_FEATURE = {}
local WONDER_REQUIRES_FEATURE = {}
local DISTRICT_WONDER_INDEX = nil
local function BuildProtectedRequirements()
    local wonderDist = GameInfo and GameInfo.Districts and GameInfo.Districts["DISTRICT_WONDER"] or nil
    DISTRICT_WONDER_INDEX = wonderDist and wonderDist.Index or nil

    if GameInfo and GameInfo.District_RequiredFeatures then
        for row in GameInfo.District_RequiredFeatures() do
            local d = GameInfo.Districts[row.DistrictType]
            local f = GameInfo.Features[row.FeatureType]
            if d ~= nil and f ~= nil then
                DISTRICT_REQUIRES_FEATURE[d.Index .. ":" .. f.Index] = true
            end
        end
    end
    if GameInfo and GameInfo.Building_RequiredFeatures then
        for row in GameInfo.Building_RequiredFeatures() do
            local b = GameInfo.Buildings[row.BuildingType]
            local f = GameInfo.Features[row.FeatureType]
            if b ~= nil and f ~= nil then
                WONDER_REQUIRES_FEATURE[b.Index .. ":" .. f.Index] = true
            end
        end
    end
end

local function ClearBuilderSpendMarkers(pPlayer)
    local pUnits = pPlayer and pPlayer:GetUnits() or nil
    if pUnits == nil then return end
    local builders = {}
    for _, pUnit in pUnits:Members() do
        if pUnit ~= nil and BUILDER_UNIT_INDICES[pUnit:GetUnitType()] then
            builders[#builders + 1] = pUnit
        end
    end
    table.sort(builders, function(a, b) return a:GetID() < b:GetID() end)
    for _, pUnit in ipairs(builders) do
        local ab = pUnit:GetAbility()
        if ab ~= nil then
            local cnt = ab:GetAbilityCount(ABILITY_SPEND_TARGET)
            if cnt ~= nil and cnt > 0 then
                ab:ChangeAbilityCount(ABILITY_SPEND_TARGET, -cnt)
            end
        end
    end
end

local function OnClearDistrictFloodplains(playerID, params)
    if TECH_IRRIGATION_INDEX == nil then return end
    if playerID == nil or playerID < 0 or type(params) ~= "table" then return end

    local pPlayer = Players[playerID]
    if pPlayer == nil or not pPlayer:IsAlive() then return end

    local pTechs = pPlayer:GetTechs()
    if pTechs == nil or not pTechs:HasTech(TECH_IRRIGATION_INDEX) then return end

    local unitID = tonumber(params.iUnit)
    local plotIndex = tonumber(params.iPlot)
    if unitID == nil or plotIndex == nil then return end

    local pUnits = pPlayer:GetUnits()
    local pUnit = (pUnits ~= nil) and pUnits:FindID(unitID) or nil
    if pUnit == nil or not BUILDER_UNIT_INDICES[pUnit:GetUnitType()] then return end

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
    if DISTRICT_REQUIRES_FEATURE[districtIndex .. ":" .. featureIndex] then
        return
    end

    -- Protect Wonders requiring this Floodplains feature (e.g., Great Bath).
    if DISTRICT_WONDER_INDEX ~= nil and districtIndex == DISTRICT_WONDER_INDEX then
        local wonderIndex = pPlot:GetWonderType()
        if wonderIndex ~= nil and wonderIndex ~= -1 and WONDER_REQUIRES_FEATURE[wonderIndex .. ":" .. featureIndex] then
            return
        end
    end

    -- Execute feature removal deterministically across all clients.
    TerrainBuilder.SetFeatureType(pPlot, -1)

    -- Consume 1 build charge (kill on last charge; otherwise apply -1 modifier).
    if chargesBefore <= 1 then
        UnitManager.Kill(pUnit)
        return
    end

    ClearBuilderSpendMarkers(pPlayer)
    local pAbility = pUnit:GetAbility()
    if pAbility ~= nil then
        pAbility:ChangeAbilityCount(ABILITY_SPEND_TARGET, 1)
        pPlayer:AttachModifierByID(MODIFIER_SPEND_CHARGE)
        local cnt = pAbility:GetAbilityCount(ABILITY_SPEND_TARGET)
        if cnt ~= nil and cnt > 0 then
            pAbility:ChangeAbilityCount(ABILITY_SPEND_TARGET, -cnt)
        end
    end

    local chargesAfter = tonumber(pUnit:GetBuildCharges()) or 0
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
