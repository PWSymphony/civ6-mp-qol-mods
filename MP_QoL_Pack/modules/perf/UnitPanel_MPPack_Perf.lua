-- ===========================================================================
-- MP_QoL_Pack Performance Module: UnitPanel Lazy Build Tooltips
--
-- Pure UI incremental ReplaceUIScript hook (zero full-file override, zero
-- gameplay or multiplayer sync impact).
--
-- Problem: Selecting a Builder or Military Engineer calls
-- UnitManager.CanStartOperation(..., true) for EVERY researched improvement
-- upfront, forcing the engine to compute yield previews and failure reasons
-- for 20-35+ improvements at once (especially expensive with modifier-heavy
-- mods such as Hextech Mayhem).
--
-- Fix: During GetUnitActionsTable, improvement checks run with bResults=false
-- (fast availability check only). Full yield previews and red failure reasons
-- are computed lazily on first MouseEnter over a build button (or the
-- Recommended button) and cached for the current panel view.
-- ===========================================================================

local isHeroesMode:boolean = (GameInfo ~= nil and GameInfo.Kinds ~= nil and GameInfo.Kinds.KIND_HEROCLASS ~= nil);
local files:table = {};
if isHeroesMode then
    table.insert(files, "UnitPanel_Babylon_Heroes.lua");
end
table.insert(files, "UnitPanel_Expansion2.lua");
table.insert(files, "UnitPanel_Expansion1.lua");
table.insert(files, "UnitPanel.lua");

for _, file in ipairs(files) do
    include(file);
    if GetUnitActionsTable and View then
        print("MPPack Perf: UnitPanel loaded base " .. file);
        break;
    end
end

-- Only install hooks if base UnitPanel functions and UnitManager are present.
if GetUnitActionsTable ~= nil and AddActionToTable ~= nil and View ~= nil and UnitManager ~= nil then
    local RealUnitManager = UnitManager;
    local BASE_GetUnitActionsTable = GetUnitActionsTable;
    local BASE_AddActionToTable = AddActionToTable;
    local BASE_BuildActionModHook = BuildActionModHook;
    local BASE_View = View;
    local BASE_OnShutdown = OnShutdown;

    local s_inGetUnitActions:boolean = false;
    local s_currentUnit:table = nil;
    local s_lastLazyActionHash:number = nil;
    local s_lastLazyParams:table = nil;
    local s_lastLazyRawDisabled:boolean = false;
    local s_viewGen:number = 0;

    local function IsImprovementOp(actionHash)
        if IsBuildingImprovement ~= nil then
            return IsBuildingImprovement(actionHash);
        end
        if UnitOperationTypes == nil then
            return false;
        end
        return actionHash == UnitOperationTypes.BUILD_IMPROVEMENT
            or (UnitOperationTypes.BUILD_IMPROVEMENT_ADJACENT ~= nil and actionHash == UnitOperationTypes.BUILD_IMPROVEMENT_ADJACENT);
    end

    local function CopyScalarParams(src:table)
        local dst:table = {};
        for k, v in pairs(src) do
            local tv = type(v);
            if tv == "number" or tv == "string" or tv == "boolean" then
                dst[k] = v;
            end
        end
        return dst;
    end

    -- Context-local wrapper around UnitManager.CanStartOperation.
    -- Uses varargs (...) on pass-through to preserve exact Lua stack arity
    -- for overloaded C++ bindings.
    local wrappedUnitManager = {
        CanStartOperation = function(...)
            if s_inGetUnitActions and select("#", ...) == 5 then
                local pUnit, actionHash, targetPlot, tParameters, bResults = ...;
                if bResults == true
                    and targetPlot == nil
                    and type(tParameters) == "table"
                    and IsImprovementOp(actionHash)
                then
                    local impParam = tParameters[UnitOperationTypes.PARAM_IMPROVEMENT_TYPE];
                    if impParam ~= nil then
                        local bCanStart = RealUnitManager.CanStartOperation(pUnit, actionHash, targetPlot, tParameters, false);
                        s_lastLazyActionHash = actionHash;
                        s_lastLazyParams = CopyScalarParams(tParameters);
                        s_lastLazyRawDisabled = not bCanStart;
                        return bCanStart, nil;
                    end
                end
            end
            s_lastLazyActionHash = nil;
            s_lastLazyParams = nil;
            s_lastLazyRawDisabled = false;
            return RealUnitManager.CanStartOperation(...);
        end,
    };
    setmetatable(wrappedUnitManager, { __index = RealUnitManager });
    UnitManager = wrappedUnitManager;

    -- =======================================================================
    -- Resolve a single improvement's full tooltip on demand (first hover).
    -- Output matches vanilla UnitPanel.lua character for character.
    -- =======================================================================
    local function ResolveBuildTooltip(action:table)
        if action == nil then return nil; end
        local meta = action._mpLazyBuild;
        if meta == nil or meta.resolved then
            return action.helpString;
        end

        local localPlayer:number = Game.GetLocalPlayer();
        if localPlayer == -1 or meta.ownerID ~= localPlayer then
            return action.helpString;
        end

        local fullTooltip:string = meta.baseTooltip or "";
        local pPlayer = Players[meta.ownerID];
        local pUnits = (pPlayer ~= nil) and pPlayer:GetUnits() or nil;
        local pUnit = (pUnits ~= nil) and pUnits:FindID(meta.unitID) or nil;

        if pUnit ~= nil and type(meta.parameters) == "table" then
            local tParameters:table = CopyScalarParams(meta.parameters);
            if tParameters[UnitOperationTypes.PARAM_X] ~= nil and tParameters[UnitOperationTypes.PARAM_Y] ~= nil then
                tParameters[UnitOperationTypes.PARAM_X] = pUnit:GetX();
                tParameters[UnitOperationTypes.PARAM_Y] = pUnit:GetY();
            end

            local bCanStart, tResults = RealUnitManager.CanStartOperation(pUnit, meta.actionHash, nil, tParameters, true);
            if tResults ~= nil then
                if tResults[UnitOperationResults.ADDITIONAL_DESCRIPTION] ~= nil then
                    for _, v in ipairs(tResults[UnitOperationResults.ADDITIONAL_DESCRIPTION]) do
                        fullTooltip = fullTooltip .. "[NEWLINE]" .. Locale.Lookup(v);
                    end
                end
                if (not bCanStart or meta.rawDisabled) and tResults[UnitOperationResults.FAILURE_REASONS] ~= nil then
                    for _, v in ipairs(tResults[UnitOperationResults.FAILURE_REASONS]) do
                        fullTooltip = fullTooltip .. "[NEWLINE][COLOR:Red]" .. Locale.Lookup(v) .. "[ENDCOLOR]";
                    end
                end
            end
        end

        action.helpString = fullTooltip;
        meta.resolved = true;
        return fullTooltip;
    end

    -- =======================================================================
    -- Hook: GetUnitActionsTable
    -- =======================================================================
    local function OnAutoRailroadRefreshUnitPanel()
        local pUnit = (UI ~= nil and UI.GetHeadSelectedUnit ~= nil) and UI.GetHeadSelectedUnit() or nil;
        if pUnit == nil then
            return;
        end
        local refreshed = false;
        if Refresh ~= nil then
            refreshed = pcall(Refresh, pUnit:GetOwner(), pUnit:GetID());
        end
        if not refreshed and OnRefresh ~= nil then
            pcall(OnRefresh);
        end
    end

    local function InjectAutoRailroadAction(actionsTable, pUnit)
        if actionsTable == nil or pUnit == nil then return; end
        if ExposedMembers == nil or ExposedMembers.MPPack_AutoRailroad == nil then return; end
        local api = ExposedMembers.MPPack_AutoRailroad;
        if api.RegisterUnitPanelHook ~= nil then
            api.RegisterUnitPanelHook(OnAutoRailroadRefreshUnitPanel);
        end
        if api.GetButtonStateForUnit == nil or api.OnActionButtonClicked == nil then
            return;
        end
        local visible, isRunning, title, tooltip, icon, isDisabled = api.GetButtonStateForUnit(pUnit);
        if not visible then
            return;
        end

        local unitID = pUnit:GetID();
        local actionIcon = icon or "ICON_UNITOPERATION_BUILD_ROUTE";
        local actionDef = {
            CategoryInUI = "BUILD",
            Icon         = actionIcon,
            Description  = title or "",
            HotkeyId     = nil,
        };
        local function OnAutoRailroadClick()
            if ExposedMembers ~= nil
                and ExposedMembers.MPPack_AutoRailroad ~= nil
                and ExposedMembers.MPPack_AutoRailroad.OnActionButtonClicked ~= nil
            then
                ExposedMembers.MPPack_AutoRailroad.OnActionButtonClicked(unitID);
            end
        end

        local buildList = actionsTable["BUILD"];
        local prevCount = (buildList ~= nil) and #buildList or 0;
        local disabled = (isDisabled == true);
        BASE_AddActionToTable(actionsTable, actionDef, disabled, tooltip or "", 0, OnAutoRailroadClick, unitID, nil, actionIcon);

        -- Place right next to vanilla Build Railroad (UNITOPERATION_BUILD_ROUTE) inside the BUILD box
        buildList = actionsTable["BUILD"];
        if buildList ~= nil and #buildList == prevCount + 1 and UnitOperationTypes ~= nil and UnitOperationTypes.BUILD_ROUTE ~= nil then
            local inserted = buildList[#buildList];
            local routeIdx = nil;
            for idx = 1, #buildList - 1 do
                if buildList[idx] ~= nil and buildList[idx].userTag == UnitOperationTypes.BUILD_ROUTE then
                    routeIdx = idx;
                    break;
                end
            end
            if routeIdx ~= nil and routeIdx < #buildList - 1 then
                table.remove(buildList, #buildList);
                table.insert(buildList, routeIdx + 1, inserted);
            end
        end
    end

    function GetUnitActionsTable(pUnit)
        s_inGetUnitActions = true;
        s_currentUnit = pUnit;
        s_lastLazyActionHash = nil;
        s_lastLazyParams = nil;
        s_lastLazyRawDisabled = false;

        local ok, result = pcall(BASE_GetUnitActionsTable, pUnit);

        s_inGetUnitActions = false;
        s_currentUnit = nil;
        s_lastLazyActionHash = nil;
        s_lastLazyParams = nil;
        s_lastLazyRawDisabled = false;

        if not ok then
            error(result);
        end

        pcall(InjectAutoRailroadAction, result, pUnit);
        return result;
    end

    -- =======================================================================
    -- Hook: AddActionToTable
    -- Attach lazy tooltip metadata only when BASE_AddActionToTable actually
    -- appended a new entry to the category table.
    -- =======================================================================
    function AddActionToTable(actionsTable, action, disabled, toolTipString, actionHash, callbackFunc, callbackVoid1, callbackVoid2, overrideIcon)
        local catName = (action ~= nil) and action.CategoryInUI or nil;
        local catTableBefore = (actionsTable ~= nil and catName ~= nil) and actionsTable[catName] or nil;
        local prevLen:number = (catTableBefore ~= nil) and #catTableBefore or 0;

        BASE_AddActionToTable(actionsTable, action, disabled, toolTipString, actionHash, callbackFunc, callbackVoid1, callbackVoid2, overrideIcon);

        if s_inGetUnitActions
            and s_currentUnit ~= nil
            and s_lastLazyParams ~= nil
            and actionHash == s_lastLazyActionHash
            and action ~= nil
        then
            local catTable = (actionsTable ~= nil and catName ~= nil) and actionsTable[catName] or nil;
            if catTable ~= nil and #catTable > prevLen then
                local entry = catTable[#catTable];
                entry._mpLazyBuild = {
                    ownerID     = s_currentUnit:GetOwner(),
                    unitID      = s_currentUnit:GetID(),
                    actionHash  = actionHash,
                    parameters  = s_lastLazyParams,
                    baseTooltip = toolTipString or "",
                    rawDisabled = s_lastLazyRawDisabled,
                    resolved    = false,
                };
            end
            s_lastLazyActionHash = nil;
            s_lastLazyParams = nil;
            s_lastLazyRawDisabled = false;
        end
    end

    -- =======================================================================
    -- Hook: BuildActionModHook
    -- Register lazy hover resolver on each BuildAction button.
    -- =======================================================================
    function BuildActionModHook(instance, action)
        if BASE_BuildActionModHook then
            BASE_BuildActionModHook(instance, action);
        end

        if instance ~= nil and action ~= nil and action._mpLazyBuild ~= nil then
            local myGen:number = s_viewGen;
            local btn = instance.UnitActionButton;
            if btn ~= nil and btn.RegisterMouseEnterCallback ~= nil then
                btn:RegisterMouseEnterCallback(function()
                    UI.PlaySound("Main_Menu_Mouse_Over");
                    if myGen ~= s_viewGen then return; end
                    local tt = ResolveBuildTooltip(action);
                    if tt ~= nil then
                        btn:SetToolTipString(tt);
                    end
                end);
            end
        end
    end

    -- =======================================================================
    -- Hook: View
    -- Advance view generation and bind lazy hover on RecommendedActionButton
    -- only when the button is visible and matches the recommended build action.
    -- =======================================================================
    local function PlayRecommendedHoverSound()
        UI.PlaySound("Main_Menu_Mouse_Over");
    end

    function View(data)
        s_viewGen = s_viewGen + 1;
        BASE_View(data);

        if Controls ~= nil
            and Controls.RecommendedActionButton ~= nil
            and Controls.RecommendedActionButton.RegisterMouseEnterCallback ~= nil
        then
            local recBtn = Controls.RecommendedActionButton;
            local isVisible:boolean = (recBtn.IsHidden == nil or not recBtn:IsHidden());
            local bestBuildAction = nil;
            if isVisible and data ~= nil and data.Actions ~= nil and data.Actions["BUILD"] ~= nil then
                for _, action in ipairs(data.Actions["BUILD"]) do
                    if action.IsBestImprovement == true then
                        bestBuildAction = action;
                    end
                end
            end

            if bestBuildAction ~= nil and bestBuildAction._mpLazyBuild ~= nil then
                local recPrefix:string = Locale.Lookup("LOC_HUD_UNIT_PANEL_RECOMMENDED") .. ":[NEWLINE]";
                local expectedBase:string = recPrefix .. (bestBuildAction._mpLazyBuild.baseTooltip or "");
                local matchesRecommended:boolean = false;

                if recBtn.GetToolTipString ~= nil then
                    matchesRecommended = (recBtn:GetToolTipString() == expectedBase);
                else
                    matchesRecommended = (not bestBuildAction.Disabled);
                end

                if matchesRecommended then
                    local myGen:number = s_viewGen;
                    recBtn:RegisterMouseEnterCallback(function()
                        UI.PlaySound("Main_Menu_Mouse_Over");
                        if myGen ~= s_viewGen then return; end
                        local tt = ResolveBuildTooltip(bestBuildAction);
                        if tt ~= nil then
                            recBtn:SetToolTipString(recPrefix .. tt);
                        end
                    end);
                else
                    recBtn:RegisterMouseEnterCallback(PlayRecommendedHoverSound);
                end
            else
                recBtn:RegisterMouseEnterCallback(PlayRecommendedHoverSound);
            end
        end
    end

    -- =======================================================================
    -- Auto Railroad Panel Registration (Single-slot callback; zero event leak)
    -- =======================================================================
    local function RegisterAutoRailroadHook()
        if ExposedMembers ~= nil
            and ExposedMembers.MPPack_AutoRailroad ~= nil
            and ExposedMembers.MPPack_AutoRailroad.RegisterUnitPanelHook ~= nil
        then
            ExposedMembers.MPPack_AutoRailroad.RegisterUnitPanelHook(OnAutoRailroadRefreshUnitPanel);
        end
    end
    RegisterAutoRailroadHook();

    -- =======================================================================
    -- Lifecycle Cleanup (MP Red Line #6)
    -- Only hook ContextPtr:SetShutdown and Events.LocalPlayerChanged when
    -- BASE_OnShutdown is a visible global so we never clobber a local
    -- shutdown handler registered by a base/DLC script. When BASE_OnShutdown
    -- is nil, no extra event listeners are added and Game.GetLocalPlayer()
    -- + s_viewGen guard all hover callbacks safely.
    -- =======================================================================
    if BASE_OnShutdown ~= nil then
        local function OnMPPackLocalPlayerChanged()
            s_viewGen = s_viewGen + 1;
            s_inGetUnitActions = false;
            s_currentUnit = nil;
            s_lastLazyActionHash = nil;
            s_lastLazyParams = nil;
            s_lastLazyRawDisabled = false;
        end

        Events.LocalPlayerChanged.Add(OnMPPackLocalPlayerChanged);
        LuaEvents.MPPack_AutoRailroad_Ready.Add(RegisterAutoRailroadHook);

        function OnShutdown()
            Events.LocalPlayerChanged.Remove(OnMPPackLocalPlayerChanged);
            LuaEvents.MPPack_AutoRailroad_Ready.Remove(RegisterAutoRailroadHook);
            if ExposedMembers ~= nil
                and ExposedMembers.MPPack_AutoRailroad ~= nil
                and ExposedMembers.MPPack_AutoRailroad.UnregisterUnitPanelHook ~= nil
            then
                ExposedMembers.MPPack_AutoRailroad.UnregisterUnitPanelHook();
            end
            OnMPPackLocalPlayerChanged();
            UnitManager = RealUnitManager;
            BASE_OnShutdown();
        end
        ContextPtr:SetShutdown(OnShutdown);
    end
end
