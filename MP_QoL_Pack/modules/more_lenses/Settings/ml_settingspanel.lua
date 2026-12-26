include("ML_Common");

-- ===========================================================================
--  More Lenses Settings Panel (MP Safe: Pure Local UI Memory, zero GameConfiguration writes)
-- ===========================================================================

local function PopulateCheckBox(control, setting_name)
    local current_value = ML_GetSetting(setting_name);
    control:SetSelected(current_value);
    control:RegisterCallback(Mouse.eLClick,
        function()
            local selected = not control:IsSelected();
            control:SetSelected(selected);
            ML_SetSetting(setting_name, selected);
            LuaEvents.ML_SettingsUpdate();
        end
    );
end

function InitButton(control, callbackLClick, callbackRClick)
    control:RegisterCallback(Mouse.eLClick, callbackLClick);
    if callbackRClick ~= nil then
        control:RegisterCallback(Mouse.eRClick, callbackRClick);
    end
    control:RegisterCallback(Mouse.eMouseEnter, function() UI.PlaySound("Main_Menu_Mouse_Over"); end);
end

local function OnOpen()
    ContextPtr:SetHide(false);
end

local function OnClose()
    ContextPtr:SetHide(true);
end

local function ChangeContainer()
    local hudContainer = ContextPtr:LookUpControl("/InGame/HUD");
    if hudContainer and Controls.SettingsPanel then
        Controls.SettingsPanel:ChangeParent(hudContainer);
    end
end

local function OnInit(isReload:boolean)
    if isReload then
        ChangeContainer();
    end
end

local function OnShutdown()
    LuaEvents.ML_ShowSettingsMenu.Remove(OnOpen);
    local hudContainer = ContextPtr:LookUpControl("/InGame/HUD");
    if hudContainer ~= nil and Controls.SettingsPanel ~= nil then
        hudContainer:DestroyChild(Controls.SettingsPanel);
    end
    ML_CleanupSharedState();
end

local function Initialize()
    ContextPtr:SetInitHandler(OnInit);
    ContextPtr:SetShutdown(OnShutdown);

    PopulateCheckBox(Controls.AutoApplyBuilderLensCheckbox, "ML_AutoApplyBuilderLens");
    PopulateCheckBox(Controls.BuilderLensDisableNothing, "ML_BuilderLensDisableNothingHighlight");
    PopulateCheckBox(Controls.BuilderLensDisableDangerous, "ML_BuilderLensDisableDangerousHighlight");
    PopulateCheckBox(Controls.AutoApplyScoutLensCheckbox, "ML_AutoApplyScoutLens");
    PopulateCheckBox(Controls.AutoApplyScoutLensExtraCheckbox, "ML_AutoApplyScoutLensExtra");

    LuaEvents.ML_SettingsUpdate();

    InitButton(Controls.ConfirmButton, OnClose);
    LuaEvents.ML_ShowSettingsMenu.Add(OnOpen);
end

Initialize();
