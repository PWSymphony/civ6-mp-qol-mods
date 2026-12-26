-- =======================================================================
-- Detailed Map Tacks - Local UI MapPinSubject Manager (MP Safe)
--
-- Stores calculated yield strings, tooltips, and placement validity
-- strictly in local UI memory (ExposedMembers.DMT_LocalCache).
-- NEVER writes to PlayerConfigurations:SetValue or calls
-- Network.BroadcastPlayerInfo() for yield updates.
-- =======================================================================

local function GetLocalStore()
    if ExposedMembers.DMT_LocalCache == nil then
        ExposedMembers.DMT_LocalCache = {};
    end
    return ExposedMembers.DMT_LocalCache;
end

local function GetPlayerMapPinTable(playerID:number, createIfMissing:boolean)
    local store = GetLocalStore();
    local tbl = store[playerID];
    if tbl == nil and createIfMissing then
        tbl = {};
        store[playerID] = tbl;
    end
    return tbl;
end

local bDirtyPlayers = {};

function GetMapPinSubjectCacheKey(posX:number, posY:number)
    return posX .. "_" .. posY;
end

function ClearAllMapPinSubjects(playerID:number)
    local store = GetLocalStore();
    if playerID ~= nil then
        store[playerID] = {};
        bDirtyPlayers[playerID] = true;
    else
        ExposedMembers.DMT_LocalCache = {};
    end
end

function ClearMapPinSubject(playerID:number, posX:number, posY:number)
    UpdateMapPinSubject(playerID, posX, posY, nil);
end

function GetMapPinSubject(playerID:number, posX:number, posY:number)
    local tbl = GetPlayerMapPinTable(playerID, false);
    if tbl == nil then return nil; end
    return tbl[GetMapPinSubjectCacheKey(posX, posY)];
end

function GetAdjacentMapPinSubjects(playerID:number, posX:number, posY:number)
    local tbl = GetPlayerMapPinTable(playerID, false);
    local adjPins = {};
    if tbl == nil then return adjPins; end
    local adjPlots = Map.GetAdjacentPlots(posX, posY);
    if adjPlots then
        for _, plot in pairs(adjPlots) do
            if plot ~= nil then
                local pinSubject = tbl[GetMapPinSubjectCacheKey(plot:GetX(), plot:GetY())];
                if pinSubject then
                    table.insert(adjPins, pinSubject);
                end
            end
        end
    end
    return adjPins;
end

function GetSelfAndAdjacentMapPinSubjects(playerID:number, posX:number, posY:number)
    local pins = {};
    local currentPin = GetMapPinSubject(playerID, posX, posY);
    if currentPin ~= nil then
        table.insert(pins, currentPin);
    end
    local adjPins = GetAdjacentMapPinSubjects(playerID, posX, posY);
    for _, adjPin in ipairs(adjPins) do
        table.insert(pins, adjPin);
    end
    return pins;
end

function GetAllMapPinSubjectsOnPlots(playerID:number, plots:table)
    local tbl = GetPlayerMapPinTable(playerID, false);
    local allPins = {};
    if tbl == nil or plots == nil then return allPins; end
    for _, plot in pairs(plots) do
        if plot ~= nil then
            local pinSubject = tbl[GetMapPinSubjectCacheKey(plot:GetX(), plot:GetY())];
            if pinSubject then
                table.insert(allPins, pinSubject);
            end
        end
    end
    return allPins;
end

function GetAllMapPinSubjects(playerID:number)
    local tbl = GetPlayerMapPinTable(playerID, false);
    local allPins = {};
    if tbl == nil then return allPins; end
    for _, pinSubject in pairs(tbl) do
        table.insert(allPins, pinSubject);
    end
    return allPins;
end

function UpdateMapPinSubject(playerID:number, posX:number, posY:number, pinSubject:table)
    local tbl = GetPlayerMapPinTable(playerID, true);
    local key = GetMapPinSubjectCacheKey(posX, posY);
    local savedPinSubject = tbl[key];
    if DeepCompare(savedPinSubject, pinSubject) then
        return;
    end
    tbl[key] = pinSubject;
    bDirtyPlayers[playerID] = true;
end

-- Pure local UI refresh notification (zero Network.BroadcastPlayerInfo).
function BroadcastMapPinSubjects(targetPlayerID:number)
    if targetPlayerID ~= nil then
        if bDirtyPlayers[targetPlayerID] then
            bDirtyPlayers[targetPlayerID] = nil;
            LuaEvents.DMT_RefreshMapPins(targetPlayerID);
        end
        return;
    end

    local hasAny = false;
    for pid, _ in pairs(bDirtyPlayers) do
        hasAny = true;
        bDirtyPlayers[pid] = nil;
        LuaEvents.DMT_RefreshMapPins(pid);
    end
    if not hasAny then
        return;
    end
end

function CleanupLocalMapPinCache()
    bDirtyPlayers = {};
    ExposedMembers.DMT_LocalCache = nil;
end

-- ===========================================================================
--  Recursively compare two tables (ignoring metatable)
-- ===========================================================================
function DeepCompare(table1, table2)
    local avoid_loops = {};

    local function recurse(t1, t2)
        if type(t1) ~= type(t2) then return false; end
        if type(t1) ~= "table" then return (t1 == t2); end

        if avoid_loops[t1] then return avoid_loops[t1] == t2; end
        avoid_loops[t1] = t2;

        local t2keys = {};
        local t2tablekeys = {};
        for k, _ in pairs(t2) do
            if type(k) == "table" then table.insert(t2tablekeys, k); end
            t2keys[k] = true;
        end

        for k1, v1 in pairs(t1) do
            local v2 = t2[k1];
            if type(k1) == "table" then
                local ok = false;
                for i, tk in ipairs(t2tablekeys) do
                    if DeepCompare(k1, tk) and recurse(v1, t2[tk]) then
                        table.remove(t2tablekeys, i);
                        t2keys[tk] = nil;
                        ok = true;
                        break;
                    end
                end
                if not ok then return false; end
            else
                if v2 == nil then return false; end
                t2keys[k1] = nil;
                if not recurse(v1, v2) then return false; end
            end
        end
        if next(t2keys) then return false; end
        return true;
    end

    return recurse(table1, table2);
end
