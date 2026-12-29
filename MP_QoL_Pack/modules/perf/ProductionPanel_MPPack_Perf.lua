-- ===========================================================================
-- MP_QoL_Pack Performance Module: ProductionPanel Lazy Item Tooltips
--
-- Pure UI incremental ReplaceUIScript hook (zero full-file override, zero
-- gameplay or multiplayer sync impact).
--
-- Problem: Opening a city's Production / Purchase panel calls ToolTipHelper
-- for every single buildable or purchasable district, building, wonder, unit,
-- and project upfront (often 50-100+ items late game).
--
-- Fix: During GetData(), standard item ToolTipHelper calls are deferred into
-- lightweight per-refresh thunks. Before GetData() returns, any token outside
-- the standard allowlisted item lists (e.g., Heroes mode or custom fields) is
-- eagerly resolved so raw tokens can never leak into UI. On first MouseEnter
-- over an item's Button or Disabled overlay, its thunk runs once and caches
-- the exact vanilla tooltip string across Production and Queue tabs.
-- ===========================================================================

local isHeroesMode:boolean = (GameInfo ~= nil and GameInfo.Kinds ~= nil and GameInfo.Kinds.KIND_HEROCLASS ~= nil);
local files:table = {};
if isHeroesMode then
    table.insert(files, "ProductionPanel_Babylon_Heroes.lua");
end
table.insert(files, "ProductionPanel.lua");

for _, file in ipairs(files) do
    include(file);
    if GetData and PopulateList and PopulateGenericItemData then
        print("MPPack Perf: ProductionPanel loaded base " .. file);
        break;
    end
end

-- Only install hooks if base ProductionPanel functions and ToolTipHelper exist.
if GetData ~= nil and PopulateList ~= nil and PopulateGenericItemData ~= nil and ToolTipHelper ~= nil then
    local RealToolTipHelper = ToolTipHelper;
    local BASE_GetData = GetData;
    local BASE_PopulateList = PopulateList;
    local BASE_PopulateGenericItemData = PopulateGenericItemData;
    local BASE_OnShutdown = OnShutdown;

    local TOKEN_PREFIX:string = "\1MPTT:";
    local TOKEN_PATTERN:string = "\1MPTT:(%d+)\2";

    -- Only items inside these standard GetData() arrays are guaranteed to flow
    -- through PopulateGenericItemData inside PopulateList. Any deferred token
    -- anywhere else in GetData()'s return table is resolved eagerly before return.
    local DEFER_ALLOWED_LISTS:table = {
        DistrictItems     = true,
        BuildingItems     = true,
        UnitItems         = true,
        ProjectItems      = true,
        DistrictPurchases = true,
        BuildingPurchases = true,
        UnitPurchases     = true,
    };

    local s_inGetData:boolean = false;
    local s_inPopulateList:boolean = false;
    local s_dataGen:number = 0;
    local s_nextThunkId:number = 0;
    local s_lazyThunks:table = {};
    local s_activeOwnerID:number = -1;
    local s_activeCityID:number = -1;
    local s_populatedItems:table = {};
    local s_imGen:table = {};

    local function RegisterThunk(fn)
        s_nextThunkId = s_nextThunkId + 1;
        s_lazyThunks[s_nextThunkId] = fn;
        return TOKEN_PREFIX .. tostring(s_nextThunkId) .. "\2";
    end

    local function GetCityByIds(ownerID:number, cityID:number)
        if ownerID == nil or ownerID == -1 or cityID == nil or cityID == -1 then
            return nil;
        end
        local pPlayer = Players[ownerID];
        if pPlayer == nil then return nil; end
        local pCities = pPlayer:GetCities();
        if pCities == nil then return nil; end
        return pCities:FindID(cityID);
    end

    -- Context-local wrapper around ToolTipHelper during GetData().
    -- All methods use (...) on pass-through to preserve exact argument counts
    -- and extra arguments for expansions or compatible mods.
    local wrappedToolTipHelper = {
        GetToolTip = function(...)
            if s_inGetData then
                local argc:number = select("#", ...);
                if argc >= 1 and argc <= 2 then
                    local itemType, playerID = ...;
                    if (type(itemType) == "string" or type(itemType) == "number")
                        and (playerID == nil or type(playerID) == "number")
                    then
                        return RegisterThunk(function()
                            if argc == 1 then
                                return RealToolTipHelper.GetToolTip(itemType) or "";
                            end
                            return RealToolTipHelper.GetToolTip(itemType, playerID) or "";
                        end);
                    end
                end
            end
            return RealToolTipHelper.GetToolTip(...);
        end,

        GetBuildingToolTip = function(...)
            if s_inGetData then
                local argc:number = select("#", ...);
                if argc >= 1 and argc <= 3 then
                    local buildingHash, playerID, pCity = ...;
                    if buildingHash ~= nil and (playerID == nil or type(playerID) == "number") then
                        local ownerID:number = (pCity ~= nil and pCity.GetOwner ~= nil) and pCity:GetOwner() or s_activeOwnerID;
                        local cityID:number = (pCity ~= nil and pCity.GetID ~= nil) and pCity:GetID() or s_activeCityID;
                        local hadCity:boolean = (pCity ~= nil);
                        return RegisterThunk(function()
                            if argc == 1 then
                                return RealToolTipHelper.GetBuildingToolTip(buildingHash) or "";
                            elseif argc == 2 then
                                return RealToolTipHelper.GetBuildingToolTip(buildingHash, playerID) or "";
                            elseif hadCity then
                                local liveCity = GetCityByIds(ownerID, cityID);
                                if liveCity == nil then return ""; end
                                return RealToolTipHelper.GetBuildingToolTip(buildingHash, playerID, liveCity) or "";
                            end
                            return RealToolTipHelper.GetBuildingToolTip(buildingHash, playerID, nil) or "";
                        end);
                    end
                end
            end
            return RealToolTipHelper.GetBuildingToolTip(...);
        end,

        GetUnitToolTip = function(...)
            -- Defer standard units only; Corps & Army buttons bypass PopulateGenericItemData
            -- and are few in number, so compute them eagerly as in vanilla.
            if s_inGetData then
                local argc:number = select("#", ...);
                if argc >= 2 and argc <= 3 then
                    local unitHash, formationType, pBuildQueue = ...;
                    if unitHash ~= nil
                        and formationType == MilitaryFormationTypes.STANDARD_MILITARY_FORMATION
                        and (pBuildQueue == nil or s_activeCityID ~= -1)
                    then
                        local ownerID:number = s_activeOwnerID;
                        local cityID:number = s_activeCityID;
                        local hadQueue:boolean = (pBuildQueue ~= nil);
                        return RegisterThunk(function()
                            if argc == 2 then
                                return RealToolTipHelper.GetUnitToolTip(unitHash, formationType) or "";
                            elseif hadQueue then
                                local liveCity = GetCityByIds(ownerID, cityID);
                                if liveCity == nil then return ""; end
                                return RealToolTipHelper.GetUnitToolTip(unitHash, formationType, liveCity:GetBuildQueue()) or "";
                            end
                            return RealToolTipHelper.GetUnitToolTip(unitHash, formationType, nil) or "";
                        end);
                    end
                end
            end
            return RealToolTipHelper.GetUnitToolTip(...);
        end,

        GetDistrictToolTip = function(...)
            if s_inGetData and select("#", ...) == 1 then
                local districtHash = ...;
                if districtHash ~= nil then
                    return RegisterThunk(function()
                        return RealToolTipHelper.GetDistrictToolTip(districtHash) or "";
                    end);
                end
            end
            return RealToolTipHelper.GetDistrictToolTip(...);
        end,

        GetProjectToolTip = function(...)
            if s_inGetData and select("#", ...) == 1 then
                local projectHash = ...;
                if projectHash ~= nil then
                    return RegisterThunk(function()
                        return RealToolTipHelper.GetProjectToolTip(projectHash) or "";
                    end);
                end
            end
            return RealToolTipHelper.GetProjectToolTip(...);
        end,
    };
    setmetatable(wrappedToolTipHelper, { __index = RealToolTipHelper });
    ToolTipHelper = wrappedToolTipHelper;

    -- =======================================================================
    -- Resolve raw token strings safely (used both lazily on hover and eagerly
    -- for any non-allowlisted fields in GetData()).
    -- =======================================================================
    local function ResolveTokenString(str:string)
        if type(str) ~= "string" or string.find(str, TOKEN_PREFIX, 1, true) == nil then
            return str;
        end
        return (string.gsub(str, TOKEN_PATTERN, function(idStr)
            local fn = s_lazyThunks[tonumber(idStr)];
            if fn == nil then return ""; end
            local ok, res = pcall(fn);
            if ok and type(res) == "string" then
                return res;
            end
            return "";
        end));
    end

    local function ResolveItemTooltip(kItem:table)
        if kItem == nil then return nil; end
        if kItem._mpLazyResolved then
            return kItem.ToolTip;
        end

        local localPlayer:number = Game.GetLocalPlayer();
        if localPlayer == -1 or (s_activeOwnerID ~= -1 and s_activeOwnerID ~= localPlayer) then
            return kItem.ToolTip;
        end

        local source = kItem._mpLazyTemplate or kItem.ToolTip;
        if type(source) ~= "string" or string.find(source, TOKEN_PREFIX, 1, true) == nil then
            kItem._mpLazyTemplate = nil;
            kItem._mpLazyResolved = true;
            return kItem.ToolTip;
        end

        local resolved:string = ResolveTokenString(source);
        kItem.ToolTip = resolved;
        kItem._mpLazyTemplate = nil;
        kItem._mpLazyResolved = true;
        return resolved;
    end

    -- Eagerly resolve any tokens outside allowlisted item.ToolTip fields so
    -- Heroes mode cards, current production, Corps/Army, or custom fields can
    -- never display raw control-character tokens.
    local function SanitizeNonAllowlistedTokens(tbl:table, allowedItemSet:table, visited:table)
        if type(tbl) ~= "table" or visited[tbl] then return; end
        visited[tbl] = true;
        local isAllowedItem:boolean = (allowedItemSet[tbl] == true);
        for k, v in pairs(tbl) do
            local tv = type(v);
            if tv == "string" then
                if not (isAllowedItem and k == "ToolTip")
                    and string.find(v, TOKEN_PREFIX, 1, true) ~= nil
                then
                    tbl[k] = ResolveTokenString(v);
                end
            elseif tv == "table" then
                SanitizeNonAllowlistedTokens(v, allowedItemSet, visited);
            end
        end
    end

    -- =======================================================================
    -- Hook: GetData
    -- Reset thunk table and intercept ToolTipHelper calls for this refresh.
    -- =======================================================================
    function GetData()
        s_dataGen = s_dataGen + 1;
        s_nextThunkId = 0;
        s_lazyThunks = {};

        local pCity = UI.GetHeadSelectedCity();
        if pCity ~= nil then
            s_activeOwnerID = pCity:GetOwner();
            s_activeCityID = pCity:GetID();
        else
            s_activeOwnerID = Game.GetLocalPlayer();
            s_activeCityID = -1;
        end

        s_inGetData = true;
        local ok, result = pcall(BASE_GetData);
        s_inGetData = false;

        if not ok then
            s_lazyThunks = {};
            error(result);
        end
        if type(result) == "table" and s_nextThunkId > 0 then
            local allowedItems:table = {};
            for listKey, _ in pairs(DEFER_ALLOWED_LISTS) do
                local arr = result[listKey];
                if type(arr) == "table" then
                    for _, item in ipairs(arr) do
                        if type(item) == "table" then
                            allowedItems[item] = true;
                            if type(item.Buildings) == "table" then
                                for _, bldg in ipairs(item.Buildings) do
                                    if type(bldg) == "table" then
                                        allowedItems[bldg] = true;
                                    end
                                end
                            end
                        end
                    end
                end
            end
            SanitizeNonAllowlistedTokens(result, allowedItems, {});
        end
        return result;
    end

    -- =======================================================================
    -- Hook: PopulateGenericItemData
    -- Inside PopulateList: replace raw token with localized item name and
    -- queue (instance, item) for lazy hover binding (works across both
    -- PRODUCTION and PROD_QUEUE tabs sharing the same kItem table).
    -- Outside PopulateList (or if hover callback cannot be bound): resolve
    -- synchronously so tooltips never leak raw tokens or degrade to bare names.
    -- =======================================================================
    function PopulateGenericItemData(kInstance, kItem)
        if kItem ~= nil and not kItem._mpLazyResolved then
            local hasToken:boolean = (kItem._mpLazyTemplate ~= nil)
                or (type(kItem.ToolTip) == "string" and string.find(kItem.ToolTip, TOKEN_PREFIX, 1, true) ~= nil);
            if hasToken then
                local canBindHover:boolean = s_inPopulateList
                    and kInstance ~= nil
                    and ((kInstance.Button ~= nil and kInstance.Button.RegisterMouseEnterCallback ~= nil)
                        or (kInstance.Disabled ~= nil and kInstance.Disabled.RegisterMouseEnterCallback ~= nil));

                if canBindHover then
                    if kItem._mpLazyTemplate == nil then
                        kItem._mpLazyTemplate = kItem.ToolTip;
                        kItem.ToolTip = (kItem.Name ~= nil) and Locale.Lookup(kItem.Name) or "";
                    end
                    s_populatedItems[#s_populatedItems + 1] = { instance = kInstance, item = kItem };
                else
                    ResolveItemTooltip(kItem);
                end
            end
        end
        BASE_PopulateGenericItemData(kInstance, kItem);
    end

    -- =======================================================================
    -- Hook: PopulateList
    -- Guarded with pcall so s_inPopulateList / s_populatedItems never leak
    -- on error. Attaches RegisterMouseEnterCallback to both Button and
    -- Disabled container after vanilla sets sound callbacks.
    -- =======================================================================
    function PopulateList(data, listMode, listIM)
        local imKey = listIM or "__default";
        local myImGen = (s_imGen[imKey] or 0) + 1;
        s_imGen[imKey] = myImGen;

        s_populatedItems = {};
        s_inPopulateList = true;
        local ok, err = pcall(BASE_PopulateList, data, listMode, listIM);
        s_inPopulateList = false;

        local items = s_populatedItems;
        s_populatedItems = {};

        if not ok then
            error(err);
        end

        local myGen:number = s_dataGen;
        for i = 1, #items do
            local entry = items[i];
            local inst = entry.instance;
            local item = entry.item;

            local function onButtonHover()
                UI.PlaySound("Main_Menu_Mouse_Over");
                if myGen ~= s_dataGen or myImGen ~= s_imGen[imKey] then return; end
                local tt = ResolveItemTooltip(item);
                if tt ~= nil then
                    if inst.Button ~= nil then inst.Button:SetToolTipString(tt); end
                    if inst.Disabled ~= nil then inst.Disabled:SetToolTipString(tt); end
                end
            end

            local function onDisabledHover()
                if myGen ~= s_dataGen or myImGen ~= s_imGen[imKey] then return; end
                local tt = ResolveItemTooltip(item);
                if tt ~= nil then
                    if inst.Button ~= nil then inst.Button:SetToolTipString(tt); end
                    if inst.Disabled ~= nil then inst.Disabled:SetToolTipString(tt); end
                end
            end

            if inst.Button ~= nil and inst.Button.RegisterMouseEnterCallback ~= nil then
                inst.Button:RegisterMouseEnterCallback(onButtonHover);
            end
            if inst.Disabled ~= nil and inst.Disabled.RegisterMouseEnterCallback ~= nil then
                inst.Disabled:RegisterMouseEnterCallback(onDisabledHover);
            end
        end
    end

    -- =======================================================================
    -- Lifecycle Cleanup (MP Red Line #6)
    -- Only hook ContextPtr:SetShutdown and Events.LocalPlayerChanged when
    -- BASE_OnShutdown is a visible global so we never clobber a local
    -- shutdown handler registered by a base/DLC script.
    -- =======================================================================
    if BASE_OnShutdown ~= nil then
        local function ResetLazyState()
            s_dataGen = s_dataGen + 1;
            s_inGetData = false;
            s_inPopulateList = false;
            s_nextThunkId = 0;
            s_lazyThunks = {};
            s_populatedItems = {};
            s_imGen = {};
            s_activeOwnerID = -1;
            s_activeCityID = -1;
        end

        Events.LocalPlayerChanged.Add(ResetLazyState);

        function OnShutdown()
            Events.LocalPlayerChanged.Remove(ResetLazyState);
            ResetLazyState();
            ToolTipHelper = RealToolTipHelper;
            BASE_OnShutdown();
        end
        ContextPtr:SetShutdown(OnShutdown);
    end
end
