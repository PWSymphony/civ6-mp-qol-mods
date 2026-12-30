-- ===========================================================================
-- MP_QoL_Pack — [P1-C4] Spy Level > 4 Display Fix (EspionageChooser)
-- Pure incremental ReplaceUIScript hook.
-- Fixes spy assignment chooser showing spies at level 5+ as "Recruit".
-- ===========================================================================

local MPPack_EspChooserFiles = {
	"EspionageChooser_Expansion2.lua",
	"EspionageChooser_Expansion1.lua",
	"EspionageChooser.lua",
};
for _, file in ipairs(MPPack_EspChooserFiles) do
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
