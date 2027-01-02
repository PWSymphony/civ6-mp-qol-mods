-- ===========================================================================
-- MP_QoL_Pack: Auto Railroad Pathfinder (Pure Lua A* Shortest Path)
--
-- Computes the minimum movement-cost land path between two arbitrary plots
-- [startPlotIndex .. endPlotIndex] for Military Engineer railroad laying:
--   - Trade-route-like preference for flat terrain, existing roads/railroads,
--     and avoiding unnecessary hills/woods/marshes/river crossings.
--   - Strictly excludes water, mountains/impassable tiles, unrevealed fog,
--     and foreign territory without open borders / war / suzerainty.
--   - Admissible heuristic (0.25 * hex distance) guarantees optimal path.
--   - 100% deterministic tie-breaking by plot index (no pairs() iteration).
--   - Zero Gameplay state writes, zero Game.GetRandNum calls.
-- ===========================================================================

MPPack_AutoRailroad_Pathfinder = MPPack_AutoRailroad_Pathfinder or {}

local PF = MPPack_AutoRailroad_Pathfinder

local MIN_EDGE_COST = 0.25
local DEFAULT_MAX_NODES = 12000
local RIVER_CROSSING_PENALTY = 1.5
local NUM_DIRECTIONS = 6

-- Cached static database lookup tables (populated lazily)
local s_CacheBuilt = false
local s_TerrainMoveCost = {}
local s_FeatureMoveCost = {}
local s_RouteMoveCost = {}
local s_RouteSupportsBridges = {}
local s_RailroadIndex = -1

local function EnsureCostCache()
    if s_CacheBuilt then
        return
    end
    s_CacheBuilt = true

    s_TerrainMoveCost = {}
    s_FeatureMoveCost = {}
    s_RouteMoveCost = {}
    s_RouteSupportsBridges = {}
    s_RailroadIndex = -1

    if GameInfo == nil then
        return
    end

    if GameInfo.Terrains then
        for row in GameInfo.Terrains() do
            if row.Index ~= nil then
                s_TerrainMoveCost[row.Index] = tonumber(row.MovementCost) or 1
            end
        end
    end

    if GameInfo.Features then
        for row in GameInfo.Features() do
            if row.Index ~= nil then
                s_FeatureMoveCost[row.Index] = tonumber(row.MovementCost) or 0
            end
        end
    end

    if GameInfo.Routes then
        for row in GameInfo.Routes() do
            if row.Index ~= nil then
                s_RouteMoveCost[row.Index] = tonumber(row.MovementCost) or 1
                s_RouteSupportsBridges[row.Index] = (row.SupportsBridges == true or tonumber(row.SupportsBridges) == 1)
                if row.RouteType == "ROUTE_RAILROAD" then
                    s_RailroadIndex = row.Index
                end
            end
        end
    end
end

function PF.ResetCache()
    s_CacheBuilt = false
end

function PF.GetRailroadIndex()
    EnsureCostCache()
    return s_RailroadIndex
end

-- ===========================================================================
-- Territory & Plot Passability Checks
-- ===========================================================================
local function CanEnterOwnerTerritory(ownerID, playerID)
    if ownerID == nil or ownerID == -1 or ownerID == playerID then
        return true
    end
    if Players == nil then
        return false
    end
    local pLocal = Players[playerID]
    local pOwner = Players[ownerID]
    if pLocal == nil or pOwner == nil then
        return false
    end

    -- Same team always shares borders
    if pLocal.GetTeam ~= nil and pOwner.GetTeam ~= nil then
        if pLocal:GetTeam() == pOwner:GetTeam() then
            return true
        end
    end

    -- Diplomacy: Open Borders or At War
    local pDiplo = pLocal.GetDiplomacy and pLocal:GetDiplomacy() or nil
    if pDiplo ~= nil then
        if pDiplo.IsAtWarWith ~= nil and pDiplo:IsAtWarWith(ownerID) then
            return true
        end
        if pDiplo.HasOpenBordersFrom ~= nil and pDiplo:HasOpenBordersFrom(ownerID) then
            return true
        end
    end

    -- City-State Suzerainty grants border passage
    if pOwner.GetInfluence ~= nil then
        local pInf = pOwner:GetInfluence()
        if pInf ~= nil and pInf.GetSuzerain ~= nil and pInf:GetSuzerain() == playerID then
            return true
        end
    end

    return false
end

function PF.IsPlotValidForRailroad(pPlot, playerID, pVis)
    if pPlot == nil then
        return false
    end
    if pPlot:IsWater() then
        return false
    end
    if pPlot.IsLake ~= nil and pPlot:IsLake() then
        return false
    end
    if pPlot:IsImpassable() then
        return false
    end
    if pPlot.IsMountain ~= nil and pPlot:IsMountain() then
        return false
    end
    if pVis ~= nil and pVis.IsRevealed ~= nil then
        if not pVis:IsRevealed(pPlot:GetX(), pPlot:GetY()) then
            return false
        end
    end
    if not CanEnterOwnerTerritory(pPlot:GetOwner(), playerID) then
        return false
    end
    -- Friendly/allied/suzerain foreign City Centers cannot be entered by support units
    if pPlot.IsCity ~= nil and pPlot:IsCity() and pPlot:GetOwner() ~= playerID then
        return false
    end
    return true
end

local function IsPlotRouteActive(pPlot)
    if pPlot == nil then
        return false
    end
    local r = pPlot:GetRouteType()
    if r == nil or r < 0 then
        return false
    end
    if pPlot.IsRoutePillaged ~= nil and pPlot:IsRoutePillaged() then
        return false
    end
    return true
end

-- ===========================================================================
-- Edge Movement Cost (Trade-Route-Like Minimum Movement Model)
-- ===========================================================================
function PF.GetStepCost(fromPlot, toPlot, playerID, railroadIndex)
    local toRouteActive = IsPlotRouteActive(toPlot)
    local fromRouteActive = IsPlotRouteActive(fromPlot)
    local toRoute = toRouteActive and toPlot:GetRouteType() or -1
    local fromRoute = fromRouteActive and fromPlot:GetRouteType() or -1

    local isRiverCrossing = false
    if fromPlot.IsRiverCrossingToPlot ~= nil then
        isRiverCrossing = fromPlot:IsRiverCrossingToPlot(toPlot)
    end
    local hasBridge = (fromRoute >= 0 and toRoute >= 0 and s_RouteSupportsBridges[fromRoute] == true and s_RouteSupportsBridges[toRoute] == true)

    local cost = 1.0
    if railroadIndex ~= nil and railroadIndex >= 0 and toRoute == railroadIndex then
        -- Prefer reusing existing unpillaged railroads (0.25 railroad-to-railroad, 0.50 entry)
        if fromRoute == railroadIndex then
            cost = 0.25
        else
            cost = 0.50
        end
        if isRiverCrossing and not hasBridge then
            cost = cost + RIVER_CROSSING_PENALTY
        end
    elseif toRoute >= 0 then
        -- Existing unpillaged roads ignore terrain/feature extra cost; only bridge if SupportsBridges=1
        local roadCost = s_RouteMoveCost[toRoute]
        if roadCost == nil or roadCost < MIN_EDGE_COST then
            roadCost = 1.0
        end
        cost = roadCost
        if isRiverCrossing and not hasBridge then
            cost = cost + RIVER_CROSSING_PENALTY
        end
    else
        -- Unimproved route tile: Terrain + Feature + River Crossing penalty
        local terrainIdx = toPlot:GetTerrainType()
        local featureIdx = toPlot:GetFeatureType()
        local tCost = (terrainIdx ~= nil and s_TerrainMoveCost[terrainIdx]) or 1
        local fCost = (featureIdx ~= nil and featureIdx ~= -1 and s_FeatureMoveCost[featureIdx]) or 0
        cost = tCost + fCost
        if cost < 1.0 then
            cost = 1.0
        end

        -- River crossing without a bridged road stalls movement
        if isRiverCrossing then
            cost = cost + RIVER_CROSSING_PENALTY
        end
    end

    -- Tiny deterministic tie-breakers (never override real movement cost):
    --   +0.001 per step (prefer fewer tiles on equal cost)
    --   +0.002 outside own territory (prefer staying inside own borders on ties)
    cost = cost + 0.001
    if toPlot:GetOwner() ~= playerID then
        cost = cost + 0.002
    end
    return cost
end

-- ===========================================================================
-- Binary Min-Heap for A* (Deterministic comparison by f, g, plotIdx)
-- ===========================================================================
local function HeapPush(heap, node)
    local idx = #heap + 1
    heap[idx] = node
    while idx > 1 do
        local parent = math.floor(idx / 2)
        local pNode = heap[parent]
        local cNode = heap[idx]
        if cNode.f < pNode.f
            or (cNode.f == pNode.f and (cNode.g < pNode.g or (cNode.g == pNode.g and cNode.id < pNode.id)))
        then
            heap[parent] = cNode
            heap[idx] = pNode
            idx = parent
        else
            break
        end
    end
end

local function HeapPop(heap)
    local count = #heap
    if count == 0 then
        return nil
    end
    local top = heap[1]
    if count == 1 then
        heap[1] = nil
        return top
    end
    heap[1] = heap[count]
    heap[count] = nil
    count = count - 1

    local idx = 1
    while true do
        local left = idx * 2
        if left > count then
            break
        end
        local right = left + 1
        local smallest = left
        if right <= count then
            local lNode = heap[left]
            local rNode = heap[right]
            if rNode.f < lNode.f
                or (rNode.f == lNode.f and (rNode.g < lNode.g or (rNode.g == lNode.g and rNode.id < lNode.id)))
            then
                smallest = right
            end
        end
        local cur = heap[idx]
        local sm = heap[smallest]
        if sm.f < cur.f
            or (sm.f == cur.f and (sm.g < cur.g or (sm.g == cur.g and sm.id < cur.id)))
        then
            heap[idx] = sm
            heap[smallest] = cur
            idx = smallest
        else
            break
        end
    end
    return top
end

-- ===========================================================================
-- Estimate turns needed for a Military Engineer to build along `plots`
-- ===========================================================================
function PF.EstimatePathStats(plots, totalCost, railroadIndex, baseMoves)
    local buildCount = 0
    local resourceBuildCount = 0
    local existingCount = 0
    local totalTiles = #plots
    local moveBudget = tonumber(baseMoves) or 2
    if moveBudget < 1 then
        moveBudget = 2
    end

    -- Simulate approximate turn consumption:
    -- Entering tile i (for i >= 2) costs step movement; building railroad costs 1 MP.
    local turns = 0
    local remMP = moveBudget

    for i = 1, totalTiles do
        local pPlot = Map.GetPlotByIndex(plots[i])
        if i > 1 and pPlot ~= nil then
            local prevPlot = Map.GetPlotByIndex(plots[i - 1])
            local stepMP = 1
            if prevPlot ~= nil then
                -- By the time the engineer steps from prevPlot (which will have a railroad built on it,
                -- supporting bridges) onto pPlot, railroad-to-railroad (0.25) applies if pPlot already
                -- has an unpillaged railroad.
                local toActive = IsPlotRouteActive(pPlot)
                local toRoute = toActive and pPlot:GetRouteType() or -1
                local isRiver = (prevPlot.IsRiverCrossingToPlot ~= nil and prevPlot:IsRiverCrossingToPlot(pPlot))
                local riverMP = (moveBudget >= 3) and 3 or moveBudget
                if railroadIndex >= 0 and toRoute == railroadIndex then
                    stepMP = 0.25
                elseif toRoute >= 0 then
                    stepMP = s_RouteMoveCost[toRoute] or 1
                    if isRiver and not s_RouteSupportsBridges[toRoute] then
                        stepMP = math.max(stepMP, riverMP)
                    end
                else
                    local tCost = s_TerrainMoveCost[pPlot:GetTerrainType()] or 1
                    local fIdx = pPlot:GetFeatureType()
                    local fCost = (fIdx ~= nil and fIdx ~= -1 and s_FeatureMoveCost[fIdx]) or 0
                    stepMP = math.max(1, tCost + fCost)
                    if isRiver then
                        stepMP = math.max(stepMP, riverMP)
                    end
                end
            end
            if remMP <= 0 or (remMP < stepMP and remMP < moveBudget) then
                turns = turns + 1
                remMP = moveBudget
            end
            remMP = math.max(0, remMP - stepMP)
        end

        local hasRail = (pPlot ~= nil and railroadIndex >= 0 and IsPlotRouteActive(pPlot) and pPlot:GetRouteType() == railroadIndex)
        local isPillagedRail = (pPlot ~= nil and railroadIndex >= 0 and pPlot:GetRouteType() == railroadIndex and not IsPlotRouteActive(pPlot))
        if hasRail then
            existingCount = existingCount + 1
        else
            buildCount = buildCount + 1
            if not isPillagedRail then
                resourceBuildCount = resourceBuildCount + 1
            end
            if remMP <= 0 then
                turns = turns + 1
                remMP = moveBudget
            end
            remMP = math.max(0, remMP - 1)
        end
    end

    if buildCount > 0 then
        turns = turns + 1
    end

    return {
        plots = plots,
        totalCost = totalCost or 0,
        totalTiles = totalTiles,
        buildCount = buildCount,
        resourceBuildCount = resourceBuildCount,
        existingCount = existingCount,
        estimatedTurns = turns,
    }
end

local function GetPlotAreaId(pPlot)
    if pPlot == nil then
        return nil
    end
    if pPlot.GetAreaID ~= nil then
        local id = pPlot:GetAreaID()
        if type(id) == "number" then
            return id
        end
    end
    if pPlot.GetAreaId ~= nil then
        local id = pPlot:GetAreaId()
        if type(id) == "number" then
            return id
        end
    end
    if pPlot.GetArea ~= nil then
        local area = pPlot:GetArea()
        if type(area) == "number" then
            return area
        elseif area ~= nil and area.GetID ~= nil then
            local id = area:GetID()
            if type(id) == "number" then
                return id
            end
        end
    end
    return nil
end

-- ===========================================================================
-- Main A* Entry Point: Find optimal land railroad path between A and B
-- ===========================================================================
function PF.FindRailroadPath(startPlotIndex, endPlotIndex, playerID, options)
    EnsureCostCache()

    if startPlotIndex == nil or endPlotIndex == nil or startPlotIndex < 0 or endPlotIndex < 0 then
        return nil, "LOC_MPPACK_AUTORAIL_ERR_INVALID_PLOT"
    end

    local startPlot = Map.GetPlotByIndex(startPlotIndex)
    local endPlot = Map.GetPlotByIndex(endPlotIndex)
    if startPlot == nil or endPlot == nil then
        return nil, "LOC_MPPACK_AUTORAIL_ERR_INVALID_PLOT"
    end

    local pVis = (PlayersVisibility ~= nil and playerID ~= nil and playerID >= 0)
        and PlayersVisibility[playerID] or nil

    if not PF.IsPlotValidForRailroad(startPlot, playerID, pVis) then
        return nil, "LOC_MPPACK_AUTORAIL_ERR_INVALID_START"
    end
    if not PF.IsPlotValidForRailroad(endPlot, playerID, pVis) then
        return nil, "LOC_MPPACK_AUTORAIL_ERR_INVALID_END"
    end

    local railroadIndex = (options and options.railroadIndex) or s_RailroadIndex
    local baseMoves = (options and options.baseMoves) or 2

    if startPlotIndex == endPlotIndex then
        return PF.EstimatePathStats({ startPlotIndex }, 0, railroadIndex, baseMoves), nil
    end

    -- O(1) landmass prune using numeric Area ID (never compare proxy object references)
    local startAreaId = GetPlotAreaId(startPlot)
    local endAreaId = GetPlotAreaId(endPlot)
    if type(startAreaId) == "number" and type(endAreaId) == "number" and startAreaId ~= endAreaId then
        return nil, "LOC_MPPACK_AUTORAIL_ERR_NO_PATH"
    end

    local endX, endY = endPlot:GetX(), endPlot:GetY()
    local maxNodes = (options and options.maxNodes) or DEFAULT_MAX_NODES
    local avoidPlotFn = options and options.avoidPlotFn or nil

    local openHeap = {}
    local gScore = {}
    local cameFrom = {}
    local closed = {}

    local startH = Map.GetPlotDistance(startPlot:GetX(), startPlot:GetY(), endX, endY) * MIN_EDGE_COST
    gScore[startPlotIndex] = 0
    HeapPush(openHeap, { id = startPlotIndex, g = 0, f = startH })

    local expanded = 0
    local found = false

    while #openHeap > 0 do
        local current = HeapPop(openHeap)
        local curId = current.id

        if not closed[curId] then
            if curId == endPlotIndex then
                found = true
                break
            end

            closed[curId] = true
            expanded = expanded + 1
            if expanded > maxNodes then
                break
            end

            local curPlot = Map.GetPlotByIndex(curId)
            if curPlot ~= nil then
                local cx, cy = curPlot:GetX(), curPlot:GetY()
                local curG = gScore[curId]

                for dir = 0, NUM_DIRECTIONS - 1 do
                    local adjPlot = Map.GetAdjacentPlot(cx, cy, dir)
                    if adjPlot ~= nil then
                        local adjId = adjPlot:GetIndex()
                        if not closed[adjId]
                            and PF.IsPlotValidForRailroad(adjPlot, playerID, pVis)
                            and (adjId == endPlotIndex or avoidPlotFn == nil or not avoidPlotFn(adjPlot, adjId))
                        then
                            local stepCost = PF.GetStepCost(curPlot, adjPlot, playerID, railroadIndex)
                            local tentativeG = curG + stepCost
                            local prevG = gScore[adjId]
                            if prevG == nil or tentativeG < prevG then
                                cameFrom[adjId] = curId
                                gScore[adjId] = tentativeG
                                local h = Map.GetPlotDistance(adjPlot:GetX(), adjPlot:GetY(), endX, endY) * MIN_EDGE_COST
                                HeapPush(openHeap, { id = adjId, g = tentativeG, f = tentativeG + h })
                            end
                        end
                    end
                end
            end
        end
    end

    if not found then
        return nil, "LOC_MPPACK_AUTORAIL_ERR_NO_PATH"
    end

    -- Reconstruct path [startPlotIndex .. endPlotIndex]
    local rev = {}
    local node = endPlotIndex
    while node ~= nil do
        rev[#rev + 1] = node
        if node == startPlotIndex then
            break
        end
        node = cameFrom[node]
    end

    local plots = {}
    for i = #rev, 1, -1 do
        plots[#plots + 1] = rev[i]
    end

    return PF.EstimatePathStats(plots, gScore[endPlotIndex], railroadIndex, baseMoves), nil
end
