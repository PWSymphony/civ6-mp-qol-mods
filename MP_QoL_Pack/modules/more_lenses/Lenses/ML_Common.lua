-- ===========================================================================
--  More Lenses - Pure-UI Local Settings, Resource Filter & Color Registry
--  Zero GameConfiguration.SetValue, zero PlayerConfigurations:SetValue,
--  zero SQLite database modification (100% Multiplayer Safe).
-- ===========================================================================

local ML_DEFAULT_SETTINGS = {
    ML_AutoApplyBuilderLens = true,
    ML_BuilderLensDisableNothingHighlight = false,
    ML_BuilderLensDisableDangerousHighlight = false,
    ML_AutoApplyScoutLens = true,
    ML_AutoApplyScoutLensExtra = false,
};

local function GetSettingsStore()
    if ExposedMembers.ML_Settings == nil then
        ExposedMembers.ML_Settings = {};
    end
    return ExposedMembers.ML_Settings;
end

function ML_GetSetting(key:string)
    local store = GetSettingsStore();
    if store[key] ~= nil then
        return store[key];
    end
    local defVal = ML_DEFAULT_SETTINGS[key];
    if defVal == nil then
        defVal = false;
    end
    store[key] = defVal;
    return defVal;
end

function ML_SetSetting(key:string, value:boolean)
    local store = GetSettingsStore();
    store[key] = (value == true);
end

function ML_GetResourceFilter(key:string)
    if ExposedMembers.ML_ResourceFilter == nil then
        return nil;
    end
    return ExposedMembers.ML_ResourceFilter[key];
end

function ML_SetResourceFilter(key:string, list:table)
    if ExposedMembers.ML_ResourceFilter == nil then
        ExposedMembers.ML_ResourceFilter = {};
    end
    local copy = {};
    if list then
        for i, v in ipairs(list) do
            copy[i] = v;
        end
    end
    ExposedMembers.ML_ResourceFilter[key] = copy;
end

function ML_CleanupSharedState()
    ExposedMembers.ML_Settings = nil;
    ExposedMembers.ML_ResourceFilter = nil;
end

-- Exact ABGR hex literals (0xAABBGGRR) converted from original morelenses_colors.sql
local ML_CUSTOM_COLORS_HEX = {
    -- Builder lens
    COLOR_BUILDER_LENS_PD          = 0x800000FF, -- (1.0, 0.0, 0.0, 0.5)
    COLOR_BUILDER_LENS_P1          = 0x80FF33FF, -- (1.0, 0.2, 1.0, 0.5)
    COLOR_BUILDER_LENS_P1N         = 0x80FF80FF, -- (1.0, 0.5, 1.0, 0.5)
    COLOR_BUILDER_LENS_P2          = 0x80FF3399, -- (0.6, 0.2, 1.0, 0.5)
    COLOR_BUILDER_LENS_P3          = 0x80FF3333, -- (0.2, 0.2, 1.0, 0.5)
    COLOR_BUILDER_LENS_P4          = 0x80CCCC00, -- (0.0, 0.8, 0.8, 0.5)
    COLOR_BUILDER_LENS_P5          = 0x8066FF66, -- (0.4, 1.0, 0.4, 0.5)
    COLOR_BUILDER_LENS_P6          = 0x8000FFFF, -- (1.0, 1.0, 0.0, 0.5)
    COLOR_BUILDER_LENS_P7          = 0x80ABABAB, -- (0.67, 0.67, 0.67, 0.5)
    COLOR_BUILDER_LENS_PN          = 0x80545454, -- (0.33, 0.33, 0.33, 0.5)

    -- Archaeologist lens
    COLOR_ARTIFACT_ARCH_LENS       = 0x800000FF, -- (1.0, 0.0, 0.0, 0.5)
    COLOR_SHIPWRECK_ARCH_LENS      = 0x8000FF00, -- (0.0, 1.0, 0.0, 0.5)

    -- Gradient 8
    COLOR_GRADIENT8_1              = 0x800D00E6, -- (0.9, 0.0, 0.05, 0.5)
    COLOR_GRADIENT8_2              = 0x80007ACC, -- (0.8, 0.48, 0.0, 0.5)
    COLOR_GRADIENT8_3              = 0x80BFBFBF, -- (0.75, 0.75, 0.75, 0.5)
    COLOR_GRADIENT8_4              = 0x8080FF80, -- (0.5, 1.0, 0.5, 0.5)
    COLOR_GRADIENT8_5              = 0x8000FF00, -- (0.0, 1.0, 0.0, 0.5)
    COLOR_GRADIENT8_6              = 0x80EDFA00, -- (0.0, 0.98, 0.93, 0.5)
    COLOR_GRADIENT8_7              = 0x80FA008F, -- (0.56, 0.0, 0.98, 0.5)
    COLOR_GRADIENT8_8              = 0x80CF00FA, -- (0.98, 0.0, 0.81, 0.5)

    -- Barbarian lens
    COLOR_BARBARIAN_BARB_LENS      = 0x800000FF, -- (1.0, 0.0, 0.0, 0.5)

    -- Resource lens
    COLOR_LUXCONNECTED_RES_LENS    = 0x80F5A6D1, -- (0.82, 0.65, 0.96, 0.5)
    COLOR_LUXNCONNECTED_RES_LENS   = 0x80FF00FF, -- (1.0, 0.0, 1.0, 0.5)
    COLOR_STRATCONNECTED_RES_LENS  = 0x808A8AF5, -- (0.96, 0.54, 0.54, 0.5)
    COLOR_STRATNCONNECTED_RES_LENS = 0x800000FF, -- (1.0, 0.0, 0.0, 0.5)
    COLOR_BONUSCONNECTED_RES_LENS  = 0x8080FF80, -- (0.5, 1.0, 0.5, 0.5)
    COLOR_BONUSNCONNECTED_RES_LENS = 0x8000FF00, -- (0.0, 1.0, 0.0, 0.5)

    -- Wonder & Scout lens
    COLOR_NATURAL_WONDER_LENS      = 0x8000FF00, -- (0.0, 1.0, 0.0, 0.5)
    COLOR_PLAYER_WONDER_LENS       = 0x80FF00FF, -- (1.0, 0.0, 1.0, 0.5)
    COLOR_GHUT_SCOUT_LENS          = 0x80FF00FF, -- (1.0, 0.0, 1.0, 0.5)

    -- Naturalist lens
    COLOR_PARK_NATURALIST_LENS     = 0x8000FF00, -- (0.0, 1.0, 0.0, 0.5)
    COLOR_OK_NATURALIST_LENS       = 0x80FFFF00, -- (0.0, 1.0, 1.0, 0.5)
    COLOR_FIXABLE_NATURALIST_LENS  = 0x80FA008F, -- (0.56, 0.0, 0.98, 0.5)

    -- City manager & Alternate Settler lens
    COLOR_CITY_PLOT_WORKING        = 0x330080FF, -- (1.0, 0.5, 0.0, 0.2)
    COLOR_CITY_PLOT_LOCKED         = 0x3300FF00, -- (0.0, 1.0, 0.0, 0.2)
    COLOR_AREA_LENS_NEUTRAL        = 0x00000000, -- (0.0, 0.0, 0.0, 0.0)
    COLOR_ALT_SETTLER_RESOURCE     = 0x80FF00FF, -- (1.0, 0.0, 1.0, 0.5)
    COLOR_ALT_SETTLER_UNUSABLE     = 0x800000FF, -- (1.0, 0.0, 0.0, 0.5)
    COLOR_ALT_SETTLER_OVERLAP      = 0x80000080, -- (0.5, 0.0, 0.0, 0.5)
    COLOR_ALT_SETTLER_HILL         = 0x8000FF00, -- (0.0, 1.0, 0.0, 0.5)
    COLOR_ALT_SETTLER_REGULAR      = 0x80BFBFBF, -- (0.75, 0.75, 0.75, 0.5)

    -- Named utility colors
    COLOR_MORELENSES_BLACK         = 0x80000000,
    COLOR_MORELENSES_MAROON        = 0x80000080,
    COLOR_MORELENSES_GREEN         = 0x80008000,
    COLOR_MORELENSES_OLIVE         = 0x80008080,
    COLOR_MORELENSES_NAVY          = 0x80800000,
    COLOR_MORELENSES_PURPLE        = 0x80800080,
    COLOR_MORELENSES_TEAL          = 0x80808000,
    COLOR_MORELENSES_SILVER        = 0x80BFBFBF,
    COLOR_MORELENSES_GREY          = 0x80808080,
    COLOR_MORELENSES_RED           = 0x800000FF,
    COLOR_MORELENSES_LIME          = 0x8000FF00,
    COLOR_MORELENSES_YELLOW        = 0x8000FFFF,
    COLOR_MORELENSES_BLUE          = 0x80FF0000,
    COLOR_MORELENSES_MAGENTA       = 0x80FF00FF,
    COLOR_MORELENSES_AQUA          = 0x80FFFF00,
    COLOR_MORELENSES_WHITE         = 0x80FFFFFF,
};

local m_ColorCache = {};

function ML_GetColor(colorName:string)
    local cached = m_ColorCache[colorName];
    if cached ~= nil then
        return cached;
    end
    local hex = ML_CUSTOM_COLORS_HEX[colorName];
    if hex ~= nil then
        local val = UI.GetColorValueFromHexLiteral(hex);
        m_ColorCache[colorName] = val;
        return val;
    end
    local val = UI.GetColorValue(colorName);
    m_ColorCache[colorName] = val;
    return val;
end
