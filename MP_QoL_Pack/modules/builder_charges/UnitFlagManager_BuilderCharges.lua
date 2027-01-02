-- =================================================================================
-- Better Builder Charges & Vampire Strength Tracking (MP Hardened)
-- Pure UI incremental ReplaceUIScript hook for UnitFlagManager.
--   - Builders & Military Engineers: display remaining build charges (> 0)
--   - Vampires (Secret Societies): always display absorbed adjacent-death
--     combat strength stacks (including 0) + hover tooltip summary.
--   - Maintains an O(1)-checked active Vampire registry so combat/death events
--     never perform full-map unit scans when no Vampires exist.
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

local VAMPIRE_UNIT_INFO          = GameInfo and GameInfo.Units and GameInfo.Units["UNIT_VAMPIRE"] or nil;
local VAMPIRE_UNIT_INDEX         = VAMPIRE_UNIT_INFO and VAMPIRE_UNIT_INFO.Index or nil;
local VAMPIRE_STRENGTH_PROP      = "COMBAT_STRENGTH_FOR_VAMPIRISM";
local VAMPIRE_BARB_STRENGTH_PROP = "COMBAT_STRENGTH_FOR_VAMPIRISM_BARB";
local VAMPIRE_BARB_STRENGTH_CAP  = 10;
local VAMPIRE_MAX_CHARGES        = 3;

-- Lightweight registry of active Vampires: m_TrackedVampires[playerID][unitID] = true
local m_TrackedVampires     = {};
local m_TrackedCount        = 0;

local function TrackVampire(playerID, unitID)
    if playerID == nil or unitID == nil then return; end
    local bucket = m_TrackedVampires[playerID];
    if bucket == nil then
        bucket = {};
        m_TrackedVampires[playerID] = bucket;
    end
    if not bucket[unitID] then
        bucket[unitID] = true;
        m_TrackedCount = m_TrackedCount + 1;
    end
end

local function UntrackVampire(playerID, unitID)
    if playerID == nil or unitID == nil then return; end
    local bucket = m_TrackedVampires[playerID];
    if bucket ~= nil and bucket[unitID] then
        bucket[unitID] = nil;
        m_TrackedCount = math.max(0, m_TrackedCount - 1);
    end
end

local function RebuildVampireRegistry()
    m_TrackedVampires = {};
    m_TrackedCount = 0;
    if VAMPIRE_UNIT_INDEX == nil then return; end
    local aliveIDs = PlayerManager and PlayerManager.GetAliveIDs and PlayerManager.GetAliveIDs() or nil;
    if aliveIDs == nil then return; end
    for _, pid in ipairs(aliveIDs) do
        local pPlayer = Players[pid];
        local pUnits = pPlayer and pPlayer:GetUnits() or nil;
        if pUnits ~= nil then
            for _, pUnit in pUnits:Members() do
                if pUnit ~= nil and pUnit:GetUnitType() == VAMPIRE_UNIT_INDEX then
                    TrackVampire(pid, pUnit:GetID());
                end
            end
        end
    end
end

local function GetVampireAbsorbedStacks(unit)
    if unit == nil or unit.GetProperty == nil then
        return 0;
    end
    local nonBarb = math.max(0, math.floor(tonumber(unit:GetProperty(VAMPIRE_STRENGTH_PROP)) or 0));
    local barb = math.min(VAMPIRE_BARB_STRENGTH_CAP, math.max(0, math.floor(tonumber(unit:GetProperty(VAMPIRE_BARB_STRENGTH_PROP)) or 0)));
    return nonBarb + barb;
end

local function RefreshTrackedVampireFlags()
    if VAMPIRE_UNIT_INDEX == nil or m_TrackedCount <= 0 or GetUnitFlag == nil then
        return;
    end
    for pid, bucket in pairs(m_TrackedVampires) do
        for uid, _ in pairs(bucket) do
            local flagInstance = GetUnitFlag(pid, uid);
            if flagInstance ~= nil then
                flagInstance:UpdatePromotions();
                if flagInstance.UpdateName ~= nil then
                    flagInstance:UpdateName();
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
                TrackVampire(playerID, unitID);
                flagInstance:UpdateName();
            end
        end
    end
end

local function OnUnitAddedToMapForVampire(playerID, unitID)
    if VAMPIRE_UNIT_INDEX == nil then return; end
    local pPlayer = Players[playerID];
    local pUnits = pPlayer and pPlayer:GetUnits() or nil;
    local pUnit = pUnits and pUnits:FindID(unitID) or nil;
    if pUnit ~= nil and pUnit:GetUnitType() == VAMPIRE_UNIT_INDEX then
        TrackVampire(playerID, unitID);
        local flagInstance = GetUnitFlag and GetUnitFlag(playerID, unitID) or nil;
        if flagInstance ~= nil then
            flagInstance:UpdatePromotions();
            if flagInstance.UpdateName ~= nil then
                flagInstance:UpdateName();
            end
        end
    end
end

local function OnUnitRemovedFromMapForVampire(playerID, unitID)
    local pPlayer = Players[playerID];
    local pUnits = pPlayer and pPlayer:GetUnits() or nil;
    local pUnit = pUnits and pUnits:FindID(unitID) or nil;
    -- Vampires retreating to capital at 1 HP remain alive; only untrack if truly removed/dead.
    if pUnit == nil or (pUnit.IsDead ~= nil and pUnit:IsDead()) then
        UntrackVampire(playerID, unitID);
    end
    RefreshTrackedVampireFlags();
end

local function OnVampireDeathRefresh()
    RefreshTrackedVampireFlags();
end

local function OnVampireTurnOrPlayerRefresh()
    RebuildVampireRegistry();
    RefreshTrackedVampireFlags();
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
                    TrackVampire(unit:GetOwner(), unit:GetID());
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
        if self.m_Instance and self.m_Instance.UnitIcon and self.m_Instance.UnitIcon.GetToolTipString then
            local stacks = GetVampireAbsorbedStacks(unit);
            local charges = (unit.GetBuildCharges ~= nil) and math.max(0, math.floor(tonumber(unit:GetBuildCharges()) or 0)) or 0;
            local displayMax = math.max(VAMPIRE_MAX_CHARGES, charges);
            local summary = Locale.Lookup("LOC_MPPACK_VAMP_FLAG_TOOLTIP", stacks, charges, displayMax);
            local currentTT = self.m_Instance.UnitIcon:GetToolTipString() or "";
            if summary ~= "" and string.find(currentTT, summary, 1, true) == nil then
                if currentTT ~= "" then
                    self.m_Instance.UnitIcon:SetToolTipString(currentTT .. "[NEWLINE]" .. summary);
                else
                    self.m_Instance.UnitIcon:SetToolTipString(summary);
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
        RebuildVampireRegistry();
        Events.UnitAddedToMap.Add(OnUnitAddedToMapForVampire);
        Events.UnitRemovedFromMap.Add(OnUnitRemovedFromMapForVampire);
        Events.UnitKilledInCombat.Add(OnVampireDeathRefresh);
        Events.LocalPlayerTurnBegin.Add(OnVampireTurnOrPlayerRefresh);
        Events.LocalPlayerChanged.Add(OnVampireTurnOrPlayerRefresh);
    end
end

function Unsubscribe()
    Events.UnitChargesChanged.Remove(OnUnitChargesChanged);
    if VAMPIRE_UNIT_INDEX ~= nil then
        Events.UnitAddedToMap.Remove(OnUnitAddedToMapForVampire);
        Events.UnitRemovedFromMap.Remove(OnUnitRemovedFromMapForVampire);
        Events.UnitKilledInCombat.Remove(OnVampireDeathRefresh);
        Events.LocalPlayerTurnBegin.Remove(OnVampireTurnOrPlayerRefresh);
        Events.LocalPlayerChanged.Remove(OnVampireTurnOrPlayerRefresh);
        m_TrackedVampires = {};
        m_TrackedCount = 0;
    end
    if BASE_Unsubscribe then
        BASE_Unsubscribe();
    end
end
