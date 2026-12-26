print("Loading ReportsListLoader.lua from ReportsList Loader 1.1 (MP Optimized)");
-- ===========================================================================
-- ReportsList Loader (Pure Lua - Zero Database Modifications)
-- ===========================================================================

include("ReportsList");

local bIsRiseAndFall:boolean    = Modding.IsModActive("1B28771A-C749-434B-9053-D1380C553DE9");
local bIsGatheringStorm:boolean = Modding.IsModActive("4873eb62-8ccc-4574-b784-dda455e74e68");

local m_ReportButtonIM:table = InstanceManager:new("ReportButtonInstance", "Button");

local BUILTIN_REPORTS:table = {
	{ ReportType = "REPORT_EMPIRE_YIELDS",      ButtonLabel = "LOC_PARTIALSCREEN_REPORTS_YIELDS",    LuaEvent = "ReportsList_OpenYields",          StackID = "EmpireReportsStack", SortOrder = 110, RequiresXP1 = false, RequiresXP2 = false, GameCapability = nil },
	{ ReportType = "REPORT_EMPIRE_RESOURCES",   ButtonLabel = "LOC_PARTIALSCREEN_REPORTS_RESOURCES", LuaEvent = "ReportsList_OpenResources",       StackID = "EmpireReportsStack", SortOrder = 120, RequiresXP1 = false, RequiresXP2 = false, GameCapability = nil },
	{ ReportType = "REPORT_EMPIRE_CITY_STATUS", ButtonLabel = "LOC_HUD_REPORTS_TAB_CITIES",          LuaEvent = "ReportsList_OpenCityStatus",      StackID = "EmpireReportsStack", SortOrder = 130, RequiresXP1 = false, RequiresXP2 = false, GameCapability = nil },
	{ ReportType = "REPORT_EMPIRE_GOSSIP",      ButtonLabel = "LOC_PARTIALSCREEN_REPORTS_GOSSIP",    LuaEvent = "ReportsList_OpenGossip",          StackID = "EmpireReportsStack", SortOrder = 135, RequiresXP1 = false, RequiresXP2 = false, GameCapability = "CAPABILITY_GOSSIP_REPORT" },
	{ ReportType = "REPORT_EMPIRE_DEALS",       ButtonLabel = "LOC_HUD_REPORTS_TAB_DEALS",           LuaEvent = "ReportsList_OpenDeals",           StackID = "EmpireReportsStack", SortOrder = 140, RequiresXP1 = false, RequiresXP2 = false, GameCapability = nil },
	{ ReportType = "REPORT_EMPIRE_UNITS",       ButtonLabel = "LOC_HUD_REPORTS_TAB_UNITS",           LuaEvent = "ReportsList_OpenUnits",           StackID = "EmpireReportsStack", SortOrder = 150, RequiresXP1 = false, RequiresXP2 = false, GameCapability = nil },
	{ ReportType = "REPORT_EMPIRE_POLICIES",    ButtonLabel = "LOC_HUD_REPORTS_TAB_POLICIES",        LuaEvent = "ReportsList_OpenPolicies",        StackID = "EmpireReportsStack", SortOrder = 160, RequiresXP1 = false, RequiresXP2 = false, GameCapability = nil },
	{ ReportType = "REPORT_EMPIRE_MINORS",      ButtonLabel = "LOC_HUD_REPORTS_TAB_MINORS",          LuaEvent = "ReportsList_OpenMinors",          StackID = "EmpireReportsStack", SortOrder = 170, RequiresXP1 = false, RequiresXP2 = false, GameCapability = nil },
	{ ReportType = "REPORT_EMPIRE_CITIES2",     ButtonLabel = "LOC_HUD_REPORTS_TAB_CITIES2",         LuaEvent = "ReportsList_OpenCities2",         StackID = "EmpireReportsStack", SortOrder = 180, RequiresXP1 = false, RequiresXP2 = true,  GameCapability = nil },
	{ ReportType = "REPORT_GLOBAL_RESOURCES",   ButtonLabel = "LOC_PARTIALSCREEN_REPORTS_RESOURCES", LuaEvent = "GlobalReportsList_OpenResources", StackID = "GlobalReportsStack", SortOrder = 510, RequiresXP1 = false, RequiresXP2 = false, GameCapability = "CAPABILITY_DIPLOMACY_DEALS" },
};

function LateInitialize()
	m_ReportButtonIM:ResetInstances();

	local byType:table = {};
	local tReports:table = {};

	for _, report in ipairs(BUILTIN_REPORTS) do
		byType[report.ReportType] = report;
	end

	-- Merge any third-party mod entries if another mod created RLLReports in DB.
	if GameInfo.RLLReports ~= nil then
		for report in GameInfo.RLLReports() do
			if byType[report.ReportType] == nil then
				byType[report.ReportType] = report;
			end
		end
	end

	for _, report in pairs(byType) do
		local bAdd:boolean = true;
		if report.RequiresXP1 and not (bIsRiseAndFall or bIsGatheringStorm) then bAdd = false; end
		if report.RequiresXP2 and not bIsGatheringStorm                     then bAdd = false; end
		if report.GameCapability ~= nil and not HasCapability(report.GameCapability) then bAdd = false; end
		if bAdd then table.insert(tReports, report); end
	end

	table.sort(tReports, function(a, b) return a.SortOrder < b.SortOrder; end);
	for _, report in ipairs(tReports) do
		AddReport(report.ButtonLabel, function() Close(); LuaEvents[report.LuaEvent](); end, Controls[report.StackID]);
	end
end

print("OK loaded ReportsListLoader.lua (MP Optimized)");
