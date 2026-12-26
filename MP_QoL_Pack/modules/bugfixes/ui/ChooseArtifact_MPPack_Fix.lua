-- ===========================================================================
-- MP_QoL_Pack — [P1-C3] ChooseArtifact Cross-Era Warning Fix
-- Pure incremental ReplaceUIScript hook for ChooseArtifact.
-- Highlights when the second artifact choice belongs to a different era than
-- the displayed header era, preventing accidental museum theming mistakes.
-- ===========================================================================

include("ChooseArtifact");

local MPPack_BaseOnOpen = OnOpen;
local MPPack_BaseOnShutdown = OnShutdown;
if MPPack_BaseOnOpen ~= nil then
	LuaEvents.NotificationPanel_OpenArtifactPanel.Remove(MPPack_BaseOnOpen);
end

-- ===========================================================================
function OnOpen()
	if MPPack_BaseOnOpen ~= nil then
		MPPack_BaseOnOpen();
	end
	if ContextPtr:IsHidden() then
		return;
	end
	if Controls.Button2 ~= nil then
		Controls.Button2:SetToolTipString("");
	end

	local localPlayerID:number = Game.GetLocalPlayer();
	if localPlayerID == PlayerTypes.NONE then
		return;
	end
	local localPlayer = Players[localPlayerID];
	if localPlayer == nil then
		return;
	end

	local pkArchaeologist = localPlayer:GetUnits():GetNextExtractingArchaeologist();
	if pkArchaeologist == nil then
		return;
	end

	local kObject = nil;
	if pkArchaeologist.GetArchaeology ~= nil and Game.GetArtifactByIndex ~= nil then
		local pkUnitArchaeology = pkArchaeologist:GetArchaeology();
		if pkUnitArchaeology ~= nil then
			local iIndex = pkUnitArchaeology:GetArtifactIndex();
			if iIndex ~= nil then
				kObject = Game.GetArtifactByIndex(iIndex);
			end
		end
	elseif Game.GetArtifactAtPlot ~= nil then
		local iPlotIndex = Map.GetPlotIndex(pkArchaeologist:GetX(), pkArchaeologist:GetY());
		if iPlotIndex ~= nil then
			kObject = Game.GetArtifactAtPlot(iPlotIndex);
		end
	end

	if kObject == nil then
		return;
	end

	if kObject.ActingPlayerEra ~= kObject.TargetPlayerEra
		and (kObject.Type == 0 or kObject.Type == 3 or kObject.Type == 4)
		and Controls.Button2 ~= nil
		and not Controls.Button2:IsHidden()
	then
		local eraInfo = GameInfo.Eras[kObject.TargetPlayerEra];
		if eraInfo ~= nil then
			local targetEra:string = Locale.Lookup(eraInfo.Name);
			local curText:string = Controls.Button2:GetText() or "";
			Controls.Button2:SetText(curText .. " [ICON_New]");
			Controls.Button2:SetToolTipString(
				Locale.Lookup("LOC_MPPACK_CHOOSE_ARTIFACT_DIFF_ERA", "[COLOR_Red]" .. targetEra .. "[ENDCOLOR]")
			);
		end
	end
end

-- ===========================================================================
local function MPPack_OnShutdown()
	LuaEvents.NotificationPanel_OpenArtifactPanel.Remove(OnOpen);
	if MPPack_BaseOnShutdown ~= nil then
		MPPack_BaseOnShutdown();
	end
end

ContextPtr:SetShutdown(MPPack_OnShutdown);
LuaEvents.NotificationPanel_OpenArtifactPanel.Add(OnOpen);
