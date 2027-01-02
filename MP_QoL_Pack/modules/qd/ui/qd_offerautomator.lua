include("qd_utils");

-- ===========================================================================
--  Quick Deals - Offer Automator (MP Hardened State Machine)
--  Fixes:
--    1. Proper request timer cancellation + generation token (no stale fake callbacks)
--    2. Waits for RequestSession handshake before SendWorkingDeal(ACCEPTED)
--    3. Fixes ContinueMultiTurnGoldUpdate & pending queue arg bugs
--    4. Forces clean abort & session close on LocalPlayerTurnEnd / LocalPlayerChanged
--    5. Safety timeouts on all network diplomacy calls so MP latency never deadlocks
-- ===========================================================================

local JOB_TYPE = {
    FETCH = 1,
    ACCEPT = 2,
    EXCHANGE = 3,
    MTGUPDATE = 4,
};

local m_PlayerId = -1;
local m_IsFetching = false;
local m_IsAccepting = false;
local m_IsExchanging = false;
local m_IsMTGUpdating = false;
local m_AcceptSent = false;

local m_PendingJob = nil;

-- Flags to assist proper popup closing and safe transition to native Deal screen.
local m_AwaitingResponse = nil;
local m_PopupCloseRequested = false;
local m_PendingOpenDealPlayerId = nil;
local m_RequestToken = 0;

-- For AI offer fetch and gold exchange.
local m_AIListToCheck = {};
local m_AISellingType = nil;
local m_AISellingSubType = nil;
local m_MyOfferedItems = {};
local m_AIIndex = 1;

-- For AI offer accept.
local m_MyOfferedItemsInDeal = {};

-- For AI gold exchange.
local m_IsPlayerOTG = false;
local m_MultiTurnGoldFound = false;
local CHECKING_DELTAS = {1000, 100, 10, 1};
local OTG_CHECK_DELTA_INDEX = 1;
for index, value in ipairs(CHECKING_DELTAS) do
    if value < 30 then OTG_CHECK_DELTA_INDEX = index; break; end
end
local m_DeltaIndex = 1;

-- For MTG Update.
local m_IsPlayerMTG = false;
local m_IsGoldExchange = false;
local m_MultiTurnGoldDelta = 0;
local m_GoldRatio = GOLD_RATIO;
local m_ControlInstance = nil;
local MAX_MTG_STEPS = 30;
local m_MTGStepCount = 0;
local m_LastAcceptedGold = {};

local m_Offers = {};

-- ===========================================================================
--  Safe Timer Management (Tokenized & Cancellable)
-- ===========================================================================
function CancelRequestTimer()
    m_RequestToken = m_RequestToken + 1;
    if Controls.RequestTimer then
        Controls.RequestTimer:Stop();
        Controls.RequestTimer:ClearEndCallback();
    end
end

function StartRequestTimer(onTimeout)
    CancelRequestTimer();
    if Controls.RequestTimer == nil then return; end
    local token = m_RequestToken;
    Controls.RequestTimer:SetHide(false);
    Controls.RequestTimer:SetToBeginning();
    Controls.RequestTimer:RegisterEndCallback(function()
        if token ~= m_RequestToken then
            return;
        end
        m_RequestToken = m_RequestToken + 1;
        Controls.RequestTimer:ClearEndCallback();
        if onTimeout then
            onTimeout();
        end
    end);
    Controls.RequestTimer:Play();
end

function IsLocalPlayerTurnActive()
    local localPlayerId = Game.GetLocalPlayer();
    if localPlayerId == -1 or localPlayerId ~= m_PlayerId then
        return false;
    end
    local pPlayer = Players[localPlayerId];
    return pPlayer ~= nil and pPlayer:IsTurnActive();
end

function AbortAllJobs(sessionIdToSkip)
    CancelRequestTimer();
    m_IsFetching = false;
    m_IsAccepting = false;
    m_IsExchanging = false;
    m_IsMTGUpdating = false;
    m_AcceptSent = false;
    m_PendingJob = nil;
    m_AwaitingResponse = nil;
    m_PopupCloseRequested = false;
    m_PendingOpenDealPlayerId = nil;
    CloseAllDiplomacySessions(sessionIdToSkip);
    LuaEvents.QDDealPopup_Closed();
end

-- ===========================================================================
--  Callback for receiving AI's deal responses
-- ===========================================================================
function OnDiplomacyStatement(fromPlayer:number, toPlayer:number, kVariants:table)
    if toPlayer ~= m_PlayerId then return; end
    if not HasJobRunning() then return; end
    if m_AwaitingResponse == nil
        or m_AwaitingResponse.PlayerId ~= fromPlayer
        or m_AwaitingResponse.DealAction ~= kVariants.RespondingToDealAction then
        return;
    end

    -- Real response arrived: immediately stop any pending timeout timer!
    CancelRequestTimer();

    if m_PopupCloseRequested or not IsLocalPlayerTurnActive() then
        m_IsFetching = false;
        m_IsAccepting = false;
        m_IsExchanging = false;
        m_IsMTGUpdating = false;
        m_AcceptSent = false;
        m_PendingJob = nil;
        m_AwaitingResponse = nil;
        FinishPopupClose();
        return;
    end

    local statementTypeName = DiplomacyManager.GetKeyName(kVariants.StatementType);
    if statementTypeName == "MAKE_DEAL" then
        local statementSubTypeName = DiplomacyManager.GetKeyName(kVariants.StatementSubType);
        local lastDealAction = kVariants.RespondingToDealAction;
        if m_IsAccepting then
            if lastDealAction == 0 then
                m_AwaitingResponse = nil;
                ContinueAIOfferAccept(fromPlayer, lastDealAction, kVariants.DealAction, kVariants.SessionID, statementSubTypeName);
            end
        elseif m_IsFetching then
            if lastDealAction == 0 or lastDealAction == DealProposalAction.INSPECT or lastDealAction == DealProposalAction.EQUALIZE then
                m_AwaitingResponse = nil;
                ContinueAIOfferFetch(lastDealAction, kVariants.DealAction, kVariants.SessionID, statementSubTypeName);
            end
        elseif m_IsExchanging then
            if lastDealAction == 0 or lastDealAction == DealProposalAction.INSPECT then
                m_AwaitingResponse = nil;
                ContinueAIGoldExchange(lastDealAction, kVariants.DealAction, kVariants.SessionID, statementSubTypeName);
            end
        elseif m_IsMTGUpdating then
            if lastDealAction == 0 or lastDealAction == DealProposalAction.INSPECT or lastDealAction == DealProposalAction.EQUALIZE then
                m_AwaitingResponse = nil;
                ContinueMultiTurnGoldUpdate(fromPlayer, lastDealAction, kVariants.DealAction, kVariants.SessionID, statementSubTypeName);
            end
        end
    end
end

-- ===========================================================================
--  Job 1: Fetch AI Offers
-- ===========================================================================
function OnStartAIOfferFetch(playerId:number, aiListToCheck:table, myOfferedItems:table, aiSellingType, aiSellingSubType)
    if HasJobRunning() then
        m_PendingJob = {
            Type = JOB_TYPE.FETCH,
            Args = { playerId, aiListToCheck, myOfferedItems, aiSellingType, aiSellingSubType }
        };
        return;
    end
    m_PlayerId = playerId;
    if not IsLocalPlayerTurnActive() then
        LuaEvents.QD_EndAIOfferFetch({});
        return;
    end
    m_IsFetching = true;
    m_AISellingType = aiSellingType;
    m_AISellingSubType = aiSellingSubType;
    m_MyOfferedItems = myOfferedItems;
    m_Offers = {};
    m_AIListToCheck = aiListToCheck or {};
    m_AIIndex = 1;
    ContinueAIOfferFetch();
end

function EndAIOfferFetch()
    CancelRequestTimer();
    m_IsFetching = false;
    if not ProceedPendingJob() then
        LuaEvents.QD_EndAIOfferFetch(m_Offers);
    end
end

function ContinueAIOfferFetch(lastDealAction:number, responseAction, sessionId, statementSubTypeName)
    if not IsLocalPlayerTurnActive() then
        AbortAllJobs();
        return;
    end
    if m_AIIndex > #m_AIListToCheck then
        EndAIOfferFetch();
        return;
    end

    local otherPlayerId = m_AIListToCheck[m_AIIndex];
    if lastDealAction == nil then
        DealManager.ClearWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
        local existSessionId = DiplomacyManager.FindOpenSessionID(m_PlayerId, otherPlayerId);
        if existSessionId ~= nil then
            ContinueAIOfferFetch(0, 0, existSessionId);
        else
            m_AwaitingResponse = { PlayerId = otherPlayerId, DealAction = 0 };
            DiplomacyManager.RequestSession(m_PlayerId, otherPlayerId, "MAKE_DEAL");
            StartRequestTimer(function()
                if m_IsFetching and m_AwaitingResponse and m_AwaitingResponse.PlayerId == otherPlayerId then
                    m_AwaitingResponse = nil;
                    local openSid = DiplomacyManager.FindOpenSessionID(m_PlayerId, otherPlayerId);
                    if openSid ~= nil then DiplomacyManager.CloseSession(openSid); end
                    m_AIIndex = m_AIIndex + 1;
                    ContinueAIOfferFetch();
                end
            end);
        end
    elseif lastDealAction == 0 then
        local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
        if deal then
            if m_AISellingType ~= nil then
                AddAIOfferedItemsToDeal(deal, otherPlayerId);
            else
                AddHumanOfferedItemsToDeal(deal, otherPlayerId);
            end
        end
        SendDealForInspection(deal, otherPlayerId, sessionId);
    elseif lastDealAction == DealProposalAction.INSPECT then
        local itemCountFromLocal = 0;
        local itemCountFromOther = 0;
        local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
        if deal then
            itemCountFromLocal = deal:GetItemCount(m_PlayerId, otherPlayerId);
            itemCountFromOther = deal:GetItemCount(otherPlayerId, m_PlayerId);
        end
        if itemCountFromLocal == 0 and itemCountFromOther == 0 then
            ContinueToNextAIOfferFetch(otherPlayerId, sessionId);
        elseif itemCountFromLocal > 0 and itemCountFromOther > 0 then
            if responseAction == DealProposalAction.ACCEPTED then
                ContinueToNextAIOfferFetch(otherPlayerId, sessionId);
            else
                -- REJECTED or unexpected responseAction: close session and advance so fetch never deadlocks
                if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                m_AIIndex = m_AIIndex + 1;
                ContinueAIOfferFetch();
            end
        else
            m_AwaitingResponse = { PlayerId = otherPlayerId, DealAction = DealProposalAction.EQUALIZE };
            DealManager.SendWorkingDeal(DealProposalAction.EQUALIZE, m_PlayerId, otherPlayerId);
            StartEqualizeRequestTimer(otherPlayerId, sessionId);
        end
    elseif lastDealAction == DealProposalAction.EQUALIZE then
        if responseAction == DealProposalAction.EQUALIZE_FAILED and m_AISellingType == nil then
            local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
            if deal and AddAllAIGoldToDeal(deal, otherPlayerId) then
                SendDealForInspection(deal, otherPlayerId, sessionId);
            else
                ContinueToNextAIOfferFetch(otherPlayerId, sessionId);
            end
        else
            DealManager.CopyIncomingToOutgoingWorkingDeal(m_PlayerId, otherPlayerId);
            ContinueToNextAIOfferFetch(otherPlayerId, sessionId);
        end
    end
end

function ContinueToNextAIOfferFetch(otherPlayerId, sessionId)
    local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
    if deal then
        local offer = GetPlayerOfferInDeal(deal, m_PlayerId, otherPlayerId, m_AISellingType ~= nil);
        if offer ~= nil then
            table.insert(m_Offers, offer);
        end
    end
    if sessionId ~= nil then
        DiplomacyManager.CloseSession(sessionId);
    end
    m_AIIndex = m_AIIndex + 1;
    ContinueAIOfferFetch();
end

-- ===========================================================================
--  Job 2: Multi-Turn Gold Adjustment
-- ===========================================================================
function OnStartMultiTurnGoldUpdate(playerId:number, otherPlayerId:number, delta:number, controlInstance, isPlayerMTG:boolean, isGoldExchange, goldRatio)
    if HasJobRunning() then
        m_PendingJob = {
            Type = JOB_TYPE.MTGUPDATE,
            Args = { playerId, otherPlayerId, delta, controlInstance, isPlayerMTG, isGoldExchange, goldRatio }
        };
        return;
    end
    m_PlayerId = playerId;
    if not IsLocalPlayerTurnActive() then
        LuaEvents.QD_EndMultiTurnGoldUpdate({}, controlInstance);
        return;
    end
    m_IsMTGUpdating = true;
    m_IsPlayerMTG = isPlayerMTG or false;
    m_IsGoldExchange = isGoldExchange or false;
    m_MultiTurnGoldDelta = delta;
    m_GoldRatio = goldRatio or GOLD_RATIO;
    m_ControlInstance = controlInstance;
    m_LastAcceptedGold = {};
    m_Offers = {};
    ContinueMultiTurnGoldUpdate(otherPlayerId);
end

function EndMultiTurnGoldUpdate()
    CancelRequestTimer();
    m_IsMTGUpdating = false;
    if not ProceedPendingJob() then
        LuaEvents.QD_EndMultiTurnGoldUpdate(m_Offers, m_ControlInstance);
    end
end

function ContinueMultiTurnGoldUpdate(otherPlayerId, lastDealAction:number, responseAction, sessionId, statementSubTypeName)
    if not IsLocalPlayerTurnActive() then
        AbortAllJobs();
        return;
    end
    local mtgPlayerId = otherPlayerId;
    local otgPlayerId = m_PlayerId;
    if m_IsPlayerMTG then
        mtgPlayerId = m_PlayerId;
        otgPlayerId = otherPlayerId;
    end
    if not m_IsGoldExchange then otgPlayerId = mtgPlayerId; end

    if lastDealAction == nil then
        local existSessionId = DiplomacyManager.FindOpenSessionID(m_PlayerId, otherPlayerId);
        if existSessionId ~= nil then
            ContinueMultiTurnGoldUpdate(otherPlayerId, 0, 0, existSessionId);
        else
            m_AwaitingResponse = { PlayerId = otherPlayerId, DealAction = 0 };
            DiplomacyManager.RequestSession(m_PlayerId, otherPlayerId, "MAKE_DEAL");
            StartRequestTimer(function()
                if m_IsMTGUpdating and m_AwaitingResponse and m_AwaitingResponse.PlayerId == otherPlayerId then
                    m_AwaitingResponse = nil;
                    local openSid = DiplomacyManager.FindOpenSessionID(m_PlayerId, otherPlayerId);
                    if openSid ~= nil then DiplomacyManager.CloseSession(openSid); end
                    EndMultiTurnGoldUpdate();
                end
            end);
        end
    elseif lastDealAction == 0 then
        m_MTGStepCount = 0;
        local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
        if deal then
            local mtgDetails = GetPlayerGoldInDeal(deal, mtgPlayerId);
            local otgDetails = GetPlayerGoldInDeal(deal, otgPlayerId);
            m_LastAcceptedGold.OneTimeGold = otgDetails.OneTimeGold;
            m_LastAcceptedGold.MultiTurnGold = mtgDetails.MultiTurnGold;

            local newMultiTurnGold = mtgDetails.MultiTurnGold + m_MultiTurnGoldDelta;
            newMultiTurnGold = math.max(newMultiTurnGold, 0);
            newMultiTurnGold = math.min(newMultiTurnGold, mtgDetails.MaxMultiTurnGold);
            local multiTurnGoldDelta = newMultiTurnGold - mtgDetails.MultiTurnGold;
            if multiTurnGoldDelta == 0 then
                if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                EndMultiTurnGoldUpdate();
                return;
            end
            local oneTimeGoldDelta = -multiTurnGoldDelta * m_GoldRatio;
            if m_IsGoldExchange then oneTimeGoldDelta = -oneTimeGoldDelta; end
            UpdatePlayerGoldInDeal(deal, mtgPlayerId, 0, multiTurnGoldDelta);
            UpdatePlayerGoldInDeal(deal, otgPlayerId, oneTimeGoldDelta, 0);
        end
        SendDealForInspection(deal, otherPlayerId, sessionId);
    elseif lastDealAction == DealProposalAction.INSPECT then
        local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
        local mtgDetails = GetPlayerGoldInDeal(deal, mtgPlayerId);
        local otgDetails = GetPlayerGoldInDeal(deal, otgPlayerId);
        if responseAction == DealProposalAction.ACCEPTED then
            local delta = 1;
            if m_IsPlayerMTG ~= m_IsGoldExchange then delta = -1; end
            if otgDetails.OneTimeGold == m_LastAcceptedGold.OneTimeGold and mtgDetails.MultiTurnGold == m_LastAcceptedGold.MultiTurnGold then
                local offer = GetPlayerOfferInDeal(deal, m_PlayerId, otherPlayerId, m_IsPlayerMTG or m_IsGoldExchange);
                if offer ~= nil then table.insert(m_Offers, offer); end
                if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                EndMultiTurnGoldUpdate();
                return;
            elseif otgDetails.OneTimeGold == 0 and mtgDetails.MultiTurnGold == 0 then
                UpdatePlayerGoldInDeal(deal, mtgPlayerId, 0, m_LastAcceptedGold.MultiTurnGold - mtgDetails.MultiTurnGold);
                UpdatePlayerGoldInDeal(deal, otgPlayerId, m_LastAcceptedGold.OneTimeGold - otgDetails.OneTimeGold, 0);
            else
                m_LastAcceptedGold.OneTimeGold = otgDetails.OneTimeGold;
                m_LastAcceptedGold.MultiTurnGold = mtgDetails.MultiTurnGold;
                UpdatePlayerGoldInDeal(deal, otgPlayerId, delta, 0);
            end
        elseif responseAction == DealProposalAction.REJECTED then
            local delta = -1;
            if m_IsPlayerMTG ~= m_IsGoldExchange then delta = 1; end
            if otgDetails.OneTimeGold + delta >= 0 and otgDetails.OneTimeGold + delta <= otgDetails.MaxOneTimeGold then
                UpdatePlayerGoldInDeal(deal, otgPlayerId, delta, 0);
            else
                if m_IsGoldExchange then
                    UpdatePlayerGoldInDeal(deal, mtgPlayerId, 0, m_LastAcceptedGold.MultiTurnGold - mtgDetails.MultiTurnGold);
                    UpdatePlayerGoldInDeal(deal, otgPlayerId, m_LastAcceptedGold.OneTimeGold - otgDetails.OneTimeGold, 0);
                    local offer = GetPlayerOfferInDeal(deal, m_PlayerId, otherPlayerId, m_IsPlayerMTG or m_IsGoldExchange);
                    if offer ~= nil then table.insert(m_Offers, offer); end
                    if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                    EndMultiTurnGoldUpdate();
                else
                    m_AwaitingResponse = { PlayerId = otherPlayerId, DealAction = DealProposalAction.EQUALIZE };
                    DealManager.SendWorkingDeal(DealProposalAction.EQUALIZE, m_PlayerId, otherPlayerId);
                    StartEqualizeRequestTimer(otherPlayerId, sessionId);
                end
                return;
            end
        else
            -- Unexpected responseAction: guard against infinite loop
            if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
            EndMultiTurnGoldUpdate();
            return;
        end
        m_MTGStepCount = m_MTGStepCount + 1;
        if m_MTGStepCount > MAX_MTG_STEPS then
            if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
            EndMultiTurnGoldUpdate();
            return;
        end
        SendDealForInspection(deal, otherPlayerId, sessionId);
    elseif lastDealAction == DealProposalAction.EQUALIZE then
        if responseAction == DealProposalAction.EQUALIZE_FAILED then
            local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
            local mtgDetails = GetPlayerGoldInDeal(deal, mtgPlayerId);
            local otgDetails = GetPlayerGoldInDeal(deal, otgPlayerId);
            UpdatePlayerGoldInDeal(deal, mtgPlayerId, 0, m_LastAcceptedGold.MultiTurnGold - mtgDetails.MultiTurnGold);
            UpdatePlayerGoldInDeal(deal, otgPlayerId, m_LastAcceptedGold.OneTimeGold - otgDetails.OneTimeGold, 0);
            m_MTGStepCount = m_MTGStepCount + 1;
            if m_MTGStepCount > MAX_MTG_STEPS then
                if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                EndMultiTurnGoldUpdate();
                return;
            end
            SendDealForInspection(deal, otherPlayerId, sessionId);
        else
            DealManager.CopyIncomingToOutgoingWorkingDeal(m_PlayerId, otherPlayerId);
            local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
            local offer = GetPlayerOfferInDeal(deal, m_PlayerId, otherPlayerId, m_IsPlayerMTG or m_IsGoldExchange);
            if offer ~= nil then table.insert(m_Offers, offer); end
            if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
            EndMultiTurnGoldUpdate();
            return;
        end
    end
end

function SendDealForInspection(deal, otherPlayerId, sessionId)
    if deal and deal:Validate() == DealValidationResult.VALID then
        m_AwaitingResponse = { PlayerId = otherPlayerId, DealAction = DealProposalAction.INSPECT };
        DealManager.SendWorkingDeal(DealProposalAction.INSPECT, m_PlayerId, otherPlayerId);
        StartRequestTimer(function()
            if m_AwaitingResponse and m_AwaitingResponse.PlayerId == otherPlayerId then
                m_AwaitingResponse = nil;
                if m_IsFetching then
                    if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                    m_AIIndex = m_AIIndex + 1;
                    ContinueAIOfferFetch();
                elseif m_IsExchanging then
                    if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                    m_AIIndex = m_AIIndex + 1;
                    ContinueAIGoldExchange();
                elseif m_IsMTGUpdating then
                    if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                    EndMultiTurnGoldUpdate();
                end
            end
        end);
    elseif m_IsFetching then
        ContinueToNextAIOfferFetch(otherPlayerId, sessionId);
    elseif m_IsExchanging then
        if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
        m_AIIndex = m_AIIndex + 1;
        ContinueAIGoldExchange();
    elseif m_IsMTGUpdating then
        if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
        EndMultiTurnGoldUpdate();
    end
end

-- ===========================================================================
--  Job 3: Accept AI Offer (MP-Safe 2-Step Handshake)
-- ===========================================================================
function OnStartAIOfferAccept(playerId:number, otherPlayerId:number)
    if HasJobRunning() then
        m_PendingJob = {
            Type = JOB_TYPE.ACCEPT,
            Args = { playerId, otherPlayerId }
        };
        return;
    end
    m_PlayerId = playerId;
    if not IsLocalPlayerTurnActive() then
        return;
    end
    m_IsAccepting = true;
    m_AcceptSent = false;
    local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, playerId, otherPlayerId);
    m_MyOfferedItemsInDeal = GetPlayerOfferedItemsInDeal(deal, playerId);
    ContinueAIOfferAccept(otherPlayerId);
end

function EndAIOfferAccept(bSuccess:boolean)
    CancelRequestTimer();
    m_IsAccepting = false;
    m_AcceptSent = false;
    if not ProceedPendingJob() then
        LuaEvents.QD_EndAIOfferAccept(m_MyOfferedItemsInDeal, bSuccess == true);
    end
end

function ContinueAIOfferAccept(otherPlayerId, lastDealAction:number, responseAction, sessionId, statementSubTypeName)
    if not IsLocalPlayerTurnActive() then
        AbortAllJobs();
        return;
    end
    if lastDealAction == nil then
        local existSessionId = DiplomacyManager.FindOpenSessionID(m_PlayerId, otherPlayerId);
        if existSessionId == nil then
            -- MP-safe: open the session first and WAIT for the session-open callback before sending ACCEPTED.
            m_AcceptSent = false;
            m_AwaitingResponse = { PlayerId = otherPlayerId, DealAction = 0 };
            DiplomacyManager.RequestSession(m_PlayerId, otherPlayerId, "MAKE_DEAL");
            StartRequestTimer(function()
                if m_IsAccepting and m_AwaitingResponse and m_AwaitingResponse.PlayerId == otherPlayerId then
                    m_AwaitingResponse = nil;
                    local openSid = DiplomacyManager.FindOpenSessionID(m_PlayerId, otherPlayerId);
                    if openSid ~= nil then DiplomacyManager.CloseSession(openSid); end
                    m_MyOfferedItemsInDeal = {};
                    EndAIOfferAccept(false);
                end
            end);
        else
            local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
            if deal == nil or deal:Validate() ~= DealValidationResult.VALID then
                DiplomacyManager.CloseSession(existSessionId);
                m_MyOfferedItemsInDeal = {};
                EndAIOfferAccept(false);
                return;
            end
            m_AcceptSent = true;
            m_AwaitingResponse = { PlayerId = otherPlayerId, DealAction = 0 };
            DealManager.SendWorkingDeal(DealProposalAction.ACCEPTED, m_PlayerId, otherPlayerId);
            StartRequestTimer(function()
                if m_IsAccepting and m_AwaitingResponse and m_AwaitingResponse.PlayerId == otherPlayerId then
                    m_AwaitingResponse = nil;
                    DiplomacyManager.CloseSession(existSessionId);
                    m_MyOfferedItemsInDeal = {};
                    EndAIOfferAccept(false);
                end
            end);
        end
    elseif lastDealAction == 0 then
        if statementSubTypeName == "HUMAN_ACCEPT_DEAL" then
            if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
            EndAIOfferAccept(true);
        elseif not m_AcceptSent then
            local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
            if deal == nil or deal:Validate() ~= DealValidationResult.VALID then
                if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                m_MyOfferedItemsInDeal = {};
                EndAIOfferAccept(false);
                return;
            end
            -- Session is now confirmed open across the network; safely send ACCEPTED.
            m_AcceptSent = true;
            m_AwaitingResponse = { PlayerId = otherPlayerId, DealAction = 0 };
            DealManager.SendWorkingDeal(DealProposalAction.ACCEPTED, m_PlayerId, otherPlayerId);
            StartRequestTimer(function()
                if m_IsAccepting and m_AwaitingResponse and m_AwaitingResponse.PlayerId == otherPlayerId then
                    m_AwaitingResponse = nil;
                    if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                    m_MyOfferedItemsInDeal = {};
                    EndAIOfferAccept(false);
                end
            end);
        else
            -- Waiting for final HUMAN_ACCEPT_DEAL confirmation.
            m_AwaitingResponse = { PlayerId = otherPlayerId, DealAction = 0 };
            StartRequestTimer(function()
                if m_IsAccepting and m_AwaitingResponse and m_AwaitingResponse.PlayerId == otherPlayerId then
                    m_AwaitingResponse = nil;
                    if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                    m_MyOfferedItemsInDeal = {};
                    EndAIOfferAccept(false);
                end
            end);
        end
    end
end

-- ===========================================================================
--  Job 4: Gold Exchange
-- ===========================================================================
function OnStartAIGoldExchange(playerId:number, aiListToCheck:table, isPlayerOneTimeGold)
    if HasJobRunning() then
        m_PendingJob = {
            Type = JOB_TYPE.EXCHANGE,
            Args = { playerId, aiListToCheck, isPlayerOneTimeGold }
        };
        return;
    end
    m_PlayerId = playerId;
    if not IsLocalPlayerTurnActive() then
        LuaEvents.QD_EndAIGoldExchange({});
        return;
    end
    m_AIListToCheck = aiListToCheck or {};
    m_IsPlayerOTG = isPlayerOneTimeGold;
    m_AIIndex = 1;
    m_IsExchanging = true;
    m_Offers = {};
    m_MultiTurnGoldFound = false;
    m_LastAcceptedGold = {};
    m_DeltaIndex = 1;
    ContinueAIGoldExchange();
end

function EndAIGoldExchange()
    CancelRequestTimer();
    m_IsExchanging = false;
    if not ProceedPendingJob() then
        LuaEvents.QD_EndAIGoldExchange(m_Offers);
    end
end

function ContinueAIGoldExchange(lastDealAction:number, responseAction, sessionId)
    if not IsLocalPlayerTurnActive() then
        AbortAllJobs();
        return;
    end
    if m_AIIndex > #m_AIListToCheck then
        EndAIGoldExchange();
        return;
    end

    local otherPlayerId = m_AIListToCheck[m_AIIndex];
    local mtgPlayer = m_PlayerId;
    if m_IsPlayerOTG then mtgPlayer = otherPlayerId; end
    local otgPlayer = otherPlayerId;
    if m_IsPlayerOTG then otgPlayer = m_PlayerId; end

    if lastDealAction == nil then
        DealManager.ClearWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
        local existSessionId = DiplomacyManager.FindOpenSessionID(m_PlayerId, otherPlayerId);
        if existSessionId ~= nil then
            ContinueAIGoldExchange(0, 0, existSessionId);
        else
            m_AwaitingResponse = { PlayerId = otherPlayerId, DealAction = 0 };
            DiplomacyManager.RequestSession(m_PlayerId, otherPlayerId, "MAKE_DEAL");
            StartRequestTimer(function()
                if m_IsExchanging and m_AwaitingResponse and m_AwaitingResponse.PlayerId == otherPlayerId then
                    m_AwaitingResponse = nil;
                    local openSid = DiplomacyManager.FindOpenSessionID(m_PlayerId, otherPlayerId);
                    if openSid ~= nil then DiplomacyManager.CloseSession(openSid); end
                    m_AIIndex = m_AIIndex + 1;
                    ContinueAIGoldExchange();
                end
            end);
        end
    elseif lastDealAction == 0 then
        local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
        if deal then
            m_MultiTurnGoldFound = false;
            m_LastAcceptedGold = {};
            m_DeltaIndex = 1;
            local mtgGold = GetPlayerGoldInDeal(deal, mtgPlayer);
            local otgGold = GetPlayerGoldInDeal(deal, otgPlayer);
            local otgLimit = math.min(otgGold.MaxOneTimeGold, mtgGold.MaxMultiTurnGold * 30);
            if otgLimit > 0 then
                UpdatePlayerGoldInDeal(deal, mtgPlayer, 0, math.floor(otgLimit / GOLD_RATIO));
                UpdatePlayerGoldInDeal(deal, otgPlayer, otgLimit, 0);
            else
                if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                m_AIIndex = m_AIIndex + 1;
                ContinueAIGoldExchange();
                return;
            end
        end
        SendDealForInspection(deal, otherPlayerId, sessionId);
    elseif lastDealAction == DealProposalAction.INSPECT then
        local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
        local mtgGold = GetPlayerGoldInDeal(deal, mtgPlayer);
        local otgGold = GetPlayerGoldInDeal(deal, otgPlayer);
        if responseAction == DealProposalAction.ACCEPTED then
            local delta = -CHECKING_DELTAS[m_DeltaIndex];
            if m_MultiTurnGoldFound then delta = -delta; end
            if m_IsPlayerOTG then delta = -delta; end
            if not m_MultiTurnGoldFound then
                if mtgGold.MultiTurnGold == m_LastAcceptedGold.MultiTurnGold then
                    local adjustDelta = -1;
                    if m_IsPlayerOTG then adjustDelta = -adjustDelta; end
                    if m_DeltaIndex < #CHECKING_DELTAS then
                        adjustDelta = adjustDelta * (CHECKING_DELTAS[m_DeltaIndex] - CHECKING_DELTAS[m_DeltaIndex + 1]);
                        m_DeltaIndex = m_DeltaIndex + 1;
                        UpdatePlayerGoldInDeal(deal, mtgPlayer, 0, adjustDelta);
                    else
                        m_MultiTurnGoldFound = true;
                        m_DeltaIndex = OTG_CHECK_DELTA_INDEX;
                        if mtgGold.MultiTurnGold == mtgGold.MaxMultiTurnGold then
                            m_DeltaIndex = 1;
                        end
                        if m_IsPlayerOTG then
                            m_LastAcceptedGold.MultiTurnGold = mtgGold.MultiTurnGold;
                            UpdatePlayerGoldInDeal(deal, otgPlayer, -CHECKING_DELTAS[m_DeltaIndex], 0);
                        else
                            m_LastAcceptedGold.MultiTurnGold = mtgGold.MultiTurnGold + adjustDelta;
                            UpdatePlayerGoldInDeal(deal, mtgPlayer, 0, adjustDelta);
                        end
                    end
                else
                    m_LastAcceptedGold.MultiTurnGold = mtgGold.MultiTurnGold;
                    UpdatePlayerGoldInDeal(deal, mtgPlayer, 0, delta);
                end
            else
                if otgGold.OneTimeGold == m_LastAcceptedGold.OneTimeGold then
                    if m_DeltaIndex < #CHECKING_DELTAS then
                        local adjustDelta = CHECKING_DELTAS[m_DeltaIndex] - CHECKING_DELTAS[m_DeltaIndex + 1];
                        if m_IsPlayerOTG then adjustDelta = -adjustDelta; end
                        UpdatePlayerGoldInDeal(deal, otgPlayer, adjustDelta, 0);
                        m_DeltaIndex = m_DeltaIndex + 1;
                    else
                        ContinueToNextAIGoldExchange(otherPlayerId, sessionId);
                        return;
                    end
                else
                    m_LastAcceptedGold.OneTimeGold = otgGold.OneTimeGold;
                    UpdatePlayerGoldInDeal(deal, otgPlayer, delta, 0);
                end
            end
        elseif responseAction == DealProposalAction.REJECTED then
            local delta = CHECKING_DELTAS[m_DeltaIndex];
            if m_MultiTurnGoldFound then delta = -delta; end
            if m_IsPlayerOTG then delta = -delta; end
            if not m_MultiTurnGoldFound then
                if mtgGold.MultiTurnGold + delta >= 0 and mtgGold.MultiTurnGold + delta <= mtgGold.MaxMultiTurnGold then
                    UpdatePlayerGoldInDeal(deal, mtgPlayer, 0, delta);
                    if mtgGold.MultiTurnGold + delta == m_LastAcceptedGold.MultiTurnGold then
                        ContinueAIGoldExchange(DealProposalAction.INSPECT, DealProposalAction.ACCEPTED, sessionId);
                        return;
                    end
                else
                    if m_DeltaIndex < #CHECKING_DELTAS then
                        m_DeltaIndex = m_DeltaIndex + 1;
                        local adjustDelta = CHECKING_DELTAS[m_DeltaIndex];
                        if m_IsPlayerOTG then adjustDelta = -adjustDelta; end
                        UpdatePlayerGoldInDeal(deal, mtgPlayer, 0, adjustDelta);
                    else
                        m_DeltaIndex = 1;
                        m_MultiTurnGoldFound = true;
                        m_LastAcceptedGold.MultiTurnGold = mtgGold.MaxMultiTurnGold;
                        local adjustDelta = -CHECKING_DELTAS[m_DeltaIndex];
                        if m_IsPlayerOTG then adjustDelta = -adjustDelta; end
                        UpdatePlayerGoldInDeal(deal, otgPlayer, adjustDelta, 0);
                    end
                end
            else
                if otgGold.OneTimeGold + delta >= 0 and otgGold.OneTimeGold + delta <= otgGold.MaxOneTimeGold then
                    UpdatePlayerGoldInDeal(deal, otgPlayer, delta, 0);
                    if otgGold.OneTimeGold + delta == m_LastAcceptedGold.OneTimeGold then
                        ContinueAIGoldExchange(DealProposalAction.INSPECT, DealProposalAction.ACCEPTED, sessionId);
                        return;
                    end
                else
                    if m_DeltaIndex < #CHECKING_DELTAS then
                        m_DeltaIndex = m_DeltaIndex + 1;
                        local adjustDelta = -CHECKING_DELTAS[m_DeltaIndex];
                        if m_IsPlayerOTG then adjustDelta = -adjustDelta; end
                        UpdatePlayerGoldInDeal(deal, otgPlayer, adjustDelta, 0);
                    else
                        if sessionId ~= nil then DiplomacyManager.CloseSession(sessionId); end
                        m_AIIndex = m_AIIndex + 1;
                        ContinueAIGoldExchange();
                        return;
                    end
                end
            end
        end
        SendDealForInspection(deal, otherPlayerId, sessionId);
    end
end

function ContinueToNextAIGoldExchange(otherPlayerId, sessionId)
    local deal = DealManager.GetWorkingDeal(DealDirection.OUTGOING, m_PlayerId, otherPlayerId);
    if deal then
        local offer = GetPlayerOfferInDeal(deal, m_PlayerId, otherPlayerId, true);
        if offer ~= nil and table.count(offer.OfferedItems) > 0 then
            table.insert(m_Offers, offer);
        end
    end
    if sessionId ~= nil then
        DiplomacyManager.CloseSession(sessionId);
    end
    m_AIIndex = m_AIIndex + 1;
    ContinueAIGoldExchange();
end

-- ===========================================================================
--  Queue & Deal Mutation Helpers
-- ===========================================================================
function HasJobRunning()
    return m_IsFetching or m_IsAccepting or m_IsExchanging or m_IsMTGUpdating;
end

function ProceedPendingJob()
    if m_PendingJob ~= nil then
        local jobType = m_PendingJob.Type;
        local args = m_PendingJob.Args;
        m_PendingJob = nil;
        if jobType == JOB_TYPE.FETCH then
            OnStartAIOfferFetch(args[1], args[2], args[3], args[4], args[5]);
        elseif jobType == JOB_TYPE.ACCEPT then
            OnStartAIOfferAccept(args[1], args[2]);
        elseif jobType == JOB_TYPE.EXCHANGE then
            OnStartAIGoldExchange(args[1], args[2], args[3]);
        elseif jobType == JOB_TYPE.MTGUPDATE then
            OnStartMultiTurnGoldUpdate(args[1], args[2], args[3], args[4], args[5], args[6], args[7]);
        end
        return true;
    end
    return false;
end

function UpdatePlayerGoldInDeal(deal, goldPlayerId, oneTimeGoldDelta, multiTurnGoldDelta)
    if deal == nil then return; end
    local dealItems = deal:FindItemsByType(DealItemTypes.GOLD, DealItemSubTypes.NONE, goldPlayerId);
    local oneTimeGold = -1;
    local multiTurnGold = -1;
    if dealItems ~= nil then
        for _, dealItem in ipairs(dealItems) do
            if dealItem:GetDuration() == 0 then
                oneTimeGold = dealItem:GetAmount() + oneTimeGoldDelta;
                oneTimeGold = math.max(oneTimeGold, 0);
                oneTimeGold = math.min(oneTimeGold, dealItem:GetMaxAmount());
                if oneTimeGold > 0 then
                    dealItem:SetAmount(oneTimeGold);
                else
                    deal:RemoveItemByID(dealItem:GetID());
                end
            else
                multiTurnGold = dealItem:GetAmount() + multiTurnGoldDelta;
                multiTurnGold = math.max(multiTurnGold, 0);
                multiTurnGold = math.min(multiTurnGold, dealItem:GetMaxAmount());
                if multiTurnGold > 0 then
                    dealItem:SetAmount(multiTurnGold);
                else
                    deal:RemoveItemByID(dealItem:GetID());
                end
            end
        end
    end
    if oneTimeGold == -1 then
        local dealItem = deal:AddItemOfType(DealItemTypes.GOLD, goldPlayerId);
        if dealItem ~= nil then
            dealItem:SetDuration(0);
            oneTimeGold = math.max(oneTimeGoldDelta, 0);
            oneTimeGold = math.min(oneTimeGold, dealItem:GetMaxAmount());
            if oneTimeGold > 0 then
                dealItem:SetAmount(oneTimeGold);
            else
                deal:RemoveItemByID(dealItem:GetID());
            end
        end
    end
    if multiTurnGold == -1 then
        local dealItem = deal:AddItemOfType(DealItemTypes.GOLD, goldPlayerId);
        if dealItem ~= nil then
            dealItem:SetDuration(30);
            multiTurnGold = math.max(multiTurnGoldDelta, 0);
            multiTurnGold = math.min(multiTurnGold, dealItem:GetMaxAmount());
            if multiTurnGold > 0 then
                dealItem:SetAmount(multiTurnGold);
            else
                deal:RemoveItemByID(dealItem:GetID());
            end
        end
    end
end

function GetPlayerOfferedItemsInDeal(deal, playerId)
    local items = {};
    if deal then
        for dealItem in deal:Items() do
            if dealItem:GetFromPlayerID() == playerId then
                local dealType = dealItem:GetType();
                local item;
                if dealType == DealItemTypes.AGREEMENTS then
                    item = {
                        Id = dealItem:GetSubType(),
                        Type = dealType,
                        Amount = 1,
                        Duration = dealItem:GetDuration()
                    };
                elseif dealType == DealItemTypes.GREATWORK then
                    item = {
                        Id = dealItem:GetValueType(),
                        DescId = dealItem:GetSubType(),
                        Type = dealType,
                        Amount = 1,
                        Duration = dealItem:GetDuration()
                    };
                else
                    item = {
                        Id = dealItem:GetValueType(),
                        Type = dealType,
                        Amount = dealItem:GetAmount(),
                        Duration = dealItem:GetDuration()
                    };
                end
                table.insert(items, item);
            end
        end
    end
    return items;
end

function GetPlayerOfferInDeal(deal, playerId, otherPlayerId, isAISelling)
    local goldPlayerId;
    local offeredItems;
    if isAISelling then
        goldPlayerId = playerId;
        offeredItems = GetPlayerOfferedItemsInDeal(deal, otherPlayerId);
    else
        goldPlayerId = otherPlayerId;
        offeredItems = GetPlayerOfferedItemsInDeal(deal, playerId);
    end
    local goldDetails = GetPlayerGoldInDeal(deal, goldPlayerId);
    local equalized = true;
    if goldPlayerId == otherPlayerId then
        equalized = not (goldDetails.OneTimeGold == goldDetails.MaxOneTimeGold and goldDetails.MultiTurnGold == goldDetails.MaxMultiTurnGold);
    end
    local offer = {
        PlayerId = otherPlayerId,
        OneTimeGold = goldDetails.OneTimeGold,
        MultiTurnGold = goldDetails.MultiTurnGold,
        Total = goldDetails.OneTimeGold + goldDetails.MultiTurnGold * 30,
        OfferedItems = offeredItems,
        HasNonGoldItem = goldDetails.HasNonGoldItem,
        Equalized = equalized,
    };
    if offer.Total > 0 or offer.HasNonGoldItem then
        return offer;
    end
    return nil;
end

function AddHumanOfferedItemsToDeal(deal, otherPlayerId)
    for dealType, dealItems in pairs(m_MyOfferedItems) do
        for id, item in pairs(dealItems) do
            local addAmount = item.Amount;
            if dealType == DealItemTypes.RESOURCES then
                local amountNeeded = ResourceAmountNeeded(otherPlayerId, id, false);
                addAmount = math.min(amountNeeded, item.Amount);
            elseif dealType == DealItemTypes.AGREEMENTS then
                addAmount = 0;
                local possibleAgreements = DealManager.GetPossibleDealItems(m_PlayerId, otherPlayerId, DealItemTypes.AGREEMENTS, deal);
                if possibleAgreements then
                    for _, entry in ipairs(possibleAgreements) do
                        if entry.SubType == id then
                            addAmount = 1;
                        end
                    end
                end
            end
            if addAmount > 0 then
                local dealItem = deal:AddItemOfType(dealType, m_PlayerId);
                if dealItem then
                    if dealType == DealItemTypes.AGREEMENTS then
                        dealItem:SetSubType(id);
                    elseif dealType == DealItemTypes.GREATWORK then
                        dealItem:SetValueType(id);
                        dealItem:SetSubType(item.DescId);
                    else
                        dealItem:SetValueType(id);
                        dealItem:SetAmount(addAmount);
                    end
                    dealItem:SetDuration(item.Duration);
                    if not dealItem:IsValid() then
                        deal:RemoveItemByID(dealItem:GetID());
                    end
                end
            end
        end
    end
end

function AddAIOfferedItemsToDeal(deal, otherPlayerId)
    if m_AISellingType == ITEM_TYPE.LUXURY_RESOURCES or m_AISellingType == ITEM_TYPE.STRATEGIC_RESOURCES then
        local possibleResources = DealManager.GetPossibleDealItems(otherPlayerId, m_PlayerId, DealItemTypes.RESOURCES, deal);
        if possibleResources ~= nil then
            for _, entry in ipairs(possibleResources) do
                local index = entry.ForType;
                if HasExtraResource(otherPlayerId, index, entry.MaxAmount) then
                    if m_AISellingSubType == nil or index == m_AISellingSubType then
                        local resourceDesc = GameInfo.Resources[index];
                        local amountNeeded = ResourceAmountNeeded(m_PlayerId, index, true);
                        if resourceDesc and amountNeeded > 0 then
                            local amount = 0;
                            local duration = 30;
                            if m_AISellingType == ITEM_TYPE.STRATEGIC_RESOURCES and resourceDesc.ResourceClassType == "RESOURCECLASS_STRATEGIC" then
                                if not g_IsXP2Active then
                                    amount = 1;
                                elseif entry.MaxAmount >= GetStrategicResourceThreshold(index) then
                                    amount = math.min(entry.MaxAmount, amountNeeded);
                                    duration = 0;
                                end
                            elseif m_AISellingType == ITEM_TYPE.LUXURY_RESOURCES and resourceDesc.ResourceClassType == "RESOURCECLASS_LUXURY" then
                                amount = 1;
                            end
                            if amount > 0 then
                                local dealItem = deal:AddItemOfType(DealItemTypes.RESOURCES, otherPlayerId);
                                if dealItem then
                                    dealItem:SetValueType(index);
                                    dealItem:SetAmount(amount);
                                    dealItem:SetDuration(duration);
                                end
                            end
                        end
                    end
                end
            end
        end
    elseif g_IsXP2Active and m_AISellingType == ITEM_TYPE.FAVOR then
        local possibleItems = DealManager.GetPossibleDealItems(otherPlayerId, m_PlayerId, DealItemTypes.FAVOR, deal);
        if possibleItems ~= nil then
            for _, entry in ipairs(possibleItems) do
                local amount = math.min(DIPLOMATIC_FAVOR_THRESHOLD, entry.MaxAmount);
                if amount > 0 then
                    local dealItem = deal:AddItemOfType(DealItemTypes.FAVOR, otherPlayerId);
                    if dealItem then
                        dealItem:SetValueType(DIPLOMATIC_FAVOR_INDEX);
                        dealItem:SetAmount(amount);
                        dealItem:SetDuration(0);
                    end
                end
            end
        end
    elseif m_AISellingType == ITEM_TYPE.GREAT_WORKS and m_AISellingSubType ~= nil then
        local possibleItems = DealManager.GetPossibleDealItems(otherPlayerId, m_PlayerId, DealItemTypes.GREATWORK, deal);
        if possibleItems ~= nil then
            for _, entry in ipairs(possibleItems) do
                local objectType = GameInfo.GreatWorks[entry.ForTypeDescriptionID].GreatWorkObjectType;
                if objectType == GameInfo.GreatWorkObjectTypes[m_AISellingSubType].GreatWorkObjectType then
                    local dealItem = deal:AddItemOfType(DealItemTypes.GREATWORK, otherPlayerId);
                    if dealItem then
                        dealItem:SetValueType(entry.ForType);
                        dealItem:SetAmount(1);
                        dealItem:SetDuration(0);
                        dealItem:SetSubType(entry.ForTypeDescriptionID);
                        if not dealItem:IsValid() then
                            deal:RemoveItemByID(dealItem:GetID());
                        else
                            break;
                        end
                    end
                end
            end
        end
    end
end

function AddAllAIGoldToDeal(deal, otherPlayerId)
    local goldAdded = false;
    local dealItems = deal:FindItemsByType(DealItemTypes.GOLD, DealItemSubTypes.NONE, otherPlayerId);
    if dealItems ~= nil then
        for _, dealItem in ipairs(dealItems) do
            deal:RemoveItemByID(dealItem:GetID());
        end
    end
    local oneTimeGoldDealItem = deal:AddItemOfType(DealItemTypes.GOLD, otherPlayerId);
    if oneTimeGoldDealItem ~= nil then
        oneTimeGoldDealItem:SetDuration(0);
        local addAmount = oneTimeGoldDealItem:GetMaxAmount();
        if addAmount > 0 then
            oneTimeGoldDealItem:SetAmount(addAmount);
            goldAdded = true;
        else
            deal:RemoveItemByID(oneTimeGoldDealItem:GetID());
        end
    end
    local multiTurnGoldDealItem = deal:AddItemOfType(DealItemTypes.GOLD, otherPlayerId);
    if multiTurnGoldDealItem ~= nil then
        multiTurnGoldDealItem:SetDuration(30);
        local addAmount = multiTurnGoldDealItem:GetMaxAmount();
        if addAmount > 0 then
            multiTurnGoldDealItem:SetAmount(addAmount);
            goldAdded = true;
        else
            deal:RemoveItemByID(multiTurnGoldDealItem:GetID());
        end
    end
    return goldAdded;
end

function StartEqualizeRequestTimer(otherPlayerId, sessionId)
    StartRequestTimer(function()
        if m_AwaitingResponse and m_AwaitingResponse.PlayerId == otherPlayerId
            and m_AwaitingResponse.DealAction == DealProposalAction.EQUALIZE then
            OnDiplomacyStatement(otherPlayerId, m_PlayerId, {
                SessionID = sessionId,
                DealAction = DealProposalAction.EQUALIZE_FAILED,
                RespondingToDealAction = DealProposalAction.EQUALIZE,
                StatementType = -2065048438 -- Make Deal
            });
        end
    end);
end

function FinishPopupClose(sessionIdToSkip)
    CancelRequestTimer();
    local pendingDealPlayerId = m_PendingOpenDealPlayerId;
    m_PendingOpenDealPlayerId = nil;
    m_PopupCloseRequested = false;

    CloseAllDiplomacySessions(sessionIdToSkip);
    LuaEvents.QDDealPopup_Closed();

    if pendingDealPlayerId ~= nil and IsLocalPlayerTurnActive() then
        DiplomacyManager.RequestSession(Game.GetLocalPlayer(), pendingDealPlayerId, "MAKE_DEAL");
    end
end

function OnPopupCloseRequested(pendingDealPlayerId)
    m_PendingJob = nil;
    m_PopupCloseRequested = true;
    m_PendingOpenDealPlayerId = pendingDealPlayerId;
    if m_AwaitingResponse == nil then
        FinishPopupClose();
    else
        -- Safety fallback if the awaited AI/host response never arrives.
        StartRequestTimer(function()
            if m_PopupCloseRequested then
                m_IsFetching = false;
                m_IsAccepting = false;
                m_IsExchanging = false;
                m_IsMTGUpdating = false;
                m_AcceptSent = false;
                m_AwaitingResponse = nil;
                FinishPopupClose();
            end
        end);
    end
end

function OnSurpriseSession(sessionId)
    AbortAllJobs(sessionId);
end

function OnLocalPlayerTurnEnd()
    if HasJobRunning() or m_AwaitingResponse ~= nil or m_PopupCloseRequested then
        AbortAllJobs();
    end
end

function OnLocalPlayerChanged()
    AbortAllJobs();
end

function OnShutdown()
    CancelRequestTimer();
    Events.DiplomacyStatement.Remove(OnDiplomacyStatement);
    Events.LocalPlayerTurnEnd.Remove(OnLocalPlayerTurnEnd);
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged);
    LuaEvents.QD_StartAIOfferAccept.Remove(OnStartAIOfferAccept);
    LuaEvents.QD_StartAIOfferFetch.Remove(OnStartAIOfferFetch);
    LuaEvents.QD_StartAIGoldExchange.Remove(OnStartAIGoldExchange);
    LuaEvents.QD_StartMultiTurnGoldUpdate.Remove(OnStartMultiTurnGoldUpdate);
    LuaEvents.QDDealPopup_CloseRequest.Remove(OnPopupCloseRequested);
    LuaEvents.QD_OnSurpriseSession.Remove(OnSurpriseSession);
end

function QD_Initialize()
    ContextPtr:SetShutdown(OnShutdown);

    Events.DiplomacyStatement.Add(OnDiplomacyStatement);
    Events.LocalPlayerTurnEnd.Add(OnLocalPlayerTurnEnd);
    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged);

    LuaEvents.QD_StartAIOfferAccept.Add(OnStartAIOfferAccept);
    LuaEvents.QD_StartAIOfferFetch.Add(OnStartAIOfferFetch);
    LuaEvents.QD_StartAIGoldExchange.Add(OnStartAIGoldExchange);
    LuaEvents.QD_StartMultiTurnGoldUpdate.Add(OnStartMultiTurnGoldUpdate);
    LuaEvents.QDDealPopup_CloseRequest.Add(OnPopupCloseRequested);
    LuaEvents.QD_OnSurpriseSession.Add(OnSurpriseSession);
end

QD_Initialize();
