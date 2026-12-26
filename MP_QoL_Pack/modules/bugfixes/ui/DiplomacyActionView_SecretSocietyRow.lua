-- ===========================================================================
-- MP_QoL_Pack — [P0-C2] Secret Societies Diplomacy Row Visibility Fix
-- Fixes vanilla bug where DiplomacyActionView_SecretSocietyRow checked
-- pSelectedPlayer:GetGovernors():IsAwareOfSecretSociety() instead of
-- pLocalPlayer:GetGovernors():IsAwareOfSecretSociety(), leaking undiscovered
-- Secret Societies in multiplayer diplomacy screens.
-- ===========================================================================

function Refresh(selectedPlayerID:number)
	local pSelectedPlayer:table = Players[selectedPlayerID];
	if pSelectedPlayer == nil then
		return;
	end
	local pSelectedPlayerGovs:table = pSelectedPlayer:GetGovernors();
	if pSelectedPlayerGovs == nil then
		return;
	end

	local eSecretSociety:number = pSelectedPlayerGovs:GetSecretSociety();
	if eSecretSociety ~= nil and eSecretSociety ~= -1 then
		local localPlayerID:number = Game.GetLocalPlayer();
		local pLocalPlayer:table = (localPlayerID ~= PlayerTypes.NONE) and Players[localPlayerID] or nil;
		local pLocalPlayerGovs:table = (pLocalPlayer ~= nil) and pLocalPlayer:GetGovernors() or nil;

		if pLocalPlayerGovs ~= nil and pLocalPlayerGovs:IsAwareOfSecretSociety(eSecretSociety) then
			local kSocietyDef:table = GameInfo.SecretSocieties[eSecretSociety];
			if kSocietyDef ~= nil then
				Controls.SecretSocietyIcon:SetText(kSocietyDef.IconString or "");
				Controls.SecretSocietyText:SetText(Locale.Lookup(kSocietyDef.Name));
				Controls.SecretSocietyText:SetToolTipString("");
			end
		else
			Controls.SecretSocietyIcon:SetText("");
			Controls.SecretSocietyText:SetText(Locale.Lookup("LOC_SECRETSOCIETY_DIPLO_UNKNOWN_NAME"));
			Controls.SecretSocietyText:SetToolTipString(Locale.Lookup("LOC_SECRETSOCIETY_DIPLO_UNKNOWN_DESCRIPTION"));
		end
	else
		Controls.SecretSocietyIcon:SetText("");
		Controls.SecretSocietyText:SetText(Locale.Lookup("LOC_SECRETSOCIETY_DIPLO_NONE_NAME"));
		Controls.SecretSocietyText:SetToolTipString("");
	end
end

-- ===========================================================================
local function OnShutdown()
	LuaEvents.DiploScene_RefreshOverviewRows.Remove(Refresh);
end

-- ===========================================================================
function Initialize()
	ContextPtr:SetAutoSize(true);
	ContextPtr:SetShutdown(OnShutdown);

	LuaEvents.DiploScene_RefreshOverviewRows.Add(Refresh);
end
Initialize();
