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
-- lightweight per-refresh thunks. ProductionPanel still composes all cost,
-- maintenance, failure-reason, and affordability suffixes normally. On first
-- MouseEnter over an item's Button or Disabled overlay, its ToolTipHelper
-- thunk runs once and caches the exact vanilla tooltip string.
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
    -- Captures lightweight primitive IDs instead of userdata pointers so hover
    -- resolution stays safe even if city state changes before hover.
    local wrappedToolTipHelper = {
        GetToolTip = function(itemType, playerID)
            if s_inGetData and itemType ~= nil then
                return RegisterThunk(function()
                    return RealToolTipHelper.GetToolTip(itemType, playerID) or "";
                end);
            end
            return RealToolTipHelper.GetToolTip(itemType, playerID);
        end,

        GetBuildingToolTip = function(buildingHash, playerID, pCity)
            if s_inGetData and buildingHash ~= nil then
                local ownerID = (pCity ~= nil and pCity.GetOwner ~= nil) and pCity:GetOwner() or s_activeOwnerID;
                local cityID = (pCity ~= nil and pCity.GetID ~= nil) and pCity:GetID() or s_activeCityID;
                local hadCity = (pCity ~= nil);
                return RegisterThunk(function()
                    if hadCity then
                        local liveCity = GetCityByIds(ownerID, cityID);
                        if liveCity == nil then return ""; end
                        return RealToolTipHelper.GetBuildingToolTip(buildingHash, playerID, liveCity) or "";
                    end
                    return RealToolTipHelper.GetBuildingToolTip(buildingHash, playerID, nil) or "";
                end);
            end
            return RealToolTipHelper.GetBuildingToolTip(buildingHash, playerID, pCity);
        end,

        GetUnitToolTip = function(unitHash, formationType, pBuildQueue)
            -- Defer standard units only; Corps & Army buttons bypass PopulateGenericItemData
            -- and are few in number, so compute them eagerly as in vanilla.
            if s_inGetData
                and unitHash ~= nil
                and formationType == MilitaryFormationTypes.STANDARD_MILITARY_FORMATION
                and (pBuildQueue == nil or s_activeCityID ~= -1)
            then
                local ownerID = s_activeOwnerID;
                local cityID = s_activeCityID;
                local hadQueue = (pBuildQueue ~= nil);
                return RegisterThunk(function()
                    if hadQueue then
                        local liveCity = GetCityByIds(ownerID, cityID);
                        if liveCity == nil then return ""; end
                        return RealToolTipHelper.GetUnitToolTip(unitHash, formationType, liveCity:GetBuildQueue()) or "";
                    end
                    return RealToolTipHelper.GetUnitToolTip(unitHash, formationType, nil) or "";
                end);
            end
            return RealToolTipHelper.GetUnitToolTip(unitHash, formationType, pBuildQueue);
        end,

        GetDistrictToolTip = function(districtHash)
            if s_inGetData and districtHash ~= nil then
                return RegisterThunk(function()
                    return RealToolTipHelper.GetDistrictToolTip(districtHash) or "";
                end);
            end
            return RealToolTipHelper.GetDistrictToolTip(districtHash);
        end,

        GetProjectToolTip = function(projectHash)
            if s_inGetData and projectHash ~= nil then
                return RegisterThunk(function()
                    return RealToolTipHelper.GetProjectToolTip(projectHash) or "";
                end);
            end
            return RealToolTipHelper.GetProjectToolTip(projectHash);
        end,
    };
    setmetatable(wrappedToolTipHelper, { __index = RealToolTipHelper });
    ToolTipHelper = wrappedToolTipHelper;

    -- =======================================================================
    local function ResolveTokenString(str:string)
        return string.gsub(str, TOKEN_PATTERN, function(idStr)
            local fn = s_lazyThunks[tonumber(idStr)];
            if fn == nil then return ""; end
            local ok, res = pcall(fn);
            if ok and type(res) == "string" then
                return res;
            end
            return "";
        end);
    end

    -- Resolve deferred tooltip token(s) on first hover and cache on kItem.
    -- =======================================================================
    local function ResolveItemTooltip(kItem:table)
        if kItem == nil then return nil; end
        if kItem._mpLazyResolved then
            return kItem.ToolTip;
        end
        local template = kItem._mpLazyTemplate;
        if template == nil then
            if type(kItem.ToolTip) == "string" and string.find(kItem.ToolTip, TOKEN_PREFIX, 1, true) ~= nil then
                template = kItem.ToolTip;
            else
                return kItem.ToolTip;
            end
        end

        local resolved = ResolveTokenString(template);

        kItem.ToolTip = resolved;
        kItem._mpLazyTemplate = nil;
        kItem._mpLazyResolved = true;
        return resolved;
    end

    -- Vanilla ProductionPanel.lua GetData() list keys whose item.ToolTip flows
    -- through PopulateList -> PopulateGenericItemData. Inside these lists, we
    -- keep item.ToolTip lazy (and recurse into nested item.Buildings) while
    -- eagerly resolving any stray token on non-ToolTip fields or other keys.
    local LAZY_LIST_KEYS:table = {
        DistrictItems     = true,
        BuildingItems     = true,
        UnitItems         = true,
        ProjectItems      = true,
        DistrictPurchases = true,
        BuildingPurchases = true,
        UnitPurchases     = true,
        Buildings         = true,
        Wonders           = true,
        Districts         = true,
        Units             = true,
        Projects          = true,
        Purchases         = true,
    };

    local function ResolveStrayTokens(tbl, visited, inLazyItem)
        if type(tbl) ~= "table" then return; end
        visited = visited or {};
        if visited[tbl] then return; end
        visited[tbl] = true;
        for k, v in pairs(tbl) do
            if inLazyItem and k == "ToolTip" then
                -- Keep item.ToolTip deferred for PopulateList hover resolution.
            elseif LAZY_LIST_KEYS[k] and type(v) == "table" then
                visited[v] = true;
                for _, item in pairs(v) do
                    if type(item) == "table" then
                        ResolveStrayTokens(item, visited, true);
                    end
                end
            elseif type(v) == "string" and string.find(v, TOKEN_PREFIX, 1, true) ~= nil then
                tbl[k] = ResolveTokenString(v);
            elseif type(v) == "table" then
                ResolveStrayTokens(v, visited, false);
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
        if type(result) == "table" then
            ResolveStrayTokens(result);
        end
        return result;
    end

    -- =======================================================================
    -- Hook: PopulateGenericItemData
    -- Replace raw token with localized item name before vanilla sets tooltips,
    -- and queue (instance, item) for lazy hover binding (works across both
    -- PRODUCTION and PROD_QUEUE tabs sharing the same kItem table).
    -- If invoked outside PopulateList, resolve eagerly so no raw token leaks.
    -- =======================================================================
    function PopulateGenericItemData(kInstance, kItem)
        if kItem ~= nil and not kItem._mpLazyResolved then
            if not s_inPopulateList then
                ResolveItemTooltip(kItem);
            else
                if kItem._mpLazyTemplate == nil
                    and type(kItem.ToolTip) == "string"
                    and string.find(kItem.ToolTip, TOKEN_PREFIX, 1, true) ~= nil
                then
                    kItem._mpLazyTemplate = kItem.ToolTip;
                    kItem.ToolTip = (kItem.Name ~= nil) and Locale.Lookup(kItem.Name) or "";
                end
                if kItem._mpLazyTemplate ~= nil and kInstance ~= nil then
                    s_populatedItems[#s_populatedItems + 1] = { instance = kInstance, item = kItem };
                end
            end
        end
        BASE_PopulateGenericItemData(kInstance, kItem);
    end

    -- =======================================================================
    -- Hook: PopulateList
    -- After vanilla finishes populating rows and sound callbacks, attach
    -- RegisterMouseEnterCallback to both Button and Disabled container.
    -- =======================================================================
    function PopulateList(data, listMode, listIM)
        local imKey = listIM or "__default";
        local myImGen = (s_imGen[imKey] or 0) + 1;
        s_imGen[imKey] = myImGen;

        s_populatedItems = {};
        s_inPopulateList = true;
        local ok, err = pcall(BASE_PopulateList, data, listMode, listIM);
        s_inPopulateList = false;
        if not ok then
            s_populatedItems = {};
            error(err);
        end

        local myGen = s_dataGen;
        local items = s_populatedItems;
        s_populatedItems = {};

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
    -- =======================================================================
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
        if BASE_OnShutdown ~= nil then
            BASE_OnShutdown();
        end
    end
    ContextPtr:SetShutdown(OnShutdown);
end
