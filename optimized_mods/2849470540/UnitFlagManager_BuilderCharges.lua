-- =================================================================================
-- Better Builder Charges Tracking (MP Hardened)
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

function OnUnitChargesChanged(playerID, unitID)
    local flagInstance = GetUnitFlag(playerID, unitID);
    if flagInstance ~= nil then
        flagInstance:UpdatePromotions();
    end
end

function UnitFlag.UpdatePromotions(self)
    local unit = self and self:GetUnit() or nil;
    if unit ~= nil then
        local unitTypeIndex = unit:GetUnitType();
        if unitTypeIndex ~= nil and unitTypeIndex ~= -1 then
            local unitInfo = GameInfo.Units[unitTypeIndex];
            if unitInfo ~= nil and (unitInfo.UnitType == "UNIT_BUILDER" or unitInfo.UnitType == "UNIT_MILITARY_ENGINEER") then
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
            end
        end
    end
    if BASE_UpdatePromotions then
        BASE_UpdatePromotions(self);
    end
end

function Subscribe()
    if BASE_Subscribe then
        BASE_Subscribe();
    end
    Events.UnitChargesChanged.Add(OnUnitChargesChanged);
end

function Unsubscribe()
    Events.UnitChargesChanged.Remove(OnUnitChargesChanged);
    if BASE_Unsubscribe then
        BASE_Unsubscribe();
    end
end
