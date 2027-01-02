-- ===========================================================================
-- MP_QoL_Pack — [P0-C1] City Banner Instant Refresh Fix
-- Pure incremental ReplaceUIScript hook for CityBannerManager.
-- Fixes vanilla UI bug where managing citizens, swapping tiles, chopping
-- features, harvesting resources, or changing improvements leaves the map
-- City Banner displaying stale population growth and production turn counts
-- until the next turn.
-- ===========================================================================

-- Load the active top-level CityBannerManager (Base / XP1 / XP2 resolved by the VFS).
-- Its tail runs include("CityBannerManager_", true), which loads every mode/DLC add-on
-- (Barbarian Clans, Pirates, ...) AFTER the base functions exist and BEFORE Initialize().
-- Do NOT include those add-on files manually: they cache base functions / CityBanner
-- at load time and crash (CityBanner == nil) or get applied in the wrong order.
include("CityBannerManager");

local MPPack_BaseCityBannerShutdown = OnShutdown;

-- ===========================================================================
local function MPPack_RefreshCityBannerStats(playerID:number, cityID:number)
	if playerID == nil or cityID == nil then
		return;
	end
	local localPlayerID:number = Game.GetLocalPlayer();
	if localPlayerID == PlayerTypes.NONE or playerID ~= localPlayerID then
		return;
	end
	if GetCityBanner ~= nil then
		local banner = GetCityBanner(playerID, cityID);
		if banner ~= nil and banner.UpdateStats ~= nil then
			banner:UpdateStats();
			return;
		end
	end
	if UpdateStats ~= nil then
		UpdateStats(playerID, cityID);
	end
end

-- ===========================================================================
local function MPPack_RefreshBannerForPlot(plotX:number, plotY:number)
	if plotX == nil or plotY == nil then
		return;
	end
	local localPlayerID:number = Game.GetLocalPlayer();
	if localPlayerID == PlayerTypes.NONE then
		return;
	end
	local pPlot = Map.GetPlot(plotX, plotY);
	if pPlot == nil or pPlot:GetOwner() ~= localPlayerID then
		return;
	end
	local pCity = Cities.GetPlotPurchaseCity(pPlot);
	if pCity ~= nil and pCity:GetOwner() == localPlayerID then
		MPPack_RefreshCityBannerStats(localPlayerID, pCity:GetID());
	end
end

-- ===========================================================================
local function MPPack_OnCityWorkerChanged(playerID:number, cityID:number, plotX:number, plotY:number)
	MPPack_RefreshCityBannerStats(playerID, cityID);
end

-- ===========================================================================
local function MPPack_OnCityTileOwnershipChanged(playerID:number, cityID:number)
	MPPack_RefreshCityBannerStats(playerID, cityID);
end

-- ===========================================================================
local function MPPack_OnFeatureRemovedFromMap(plotX:number, plotY:number)
	MPPack_RefreshBannerForPlot(plotX, plotY);
end

-- ===========================================================================
local function MPPack_OnResourceRemovedFromMap(plotX:number, plotY:number, resourceType:number)
	MPPack_RefreshBannerForPlot(plotX, plotY);
end

-- ===========================================================================
local function MPPack_OnImprovementChanged(plotX:number, plotY:number)
	MPPack_RefreshBannerForPlot(plotX, plotY);
end

-- ===========================================================================
function OnShutdown()
	Events.CityWorkerChanged.Remove(MPPack_OnCityWorkerChanged);
	Events.CityTileOwnershipChanged.Remove(MPPack_OnCityTileOwnershipChanged);
	Events.FeatureRemovedFromMap.Remove(MPPack_OnFeatureRemovedFromMap);
	Events.ResourceRemovedFromMap.Remove(MPPack_OnResourceRemovedFromMap);
	Events.ImprovementAddedToMap.Remove(MPPack_OnImprovementChanged);
	Events.ImprovementRemovedFromMap.Remove(MPPack_OnImprovementChanged);
	if Events.ImprovementChanged ~= nil then
		Events.ImprovementChanged.Remove(MPPack_OnImprovementChanged);
	end

	if MPPack_BaseCityBannerShutdown ~= nil then
		MPPack_BaseCityBannerShutdown();
	end
end

-- ===========================================================================
local function MPPack_InitCityBannerFix()
	ContextPtr:SetShutdown(OnShutdown);

	Events.CityWorkerChanged.Add(MPPack_OnCityWorkerChanged);
	Events.CityTileOwnershipChanged.Add(MPPack_OnCityTileOwnershipChanged);
	Events.FeatureRemovedFromMap.Add(MPPack_OnFeatureRemovedFromMap);
	Events.ResourceRemovedFromMap.Add(MPPack_OnResourceRemovedFromMap);
	Events.ImprovementAddedToMap.Add(MPPack_OnImprovementChanged);
	Events.ImprovementRemovedFromMap.Add(MPPack_OnImprovementChanged);
	if Events.ImprovementChanged ~= nil then
		Events.ImprovementChanged.Add(MPPack_OnImprovementChanged);
	end
end

MPPack_InitCityBannerFix();
