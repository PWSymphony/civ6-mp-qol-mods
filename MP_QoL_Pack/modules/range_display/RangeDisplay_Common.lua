-- ===========================================================================
--  MP_QoL_Pack - Shared Range Display Engine
--  Shared by AWASE0530 (Placement Range Preview) and AWASE0728 (Built Range Filter)
--  Eliminates duplicate DB queries and duplicate GameEffects.GetModifiers() scans.
-- ===========================================================================

local DEFAULT_HEX_SIZE = 52;

local CUSTOM_RANGE_OVERRIDES = {
    ["BUILDING_TEMPLE_ARTEMIS"] = 4,
    ["BUILDING_STATUE_LIBERTY"] = 6,
};

local REGIONAL_RANGE_BONUS_MODIFIERS = {
    ["MINOR_CIV_MEXICO_CITY_REGIONAL_RANGE_BONUS"] = true,
    ["MINOR_CIV_TORONTO_REGIONAL_RANGE_BONUS"] = true,
};

local REGIONAL_RANGE_BONUS_AMOUNT = 3;

local function GetSharedState()
    if ExposedMembers.MPPack_RangeCache == nil then
        ExposedMembers.MPPack_RangeCache = {
            RangeByType = {},
            BonusDistrictsBuilt = false,
            BonusDistricts = {
                ["DISTRICT_INDUSTRIAL_ZONE"] = true,
                ["DISTRICT_ENTERTAINMENT_COMPLEX"] = true,
                ["DISTRICT_WATER_ENTERTAINMENT_COMPLEX"] = true,
            },
            ReplacesMapBuilt = false,
            UniqueToBase = {},
            BonusRange = 0,
            BonusRangeDirty = true,
            BonusRangePlayerID = -1,
        };
    end
    return ExposedMembers.MPPack_RangeCache;
end

function RangeCommon_EnsureReplacesMap()
    local state = GetSharedState();
    if state.ReplacesMapBuilt then
        return state;
    end
    state.ReplacesMapBuilt = true;
    local results = DB.Query("SELECT CivUniqueDistrictType, ReplacesDistrictType FROM DistrictReplaces");
    if results then
        for _, row in ipairs(results) do
            state.UniqueToBase[row.CivUniqueDistrictType] = row.ReplacesDistrictType;
            if state.BonusDistricts[row.ReplacesDistrictType] then
                state.BonusDistricts[row.CivUniqueDistrictType] = true;
            end
        end
    end
    state.BonusDistrictsBuilt = true;
    return state;
end

function RangeCommon_GetUniqueToBaseMap()
    local state = RangeCommon_EnsureReplacesMap();
    return state.UniqueToBase;
end

function RangeCommon_HasRegionalRangeBonusDistrict(districtType:string)
    if districtType == nil or districtType == "" then
        return false;
    end
    local state = RangeCommon_EnsureReplacesMap();
    return state.BonusDistricts[districtType] == true;
end

function RangeCommon_GetBuildingRange(buildingType:string)
    if buildingType == nil or buildingType == "" then
        return 0;
    end
    local state = GetSharedState();
    if state.RangeByType[buildingType] ~= nil then
        return state.RangeByType[buildingType];
    end

    local customRange = CUSTOM_RANGE_OVERRIDES[buildingType];
    if customRange and customRange > 0 then
        state.RangeByType[buildingType] = customRange;
        return customRange;
    end

    local maxRange = 0;
    local building = GameInfo.Buildings[buildingType];
    if building and building.RegionalRange then
        local regionalRange = tonumber(building.RegionalRange);
        if regionalRange and regionalRange > maxRange and regionalRange < 99 then
            maxRange = regionalRange;
        end
    end

    state.RangeByType[buildingType] = maxRange;
    return maxRange;
end

function RangeCommon_GetDistrictRange(districtType:string)
    if districtType == nil or districtType == "" then
        return 0;
    end
    local state = RangeCommon_EnsureReplacesMap();
    if state.RangeByType[districtType] ~= nil then
        return state.RangeByType[districtType];
    end

    local customRange = CUSTOM_RANGE_OVERRIDES[districtType];
    if customRange and customRange > 0 then
        state.RangeByType[districtType] = customRange;
        return customRange;
    end

    local queryDistrict = state.UniqueToBase[districtType] or districtType;
    local maxRange = 0;
    for building in GameInfo.Buildings() do
        if building.PrereqDistrict == queryDistrict then
            local rng = RangeCommon_GetBuildingRange(building.BuildingType);
            if rng > maxRange then
                maxRange = rng;
            end
        end
    end

    state.RangeByType[districtType] = maxRange;
    return maxRange;
end

function RangeCommon_MarkBonusDirty()
    local state = GetSharedState();
    state.BonusRangeDirty = true;
end

function RangeCommon_GetRegionalRangeBonus(playerID:number)
    if playerID == nil or playerID < 0 then
        return 0;
    end
    local state = GetSharedState();
    if (not state.BonusRangeDirty) and state.BonusRangePlayerID == playerID then
        return state.BonusRange;
    end

    state.BonusRangeDirty = false;
    state.BonusRangePlayerID = playerID;
    state.BonusRange = 0;

    local allModifiers = GameEffects.GetModifiers();
    if allModifiers then
        for _, modID in ipairs(allModifiers) do
            if GameEffects.GetModifierActive == nil or GameEffects.GetModifierActive(modID) then
                local modDef = GameEffects.GetModifierDefinition(modID);
                if modDef and modDef.Id and REGIONAL_RANGE_BONUS_MODIFIERS[modDef.Id] then
                    local owner = GameEffects.GetModifierOwner(modID);
                    if GameEffects.GetObjectsPlayerId(owner) == playerID then
                        state.BonusRange = REGIONAL_RANGE_BONUS_AMOUNT;
                        break;
                    end
                end
            end
        end
    end
    return state.BonusRange;
end

function RangeCommon_CalcHexScreenSize(plotX:number, plotY:number, screenW:number, scale:number)
    local sx = UI.GetNormalizedScreenPosFromPlotCoord(plotX, plotY);
    local sx2 = UI.GetNormalizedScreenPosFromPlotCoord(plotX + 1, plotY);
    if sx and sx2 and screenW then
        local dx = math.abs(sx2 - sx);
        -- Guard against map wrap-around seam jump
        if dx > 0.25 and plotX > 0 then
            local sxPrev = UI.GetNormalizedScreenPosFromPlotCoord(plotX - 1, plotY);
            if sxPrev then
                dx = math.abs(sx - sxPrev);
            end
        end
        if dx > 0 and dx <= 0.25 then
            local size = math.floor(dx * screenW * scale + 0.5);
            return math.max(16, math.min(512, size));
        end
    end
    return DEFAULT_HEX_SIZE;
end

function RangeCommon_GetHexesInRange(plotX:number, plotY:number, range:number)
    local hexes = {};
    local hexSet = {};
    if range <= 0 then
        return hexes;
    end

    local centerPlot = Map.GetPlot(plotX, plotY);
    if centerPlot then
        local centerIndex = centerPlot:GetIndex();
        table.insert(hexes, centerIndex);
        hexSet[centerIndex] = true;
    end

    for ring = 1, range do
        local ringPlots = Map.GetNeighborPlots(plotX, plotY, ring);
        if ringPlots then
            for _, plot in ipairs(ringPlots) do
                if plot then
                    local plotIndex = plot:GetIndex();
                    if not hexSet[plotIndex] then
                        table.insert(hexes, plotIndex);
                        hexSet[plotIndex] = true;
                    end
                end
            end
        end
    end

    return hexes;
end

function RangeCommon_Cleanup()
    ExposedMembers.MPPack_RangeCache = nil;
end
