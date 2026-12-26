include("qd_utils");

-- ===========================================================================
--  Quick Deals - Launch Button & Pure-UI Alert Badge (MP Safe)
--  Replaces GameplayScript cache + NotificationManager with local UI state
--  and top-bar badge alert indicator.
-- ===========================================================================

local MAX_TT_LINES = 5;

local m_LaunchButtonInstance = {};
local m_LaunchPinInstance = {};
local m_IsButtonAttached = false;
local m_BadgeEnabled = true;

-- Pure local UI cache keyed by playerId (no ExposedMembers, no GameplayScript).
local m_CachedSellableDeals = {};
local m_CachedBuyableDeals = {};

function ToggleDealPopup()
    LuaEvents.QD_ToggleDealPopup();
end

function AttachLaunchButton()
    if m_IsButtonAttached then return; end
    local buttonStack = ContextPtr:LookUpControl("/InGame/LaunchBar/ButtonStack");
    if buttonStack == nil then return; end

    ContextPtr:BuildInstanceForControl("LaunchBarItem", m_LaunchButtonInstance, buttonStack);
    m_LaunchButtonInstance.LaunchItemButton:RegisterCallback(Mouse.eLClick, ToggleDealPopup);
    m_LaunchButtonInstance.LaunchItemIcon:SetTexture(IconManager:FindIconAtlas("ICON_NOTIFICATION_QUICK_DEAL", 36));

    ContextPtr:BuildInstanceForControl("LaunchBarPinInstance", m_LaunchPinInstance, buttonStack);

    buttonStack:CalculateSize();

    local backing = ContextPtr:LookUpControl("/InGame/LaunchBar/LaunchBacking");
    if backing then
        backing:SetSizeX(buttonStack:GetSizeX() + 116);
    end

    local backingTile = ContextPtr:LookUpControl("/InGame/LaunchBar/LaunchBackingTile");
    if backingTile then
        backingTile:SetSizeX(buttonStack:GetSizeX() - 20);
    end

    LuaEvents.LaunchBar_Resize(buttonStack:GetSizeX());
    m_IsButtonAttached = true;
end

function SetAlertBadge(visible:boolean, tooltipStr:string)
    if m_LaunchButtonInstance == nil or m_LaunchButtonInstance.AlertIndicator == nil then
        return;
    end
    m_LaunchButtonInstance.AlertIndicator:SetHide(not visible);
    if visible and tooltipStr and tooltipStr ~= "" then
        local title = Locale.Lookup("LOC_QD_NEW_DEALS_AVAILABLE");
        m_LaunchButtonInstance.AlertIndicator:SetToolTipString(title .. "[NEWLINE]" .. tooltipStr);
        m_LaunchButtonInstance.LaunchItemButton:SetToolTipString(Locale.Lookup("LOC_QD_NAME") .. "[NEWLINE][NEWLINE]" .. title .. "[NEWLINE]" .. tooltipStr);
    else
        m_LaunchButtonInstance.AlertIndicator:LocalizeAndSetToolTip("LOC_QD_NEW_DEALS_AVAILABLE");
        m_LaunchButtonInstance.LaunchItemButton:LocalizeAndSetToolTip("LOC_QD_NAME");
    end
end

function CheckAvailableDeals()
    local playerId = Game.GetLocalPlayer();
    if playerId == -1 then return; end
    local player = Players[playerId];
    if player == nil or not player:IsTurnActive() then return; end

    local cachedSellableDeals = m_CachedSellableDeals[playerId] or {};
    local cachedBuyableDeals = m_CachedBuyableDeals[playerId] or {};
    local updatedSellableDeals = {};
    local updatedBuyableDeals = {};

    local allSellableTTLines = {};
    local allBuyableTTLines = {};
    local playerDiplomacy = player:GetDiplomacy();
    local allPlayers = PlayerManager.GetAliveMajors();

    for _, otherPlayer in ipairs(allPlayers) do
        local otherPlayerId = otherPlayer:GetID();
        if otherPlayerId ~= playerId and otherPlayer:IsAI()
            and playerDiplomacy:HasMet(otherPlayerId)
            and not playerDiplomacy:IsAtWarWith(otherPlayerId) then
            -- Check sellable deals (read-only query, no diplomacy session opened).
            local oldSellableDeals = cachedSellableDeals[otherPlayerId] or {};
            local newSellableDeals = GetAvailableDeals(playerId, otherPlayerId);
            updatedSellableDeals[otherPlayerId] = newSellableDeals;
            local diffSellableDeals = GetDiffDeals(oldSellableDeals, newSellableDeals);
            local sellableTTLines = GetDealsToolTips(otherPlayerId, diffSellableDeals, true);
            for _, line in ipairs(sellableTTLines) do
                table.insert(allSellableTTLines, line);
            end
            -- Check buyable deals.
            local oldBuyableDeals = cachedBuyableDeals[otherPlayerId] or {};
            local newBuyableDeals = GetAvailableDeals(otherPlayerId, playerId);
            updatedBuyableDeals[otherPlayerId] = newBuyableDeals;
            local diffBuyableDeals = GetDiffDeals(oldBuyableDeals, newBuyableDeals);
            local buyableTTLines = GetDealsToolTips(otherPlayerId, diffBuyableDeals, false);
            for _, line in ipairs(buyableTTLines) do
                table.insert(allBuyableTTLines, line);
            end
        end
    end

    m_CachedSellableDeals[playerId] = updatedSellableDeals;
    m_CachedBuyableDeals[playerId] = updatedBuyableDeals;

    if m_BadgeEnabled and (#allSellableTTLines > 0 or #allBuyableTTLines > 0) then
        local ttStr = "";
        if #allSellableTTLines > 0 then
            ttStr = GetToolTipStrFromLines(allSellableTTLines);
        end
        if #allBuyableTTLines > 0 then
            if ttStr ~= "" then
                ttStr = ttStr .. "[NEWLINE]";
            end
            ttStr = ttStr .. GetToolTipStrFromLines(allBuyableTTLines);
        end
        SetAlertBadge(true, ttStr);
    end
end

function GetAvailableDeals(fromPlayerId, toPlayerId)
    local availableDeals = {};
    availableDeals[DealItemTypes.RESOURCES] = {};
    local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, fromPlayerId, toPlayerId);
    if deal == nil then return availableDeals; end

    local possibleResources = DealManager.GetPossibleDealItems(fromPlayerId, toPlayerId, DealItemTypes.RESOURCES, deal);
    if possibleResources ~= nil then
        for _, entry in ipairs(possibleResources) do
            local index = entry.ForType;
            local resourceDesc = GameInfo.Resources[index];
            if resourceDesc ~= nil then
                local toPlayerNeededAmount = ResourceAmountNeeded(toPlayerId, index, false);
                if resourceDesc.ResourceClassType == "RESOURCECLASS_LUXURY"
                    or (not g_IsXP2Active and resourceDesc.ResourceClassType == "RESOURCECLASS_STRATEGIC") then
                    if toPlayerNeededAmount > 0 and HasExtraResource(fromPlayerId, index, entry.MaxAmount) then
                        availableDeals[DealItemTypes.RESOURCES][index] = true;
                    end
                elseif resourceDesc.ResourceClassType == "RESOURCECLASS_STRATEGIC" then
                    if Game.GetLocalPlayer() == fromPlayerId then
                        if toPlayerNeededAmount > 0 then
                            availableDeals[DealItemTypes.RESOURCES][index] = true;
                        end
                    elseif ResourceAmountNeeded(toPlayerId, index, true) > 0 and entry.MaxAmount >= GetStrategicResourceThreshold(index) then
                        availableDeals[DealItemTypes.RESOURCES][index] = true;
                    end
                end
            end
        end
    end
    return availableDeals;
end

function GetDiffDeals(oldDeals, newDeals)
    local diffDeals = {};
    for dealType, items in pairs(newDeals) do
        diffDeals[dealType] = {};
        if oldDeals[dealType] == nil then
            diffDeals[dealType] = items;
        else
            for index in pairs(items) do
                if oldDeals[dealType][index] == nil then
                    diffDeals[dealType][index] = true;
                end
            end
        end
    end
    return diffDeals;
end

function GetDealsToolTips(otherPlayerId, deals, isSell)
    local toolTipLines = {};
    local pConfig = PlayerConfigurations[otherPlayerId];
    if pConfig == nil then return toolTipLines; end
    local youText = Locale.Lookup("LOC_HUD_CITY_YOU");
    local leaderName = Locale.Lookup(pConfig:GetLeaderName());
    for dealType, items in pairs(deals) do
        if dealType == DealItemTypes.RESOURCES then
            for index in pairs(items) do
                local resourceDesc = GameInfo.Resources[index];
                if resourceDesc ~= nil then
                    local resourceStr = "[ICON_" .. resourceDesc.ResourceType .. "]" .. Locale.Lookup(resourceDesc.Name);
                    if isSell then
                        table.insert(toolTipLines, youText .. " [ICON_GoingTo] " .. leaderName .. " " .. resourceStr);
                    else
                        table.insert(toolTipLines, leaderName .. " [ICON_GoingTo] " .. youText .. " " .. resourceStr);
                    end
                end
            end
        end
    end
    return toolTipLines;
end

function GetToolTipStrFromLines(lines)
    local numOfLines = math.min(MAX_TT_LINES, #lines);
    local tempLines = {};
    for i = 1, numOfLines do
        table.insert(tempLines, lines[i]);
    end
    local toolTipStr = table.concat(tempLines, "[NEWLINE]");
    if #lines > MAX_TT_LINES then
        toolTipStr = toolTipStr .. "[NEWLINE]...";
    end
    return toolTipStr;
end

function OnLoadGameViewStateDone()
    AttachLaunchButton();
    -- In singleplayer we can populate the initial badge immediately;
    -- in multiplayer wait for LocalPlayerTurnBegin to avoid touching DealManager mid-sync.
    if not GameConfiguration.IsAnyMultiplayer() then
        CheckAvailableDeals();
    end
end

function OnDealPopupOpened()
    SetAlertBadge(false, "");
end

function OnLocalPlayerTurnBegin()
    CheckAvailableDeals();
end

function OnLocalPlayerChanged()
    SetAlertBadge(false, "");
end

function OnSetBadgeEnabled(enabled:boolean)
    m_BadgeEnabled = (enabled == true);
    if not m_BadgeEnabled then
        SetAlertBadge(false, "");
    end
end

function OnShutdown()
    Events.LoadGameViewStateDone.Remove(OnLoadGameViewStateDone);
    Events.LocalPlayerTurnBegin.Remove(OnLocalPlayerTurnBegin);
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged);
    LuaEvents.QDDealPopup_Opened.Remove(OnDealPopupOpened);
    LuaEvents.QD_SetBadgeEnabled.Remove(OnSetBadgeEnabled);
    if m_IsButtonAttached then
        local buttonStack = ContextPtr:LookUpControl("/InGame/LaunchBar/ButtonStack");
        if buttonStack ~= nil then
            if m_LaunchButtonInstance and m_LaunchButtonInstance.LaunchItemButton then
                buttonStack:DestroyChild(m_LaunchButtonInstance.LaunchItemButton);
            end
            if m_LaunchPinInstance and m_LaunchPinInstance.Pin then
                buttonStack:DestroyChild(m_LaunchPinInstance.Pin);
            end
            buttonStack:CalculateSize();
        end
        m_LaunchButtonInstance = {};
        m_LaunchPinInstance = {};
        m_IsButtonAttached = false;
    end
end

function OnInit(isReload)
    if isReload then
        AttachLaunchButton();
    end
end

function QD_Initialize()
    ContextPtr:SetInitHandler(OnInit);
    ContextPtr:SetShutdown(OnShutdown);

    Events.LoadGameViewStateDone.Add(OnLoadGameViewStateDone);
    Events.LocalPlayerTurnBegin.Add(OnLocalPlayerTurnBegin);
    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged);

    LuaEvents.QDDealPopup_Opened.Add(OnDealPopupOpened);
    LuaEvents.QD_SetBadgeEnabled.Add(OnSetBadgeEnabled);
end

QD_Initialize();
