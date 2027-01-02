include("InstanceManager");
include("ModalScreen_PlayerYieldsHelper");
include("TabSupport");

include("qd_utils");

-- ===========================================================================
--  CONSTANTS
-- ===========================================================================
local TAB_SIZE:number = 170;
local TAB_PADDING:number = 10;

-- ===========================================================================
--  MEMBERS
-- ===========================================================================
local m_TabButtonIM:table = InstanceManager:new("TabButtonInstance", "Button", Controls.TabContainer);
local m_OpenPopupActionId:number = Input.GetActionId("OpenQDPopup");

local m_TopPanelConsideredHeight:number = 0;
local m_Tabs;
local m_NumOfTabs = 0;
local m_SaleTabInstance:table = nil;
local m_PurchaseTabInstance:table = nil;
local m_ExchangeTabInstance:table = nil;
local m_BadgeEnabled:boolean = true;

-- ===========================================================================
--  Functions.
-- ===========================================================================
function Open()
    local localPlayer = Game.GetLocalPlayer();
    if localPlayer == -1 or Players[localPlayer] == nil or not Players[localPlayer]:IsTurnActive() then return; end

    CloseOtherPanels();
    if not UIManager:IsInPopupQueue(ContextPtr) then
        local kParameters = {};
        kParameters.RenderAtCurrentParent = true;
        kParameters.InputAtCurrentParent = true;
        kParameters.AlwaysVisibleInQueue = true;
        UIManager:QueuePopup(ContextPtr, PopupPriority.Low, kParameters);
        ContextPtr:ChangeParent(ContextPtr:LookUpControl("/InGame/Screens"));
        UI.PlaySound("UI_Screen_Open");
        LuaEvents.QDDealPopup_Opened();
    end
    m_Tabs.SelectTab(m_SaleTabInstance.Button);
    if not RefreshYields() then
        Controls.Vignette:SetSizeY(m_TopPanelConsideredHeight);
    end
    Controls.ScreenAnimIn:SetToBeginning();
    Controls.ScreenAnimIn:Play();
end

function Close(pendingDealPlayerId)
    if UIManager:DequeuePopup(ContextPtr) then
        LuaEvents.QDDealPopup_CloseRequest(pendingDealPlayerId);
        UI.PlaySound("UI_Screen_Close");
    elseif pendingDealPlayerId ~= nil then
        local localPlayerId = Game.GetLocalPlayer();
        if localPlayerId ~= -1 then
            DiplomacyManager.RequestSession(localPlayerId, pendingDealPlayerId, "MAKE_DEAL");
        end
    end
end

function CloseSilently()
    if UIManager:DequeuePopup(ContextPtr) then
        LuaEvents.QDDealPopup_Closed();
    end
end

function OnSaleTabClick(uiSelectedButton:table)
    ResetTabButtons();
    SetTabButtonsSelected(uiSelectedButton);
    LuaEvents.QD_PopupShowTab(TAB_TYPE.SALE);
end

function OnPurchaseTabClick(uiSelectedButton:table)
    ResetTabButtons();
    SetTabButtonsSelected(uiSelectedButton);
    LuaEvents.QD_PopupShowTab(TAB_TYPE.PURCHASE);
end

function OnExchangeTabClick(uiSelectedButton:table)
    ResetTabButtons();
    SetTabButtonsSelected(uiSelectedButton);
    LuaEvents.QD_PopupShowTab(TAB_TYPE.EXCHANGE);
end

function CloseOtherPanels()
    LuaEvents.LaunchBar_CloseTechTree();
    LuaEvents.LaunchBar_CloseCivicsTree();
    LuaEvents.LaunchBar_CloseGovernmentPanel();
    LuaEvents.LaunchBar_CloseReligionPanel();
    LuaEvents.LaunchBar_CloseGreatPeoplePopup();
    LuaEvents.LaunchBar_CloseGreatWorksOverview();
    if g_IsXP1Active then
        LuaEvents.GovernorPanel_Close();
        LuaEvents.HistoricMoments_Close();
    end
    if g_IsXP2Active then
        LuaEvents.Launchbar_Expansion2_ClimateScreen_Close();
    end
end

-- ===========================================================================
--  Tab setup
-- ===========================================================================
function SetupTabs()
    m_NumOfTabs = 0;
    m_TabButtonIM:ResetInstances();

    m_Tabs = CreateTabs(Controls.TabContainer, 42, 34, UI.GetColorValueFromHexLiteral(0xFF331D05));

    m_SaleTabInstance = AddTabInstance("LOC_QD_SALE", OnSaleTabClick);
    m_PurchaseTabInstance = AddTabInstance("LOC_HUD_PURCHASE", OnPurchaseTabClick);
    m_ExchangeTabInstance = AddTabInstance("LOC_QD_EXCHANGE", OnExchangeTabClick);

    local desiredSize = (TAB_SIZE * m_NumOfTabs) + (TAB_PADDING * (m_NumOfTabs - 1));
    Controls.TabContainer:SetSizeX(desiredSize);

    m_Tabs.CenterAlignTabs(-10);
    m_Tabs.SelectTab(m_SaleTabInstance.Button);
end

function AddTabInstance(buttonText:string, callbackFunc:ifunction)
    local kInstance:object = m_TabButtonIM:GetInstance();
    kInstance.Button:SetText(Locale.Lookup(buttonText));
    kInstance.Button:RegisterCallback(Mouse.eMouseEnter, function() UI.PlaySound("Main_Menu_Mouse_Over"); end);
    m_Tabs.AddTab(kInstance.Button, callbackFunc);
    m_NumOfTabs = m_NumOfTabs + 1;
    return kInstance;
end

function SetTabButtonsSelected(buttonControl:table)
    for i = 1, m_TabButtonIM.m_iCount, 1 do
        local buttonInstance:table = m_TabButtonIM:GetAllocatedInstance(i);
        if buttonInstance and buttonInstance.Button == buttonControl then
            buttonInstance.Button:SetSelected(true);
            buttonInstance.SelectButton:SetHide(false);
        end
    end
end

function ResetTabButtons()
    for i = 1, m_TabButtonIM.m_iCount, 1 do
        local buttonInstance:table = m_TabButtonIM:GetAllocatedInstance(i);
        if buttonInstance then
            buttonInstance.Button:SetSelected(false);
            buttonInstance.SelectButton:SetHide(true);
        end
    end
end

-- ===========================================================================
--  Event handlers
-- ===========================================================================
function OnInit(isReload)
    SetupTabs();
    if isReload and not ContextPtr:IsHidden() then
        Open();
    end
end

function OnInputHandler(pInputStruct:table)
    if ContextPtr:IsHidden() then return false; end
    if pInputStruct:GetMessageType() == KeyEvents.KeyUp and pInputStruct:GetKey() == Keys.VK_ESCAPE then
        Close();
    end
    return true;
end

function OnInputActionTriggered(actionId:number)
    if actionId == m_OpenPopupActionId and ContextPtr:IsHidden() then
        Open();
    end
end

function OnLocalPlayerTurnEnd()
    if not ContextPtr:IsHidden() then
        CloseSilently();
    end
end

function OnLocalPlayerChanged()
    if not ContextPtr:IsHidden() then
        CloseSilently();
    end
end

function OnShutdown()
    if UIManager:IsInPopupQueue(ContextPtr) then
        UIManager:DequeuePopup(ContextPtr);
    end
    m_TabButtonIM:ResetInstances();
    Events.InputActionTriggered.Remove(OnInputActionTriggered);
    Events.LocalPlayerTurnEnd.Remove(OnLocalPlayerTurnEnd);
    Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged);
    LuaEvents.QD_RequestDealScreen.Remove(OnRequestDealScreen);
    LuaEvents.QD_ToggleDealPopup.Remove(ToggleDealPopup);
    LuaEvents.QD_CloseDealPopupSilently.Remove(CloseSilently);
end

function ToggleDealPopup()
    if ContextPtr:IsHidden() then
        Open();
    else
        Close();
    end
end

function OnRequestDealScreen(otherPlayerId)
    -- Delegate opening the native deal screen to the automator AFTER all temporary sessions close cleanly.
    Close(otherPlayerId);
end

function OnToggleBadgeAlert()
    m_BadgeEnabled = not m_BadgeEnabled;
    Controls.NotificationToggle:SetCheck(m_BadgeEnabled);
    LuaEvents.QD_SetBadgeEnabled(m_BadgeEnabled);
end

function QD_Initialize()
    ContextPtr:SetInitHandler(OnInit);
    ContextPtr:SetInputHandler(OnInputHandler, true);
    ContextPtr:SetShutdown(OnShutdown);

    Events.InputActionTriggered.Add(OnInputActionTriggered);
    Events.LocalPlayerTurnEnd.Add(OnLocalPlayerTurnEnd);
    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged);

    LuaEvents.QD_RequestDealScreen.Add(OnRequestDealScreen);
    LuaEvents.QD_ToggleDealPopup.Add(ToggleDealPopup);
    LuaEvents.QD_CloseDealPopupSilently.Add(CloseSilently);

    Controls.ModalScreenClose:RegisterCallback(Mouse.eLClick, function() Close(); end);
    Controls.ModalScreenTitle:SetText(Locale.ToUpper(Locale.Lookup("LOC_QD_NAME")));

    -- Badge alert toggle works in both SP and MP using pure local UI state (zero GameConfiguration mutation).
    Controls.NotificationToggle:LocalizeAndSetToolTip("LOC_QD_NEW_DEALS_AVAILABLE");
    Controls.NotificationToggle:RegisterCallback(Mouse.eLClick, OnToggleBadgeAlert);
    Controls.NotificationToggle:SetDisabled(false);
    Controls.NotificationToggle:SetCheck(m_BadgeEnabled);

    m_TopPanelConsideredHeight = Controls.Vignette:GetSizeY() - TOP_PANEL_OFFSET;
end

QD_Initialize();
