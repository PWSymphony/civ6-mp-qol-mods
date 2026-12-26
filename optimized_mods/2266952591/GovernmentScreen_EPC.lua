-- ===========================================================================
--  Extended Policy Cards (MP Optimized ReplaceUIScript Hook)
--  Inherits the live game's native GovernmentScreen.lua instead of
--  overwriting it with a stale 2018 copy, and fixes the hardcoded Player 0
--  bug by passing Game.GetLocalPlayer() to Better Report Screen's RMA.
-- ===========================================================================

local files = {
    "GovernmentScreen_Expansion2.lua",
    "GovernmentScreen_Expansion1.lua",
    "GovernmentScreen.lua",
};

for _, file in ipairs(files) do
    include(file);
    if RealizePolicyCard then
        print("EPC: Loaded base " .. file);
        break;
    end
end

local isBRSActive:boolean = Modding.IsModActive("6f2888d4-79dc-415f-a8ff-f9d81d7afb53");
local BASE_RealizePolicyCard = RealizePolicyCard;

function RealizePolicyCard(cardInstance:table, policyType:string)
    if BASE_RealizePolicyCard then
        BASE_RealizePolicyCard(cardInstance, policyType);
    end

    if cardInstance == nil or cardInstance.EffectContainer == nil then
        return;
    end

    local localPlayerID:number = Game.GetLocalPlayer();
    local RMA = ExposedMembers and ExposedMembers.RMA or nil;

    if isBRSActive and RMA ~= nil and RMA.CalculateModifierEffect ~= nil and localPlayerID ~= -1 then
        local policyEffect = RMA.CalculateModifierEffect("Policy", policyType, localPlayerID, nil, nil);
        if policyEffect ~= nil and policyEffect ~= "" then
            cardInstance.EffectContainer:SetHide(false);
            if cardInstance.Effect then
                cardInstance.Effect:SetText(policyEffect);
                cardInstance.Effect:SetToolTipString(policyEffect);
            end
            local policyInfo = GameInfo.Policies[policyType];
            if policyInfo and cardInstance.Draggable then
                local cardName = Locale.Lookup(policyInfo.Name);
                local cardDesc = Locale.Lookup(policyInfo.Description);
                cardInstance.Draggable:SetToolTipString(cardName .. "[NEWLINE][NEWLINE]" .. cardDesc .. "[NEWLINE][NEWLINE]" .. policyEffect);
            end
            return;
        end
    end

    cardInstance.EffectContainer:SetHide(true);
end
