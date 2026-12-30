-- ===========================================================================
-- MP_QoL_Pack — [P1-C4] Spy Level > 4 Display Fix (EspionagePopup)
-- Pure incremental ReplaceUIScript hook.
-- Fixes promotion popup showing spies at level 5+ as "Recruit".
-- ===========================================================================

local MPPack_EspPopupFiles = {
	"EspionagePopup_Expansion2.lua",
	"EspionagePopup_Expansion1.lua",
	"EspionagePopup.lua",
};
for _, file in ipairs(MPPack_EspPopupFiles) do
	include(file);
	if GetSpyRankNameByLevel ~= nil or Initialize ~= nil then
		break;
	end
end

local MPPack_BaseGetSpyRankNameByLevel = GetSpyRankNameByLevel;

function GetSpyRankNameByLevel(level:number)
	if level ~= nil and level >= 4 then
		return "LOC_ESPIONAGE_LEVEL_4_NAME";
	end
	if MPPack_BaseGetSpyRankNameByLevel ~= nil then
		return MPPack_BaseGetSpyRankNameByLevel(level);
	end
	if level == 3 then
		return "LOC_ESPIONAGE_LEVEL_3_NAME";
	elseif level == 2 then
		return "LOC_ESPIONAGE_LEVEL_2_NAME";
	else
		return "LOC_ESPIONAGE_LEVEL_1_NAME";
	end
end
