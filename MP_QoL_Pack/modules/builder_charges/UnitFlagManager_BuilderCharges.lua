-- =================================================================================
-- Better Builder Charges & Vampire Strength Tracking (MP Hardened)
-- Pure UI incremental ReplaceUIScript hook for UnitFlagManager.
--   - Builders & Military Engineers: display remaining build charges (> 0)
--   - Vampires (Secret Societies): always display absorbed adjacent-death
--     combat strength stacks (including 0) + hover tooltip summary.
-- =================================================================================
local files = {
    "UnitFlagManager_BarbarianClansMode.lua",
    "UnitFlagManager.lua",
};

for _, file in ipairs(files) do
    include(file);
    if Initialize then
        print("BuilderCharges: Loading " .. file .. " as base file");
        break;
    end
end

local BASE_Subscribe        = Subscribe;
local BASE_Unsubscribe      = Unsubscribe;
local BASE_UpdatePromotions = UnitFlag.UpdatePromotions;
local BASE_UpdateName       = UnitFlag.UpdateName;

local VAMPIRE_UNIT_INFO     = GameInfo and GameInfo.Units and GameInfo.Units["UNIT_VAMPIRE"] or nil;
local VAMPIRE_UNIT_INDEX    = VAMPIRE_UNIT_INFO and VAMPIRE_UNIT_INFO.Index or nil;
local VAMPIRE_STRENGTH_PROP = "COMBAT_STRENGTH_FOR_VAMPIRISM";
local VAMPIRE_MAX_CHARGES   = 3;

local function GetVampireAbsorbedStacks(unit)
    if unit == nil or unit.GetProperty == nil then
        return 0;
    end
    local val = unit:GetProperty(VAMPIRE_STRENGTH_PROP);
    return math.max(0, math.floor(tonumber(val) or 0));
end

local function RefreshAllVampireFlags()
    if VAMPIRE_UNIT_INDEX == nil or GetUnitFlag == nil then
        return;
    end
    local aliveIDs = PlayerManager and PlayerManager.GetAliveIDs and PlayerManager.GetAliveIDs() or nil;
    if aliveIDs == nil then
        return;
    end
    for _, pid in ipairs(aliveIDs) do
        local pPlayer = Players[pid];
        local pUnits = pPlayer and pPlayer:GetUnits() or nil;
        if pUnits ~= nil then
            for _, pUnit in pUnits:Members() do
                if pUnit ~= nil and pUnit:GetUnitType() == VAMPIRE_UNIT_INDEX then
                    local flagInstance = GetUnitFlag(pid, pUnit:GetID());
                    if flagInstance ~= nil then
                        flagInstance:UpdatePromotions();
                        if flagInstance.UpdateName ~= nil then
                            flagInstance:UpdateName();
                        end
                    end
                end
            end
        end
    end
end

function OnUnitChargesChanged(playerID, unitID)
    local flagInstance = GetUnitFlag(playerID, unitID);
    if flagInstance ~= nil then
        flagInstance:UpdatePromotions();
        if VAMPIRE_UNIT_INDEX ~= nil and flagInstance.UpdateName ~= nil then
            local unit = flagInstance:GetUnit();
            if unit ~= nil and unit:GetUnitType() == VAMPIRE_UNIT_INDEX then
                flagInstance:UpdateName();
            end
        end
    end
end

local function OnVampireStateRefresh()
    RefreshAllVampireFlags();
end

function UnitFlag.UpdatePromotions(self)
    local unit = self and self:GetUnit() or nil;
    if unit ~= nil then
        local unitTypeIndex = unit:GetUnitType();
        if unitTypeIndex ~= nil and unitTypeIndex ~= -1 then
            local unitInfo = GameInfo.Units[unitTypeIndex];
            if unitInfo ~= nil then
                if unitInfo.UnitType == "UNIT_BUILDER" or unitInfo.UnitType == "UNIT_MILITARY_ENGINEER" then
                    local buildCharges = unit:GetBuildCharges();
                    if self.m_Instance and self.m_Instance.UnitNumPromotions and self.m_Instance.Promotion_Flag then
                        if buildCharges > 0 then
                            self.m_Instance.UnitNumPromotions:SetText(buildCharges);
                            self.m_Instance.Promotion_Flag:SetHide(false);
                        else
                            self.m_Instance.Promotion_Flag:SetHide(true);
                        end
                    end
                    return;
                elseif unitInfo.UnitType == "UNIT_VAMPIRE" then
                    local stacks = GetVampireAbsorbedStacks(unit);
                    if self.m_Instance and self.m_Instance.UnitNumPromotions and self.m_Instance.Promotion_Flag then
                        -- Always show absorbed adjacent-death count for Vampires, including 0.
                        self.m_Instance.UnitNumPromotions:SetText(tostring(stacks));
                        self.m_Instance.Promotion_Flag:SetHide(false);
                    end
                    return;
                end
            end
        end
    end
    if BASE_UpdatePromotions then
        BASE_UpdatePromotions(self);
    end
end

if BASE_UpdateName ~= nil then
    function UnitFlag.UpdateName(self)
        BASE_UpdateName(self);
        if VAMPIRE_UNIT_INDEX == nil or self == nil then
            return;
        end
        local unit = self:GetUnit();
        if unit == nil or unit:GetUnitType() ~= VAMPIRE_UNIT_INDEX then
            return;
        end
        if self.m_Instance and self.m_Instance.FlagButton and self.m_Instance.FlagButton.GetToolTipString then
            local stacks = GetVampireAbsorbedStacks(unit);
            local charges = (unit.GetBuildCharges ~= nil) and (tonumber(unit:GetBuildCharges()) or 0) or 0;
            local summary = Locale.Lookup("LOC_MPPACK_VAMP_FLAG_TOOLTIP", stacks, charges, VAMPIRE_MAX_CHARGES);
            local currentTT = self.m_Instance.FlagButton:GetToolTipString() or "";
            if summary ~= "" and string.find(currentTT, summary, 1, true) == nil then
                if currentTT ~= "" then
                    self.m_Instance.FlagButton:SetToolTipString(currentTT .. "[NEWLINE]" .. summary);
                else
                    self.m_Instance.FlagButton:SetToolTipString(summary);
                end
            end
        end
    end
end

function Subscribe()
    if BASE_Subscribe then
        BASE_Subscribe();
    end
    Events.UnitChargesChanged.Add(OnUnitChargesChanged);
    if VAMPIRE_UNIT_INDEX ~= nil then
        Events.UnitKilledInCombat.Add(OnVampireStateRefresh);
        Events.UnitRemovedFromMap.Add(OnVampireStateRefresh);
        Events.Combat.Add(OnVampireStateRefresh);
        Events.LocalPlayerTurnBegin.Add(OnVampireStateRefresh);
        Events.LocalPlayerChanged.Add(OnVampireStateRefresh);
    end
end

function Unsubscribe()
    Events.UnitChargesChanged.Remove(OnUnitChargesChanged);
    if VAMPIRE_UNIT_INDEX ~= nil then
        Events.UnitKilledInCombat.Remove(OnVampireStateRefresh);
        Events.UnitRemovedFromMap.Remove(OnVampireStateRefresh);
        Events.Combat.Remove(OnVampireStateRefresh);
        Events.LocalPlayerTurnBegin.Remove(OnVampireStateRefresh);
        Events.LocalPlayerChanged.Remove(OnVampireStateRefresh);
    end
    if BASE_Unsubscribe then
        BASE_Unsubscribe();
    end
end
