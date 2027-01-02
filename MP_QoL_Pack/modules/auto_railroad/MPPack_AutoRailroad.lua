-- ===========================================================================
-- MP_QoL_Pack: Batch Auto-Build Railroad (Pure UI, MP-Hardened State Machine)
--
-- Features:
--   - Appears in UnitPanel's BUILD action box right beside vanilla Build Railroad
--     once Railroad (Steam Power) is unlocked on Military Engineers (or any
--     unit in Route_ValidBuildUnits for ROUTE_RAILROAD).
--   - Two-point plot selection mode (Pick Start A -> Pick End B with live
--     minimum-movement A* path preview, resource cost & turn estimate).
--   - Builds Railroads along the full inclusive path [A .. B], automatically
--     travelling to the closer endpoint first and skipping existing Railroads.
--   - Serialized async state machine using official UnitManager.RequestOperation
--     (BUILD_ROUTE / MOVE_TO / SKIP_TURN) with tokenized watchdog timeouts.
--   - Automatically skips turns when remaining MP cannot enter the next tile so
--     the player is not interrupted mid-route; upon completing the final tile
--     (or pausing on resource shortage / obstruction), exits automation cleanly
--     so the unit returns to native idle state and prompts "Unit Needs Orders".
--   - 100% Pure UI: zero Gameplay scripts, zero DB writes, zero config writes,
--     full LocalPlayerChanged & OnShutdown cleanup.
-- ===========================================================================

include("MPPack_AutoRailroad_Pathfinder")

local PF = MPPack_AutoRailroad_Pathfinder

-- Selection Stages
local STAGE_NONE       = 0
local STAGE_PICK_START = 1
local STAGE_PICK_END   = 2

-- Task Phases
local PHASE_TRAVEL_TO_START = "TRAVEL_TO_START"
local PHASE_LAYING          = "LAYING"

-- Pending Operations
local OP_NONE          = nil
local OP_MOVE_TO_START = "MOVE_TO_START"
local OP_BUILD_ROUTE   = "BUILD_ROUTE"
local OP_REPAIR_ROUTE  = "REPAIR_ROUTE"
local OP_MOVE_STEP     = "MOVE_STEP"

local HOVER_POLL_INTERVAL = 3
local MAX_BLOCKED_TURNS   = 2
local MAX_BUILD_RETRIES   = 1

-- Static DB Cache
local m_Initialized           = false
local m_RailroadIndex         = -1
local m_RailroadPrereqTechIdx = nil
local m_RailroadUnitTypes     = {}  -- unitTypeIndex -> true
local m_RailroadResourceCosts = {}  -- array of { index, amount, name, iconString }
local m_RouteSupportsBridges  = {}  -- routeIndex -> boolean
local m_MountainTunnelImpIdx  = -1
local m_HarborDistrictIdx     = -1
local m_BuildRouteOpHash      = nil
local m_RepairOpHash          = nil
local m_MoveToOpHash          = nil
local m_SkipTurnOpHash        = nil
local m_CancelCmdHash         = nil

-- Lens Layers
local m_SelectLensLayer = nil
local m_ActiveLensLayer = nil
local m_SelectLayerOn   = false
local m_ActiveLayerOn   = false

-- Runtime UI State (Pure local memory — never written to GameConfiguration/PlayerConfigurations)
local m_LocalPlayerID    = -1
local m_UnitPanelHooked  = false
local m_UnitPanelRefresh = nil
local m_FallbackMounted  = false

-- Plot Selection State
local m_SelectStage      = STAGE_NONE
local m_SelectUnitID     = -1
local m_StartPlotID      = -1
local m_LastHoverPlotID  = -1
local m_LastPreviewPath  = nil
local m_LastPreviewErr   = nil
local m_CancelHoverPoll  = nil

-- Toast / Banner Locate Target
local m_ToastMode        = false
local m_LocateUnitID     = -1

-- Automation Tasks & Serial Pump
local m_Tasks            = {}  -- unitID -> task table
local m_InFlightUnitID   = nil
local m_IsIssuingOp      = false
local m_DispatchToken    = 0
local m_StepToken        = 0
local m_ToastToken       = 0

-- Forward Declarations
local ProcessNextTask
local ScheduleDispatch
local RefreshUnitPanelUI
local RefreshFallbackButton
local ClearAllHighlights
local RefreshSelectedUnitHighlight
local ExitSelectionMode

-- ===========================================================================
-- Database Initialization (Read-only)
-- ===========================================================================
local function BuildDatabaseCache()
    m_RailroadIndex = -1
    m_RailroadPrereqTechIdx = nil
    m_RailroadUnitTypes = {}
    m_RailroadResourceCosts = {}

    if GameInfo == nil then
        return
    end

    local rrRow = GameInfo.Routes and GameInfo.Routes["ROUTE_RAILROAD"] or nil
    if rrRow == nil then
        -- Base game / Expansion1 without Gathering Storm Railroads
        return
    end
    m_RailroadIndex = rrRow.Index

    -- Prerequisite Tech (Gathering Storm uses Routes_XP2.PrereqTech or Routes.PrereqTech)
    local prereqTechType = rrRow.PrereqTech
    if prereqTechType == nil and GameInfo.Routes_XP2 then
        local xp2Row = GameInfo.Routes_XP2["ROUTE_RAILROAD"]
        if xp2Row ~= nil and xp2Row.PrereqTech ~= nil then
            prereqTechType = xp2Row.PrereqTech
        end
    end
    if prereqTechType == nil then
        prereqTechType = "TECH_STEAM_POWER"
    end
    if GameInfo.Technologies and GameInfo.Technologies[prereqTechType] then
        m_RailroadPrereqTechIdx = GameInfo.Technologies[prereqTechType].Index
    end

    -- Valid Railroad Builder Units from Route_ValidBuildUnits (+ Military Engineer & replacements)
    local baseUnitTypes = {}
    if GameInfo.Route_ValidBuildUnits then
        for row in GameInfo.Route_ValidBuildUnits() do
            if row.RouteType == "ROUTE_RAILROAD" and row.UnitType ~= nil then
                baseUnitTypes[row.UnitType] = true
            end
        end
    end
    baseUnitTypes["UNIT_MILITARY_ENGINEER"] = true

    for unitType, _ in pairs(baseUnitTypes) do
        local uRow = GameInfo.Units and GameInfo.Units[unitType] or nil
        if uRow ~= nil then
            m_RailroadUnitTypes[uRow.Index] = true
        end
    end
    if GameInfo.UnitReplaces then
        for row in GameInfo.UnitReplaces() do
            if baseUnitTypes[row.ReplacesUnitType] then
                local uRow = GameInfo.Units and GameInfo.Units[row.CivUniqueUnitType] or nil
                if uRow ~= nil then
                    m_RailroadUnitTypes[uRow.Index] = true
                end
            end
        end
    end

    -- Resource Costs for ROUTE_RAILROAD (respect balance mods that clear costs when table exists)
    if GameInfo.Route_ResourceCosts ~= nil then
        for row in GameInfo.Route_ResourceCosts() do
            if row.RouteType == "ROUTE_RAILROAD" and row.ResourceType ~= nil then
                local resRow = GameInfo.Resources and GameInfo.Resources[row.ResourceType] or nil
                local amt = tonumber(row.BuildWithUnitCost)
                if amt == nil then
                    amt = tonumber(row.Cost)
                end
                if amt == nil then
                    amt = 1
                end
                if resRow ~= nil and amt > 0 then
                    m_RailroadResourceCosts[#m_RailroadResourceCosts + 1] = {
                        index      = resRow.Index,
                        amount     = amt,
                        name       = resRow.Name or row.ResourceType,
                        iconString = "[ICON_" .. row.ResourceType .. "]",
                    }
                end
            end
        end
    else
        local defaults = { "RESOURCE_IRON", "RESOURCE_COAL" }
        for _, rType in ipairs(defaults) do
            local resRow = GameInfo.Resources and GameInfo.Resources[rType] or nil
            if resRow ~= nil then
                m_RailroadResourceCosts[#m_RailroadResourceCosts + 1] = {
                    index      = resRow.Index,
                    amount     = 1,
                    name       = resRow.Name or rType,
                    iconString = "[ICON_" .. rType .. "]",
                }
            end
        end
    end

    -- Route bridge support, Mountain Tunnel & Harbor indices
    m_RouteSupportsBridges = {}
    if GameInfo.Routes then
        for row in GameInfo.Routes() do
            if row.Index ~= nil then
                m_RouteSupportsBridges[row.Index] = (row.SupportsBridges == true or tonumber(row.SupportsBridges) == 1)
            end
        end
    end
    local tunnelRow = GameInfo.Improvements and GameInfo.Improvements["IMPROVEMENT_MOUNTAIN_TUNNEL"] or nil
    m_MountainTunnelImpIdx = (tunnelRow ~= nil and tunnelRow.Index) or -1
    local harborRow = GameInfo.Districts and GameInfo.Districts["DISTRICT_HARBOR"] or nil
    m_HarborDistrictIdx = (harborRow ~= nil and harborRow.Index) or -1

    -- Operation / Command Hashes
    m_BuildRouteOpHash = (UnitOperationTypes and UnitOperationTypes.BUILD_ROUTE)
        or (GameInfo.UnitOperations and GameInfo.UnitOperations["UNITOPERATION_BUILD_ROUTE"] and GameInfo.UnitOperations["UNITOPERATION_BUILD_ROUTE"].Hash)
    -- Pillaged roads/railroads use UNITOPERATION_REPAIR_ROUTE (not UNITOPERATION_REPAIR which repairs Improvements)
    m_RepairOpHash = (GameInfo.UnitOperations and GameInfo.UnitOperations["UNITOPERATION_REPAIR_ROUTE"] and GameInfo.UnitOperations["UNITOPERATION_REPAIR_ROUTE"].Hash)
        or (UnitOperationTypes and UnitOperationTypes.REPAIR)
        or (GameInfo.UnitOperations and GameInfo.UnitOperations["UNITOPERATION_REPAIR"] and GameInfo.UnitOperations["UNITOPERATION_REPAIR"].Hash)
    m_MoveToOpHash = (UnitOperationTypes and UnitOperationTypes.MOVE_TO)
        or (GameInfo.UnitOperations and GameInfo.UnitOperations["UNITOPERATION_MOVE_TO"] and GameInfo.UnitOperations["UNITOPERATION_MOVE_TO"].Hash)
    m_SkipTurnOpHash = (UnitOperationTypes and UnitOperationTypes.SKIP_TURN)
        or (GameInfo.UnitOperations and GameInfo.UnitOperations["UNITOPERATION_SKIP_TURN"] and GameInfo.UnitOperations["UNITOPERATION_SKIP_TURN"].Hash)
    m_CancelCmdHash = (UnitCommandTypes and UnitCommandTypes.CANCEL)
        or (GameInfo.UnitCommands and GameInfo.UnitCommands["UNITCOMMAND_CANCEL"] and GameInfo.UnitCommands["UNITCOMMAND_CANCEL"].Hash)
end

-- ===========================================================================
-- Helpers: Player, Unit, Tech, Resources, Blocking
-- ===========================================================================
local function IsLocalTurnActive()
    local pid = Game.GetLocalPlayer()
    if pid == nil or pid == PlayerTypes.NONE or pid < 0 then
        return false
    end
    m_LocalPlayerID = pid
    local pPlayer = Players[pid]
    return pPlayer ~= nil and pPlayer:IsTurnActive()
end

local function GetLocalUnit(unitID)
    if unitID == nil or unitID < 0 then
        return nil
    end
    local pid = Game.GetLocalPlayer()
    if pid == nil or pid == PlayerTypes.NONE or pid < 0 then
        return nil
    end
    local pPlayer = Players[pid]
    if pPlayer == nil then
        return nil
    end
    local pUnits = pPlayer:GetUnits()
    if pUnits == nil then
        return nil
    end
    local pUnit = pUnits:FindID(unitID)
    if pUnit == nil then
        return nil
    end
    if pUnit.IsDead ~= nil and pUnit:IsDead() then
        return nil
    end
    return pUnit
end

local function HasRailroadUnlocked(playerID)
    if m_RailroadIndex < 0 or m_BuildRouteOpHash == nil then
        return false
    end
    if playerID == nil or playerID < 0 then
        return false
    end
    local pPlayer = Players[playerID]
    if pPlayer == nil then
        return false
    end
    if m_RailroadPrereqTechIdx == nil then
        return true
    end
    local pTechs = pPlayer:GetTechs()
    return pTechs ~= nil and pTechs:HasTech(m_RailroadPrereqTechIdx)
end

local function IsEligibleUnit(pUnit)
    if pUnit == nil or m_RailroadIndex < 0 then
        return false
    end
    local pid = Game.GetLocalPlayer()
    if pid == nil or pid == PlayerTypes.NONE or pid < 0 then
        return false
    end
    if pUnit:GetOwner() ~= pid then
        return false
    end
    if not m_RailroadUnitTypes[pUnit:GetUnitType()] then
        return false
    end
    return HasRailroadUnlocked(pid)
end

-- Check whether player has enough Iron/Coal for `tilesToBuild` railroads
local function CheckRailroadResources(playerID, tilesToBuild)
    local neededTiles = tilesToBuild or 1
    if neededTiles <= 0 or #m_RailroadResourceCosts == 0 then
        return true, {}, ""
    end

    local pPlayer = Players[playerID]
    local pRes = (pPlayer ~= nil and pPlayer.GetResources ~= nil) and pPlayer:GetResources() or nil
    if pRes == nil then
        return true, {}, ""
    end

    local ok = true
    local missingList = {}
    local summaryParts = {}

    for _, rc in ipairs(m_RailroadResourceCosts) do
        local need = rc.amount * neededTiles
        local have = tonumber(pRes:GetResourceAmount(rc.index)) or 0
        local displayName = Locale.Lookup(rc.name)
        if have < need then
            ok = false
            missingList[#missingList + 1] = rc.iconString .. displayName .. " " .. tostring(have) .. "/" .. tostring(need)
            summaryParts[#summaryParts + 1] = "[COLOR:Red]" .. rc.iconString .. tostring(need) .. " (" .. tostring(have) .. ")[ENDCOLOR]"
        else
            summaryParts[#summaryParts + 1] = rc.iconString .. tostring(need) .. " (" .. tostring(have) .. ")"
        end
    end

    return ok, missingList, table.concat(summaryParts, "  ")
end

local function GetActivePlotRoute(pPlot)
    if pPlot == nil then
        return -1
    end
    local r = pPlot:GetRouteType()
    if r == nil or r < 0 then
        return -1
    end
    if pPlot.IsRoutePillaged ~= nil and pPlot:IsRoutePillaged() then
        return -1
    end
    return r
end

local function HasActiveRailroad(pPlot)
    return m_RailroadIndex >= 0 and GetActivePlotRoute(pPlot) == m_RailroadIndex
end

local function IsPillagedRailroad(pPlot)
    if pPlot == nil or m_RailroadIndex < 0 then
        return false
    end
    return pPlot:GetRouteType() == m_RailroadIndex
        and pPlot.IsRoutePillaged ~= nil
        and pPlot:IsRoutePillaged()
end

local function IsMountainTunnelPlot(pPlot)
    if pPlot == nil then return false end
    if m_MountainTunnelImpIdx >= 0 and pPlot:GetImprovementType() == m_MountainTunnelImpIdx then
        return true
    end
    if pPlot.IsMountain ~= nil and pPlot:IsMountain() then
        return true
    end
    return false
end

local function IsEmbarkDisembarkFreePlot(pPlot)
    if pPlot == nil then return false end
    if pPlot.IsCity ~= nil and pPlot:IsCity() then
        return true
    end
    if m_HarborDistrictIdx >= 0 and pPlot.GetDistrictType ~= nil then
        local dIdx = pPlot:GetDistrictType()
        if dIdx == m_HarborDistrictIdx then
            return true
        end
        if dIdx ~= nil and dIdx >= 0 and GameInfo and GameInfo.DistrictReplaces and GameInfo.Districts then
            local dRow = GameInfo.Districts[dIdx]
            if dRow ~= nil then
                for rep in GameInfo.DistrictReplaces() do
                    if rep.CivUniqueDistrictType == dRow.DistrictType and rep.ReplacesDistrictType == "DISTRICT_HARBOR" then
                        return true
                    end
                end
            end
        end
    end
    return false
end

-- Count remaining tiles still needing an active (unpillaged) Railroad in `task.route`
local function GetTaskProgress(task)
    if task == nil or task.route == nil then
        return 0, 0, 0
    end
    local total = #task.route
    local done = 0
    local remainBuild = 0
    for i = 1, total do
        local pPlot = Map.GetPlotByIndex(task.route[i])
        if HasActiveRailroad(pPlot) then
            done = done + 1
        else
            remainBuild = remainBuild + 1
        end
    end
    return done, total, remainBuild
end

local function HasRemainingWork(task, fromIdx)
    if task == nil or task.route == nil then
        return false
    end
    local startIdx = fromIdx or task.cursor or 1
    for i = startIdx, #task.route do
        local pid = task.route[i]
        if pid ~= task.skipBuildPlot then
            local pPlot = Map.GetPlotByIndex(pid)
            if pPlot ~= nil and not HasActiveRailroad(pPlot) then
                return true
            end
        end
    end
    return false
end

local function IsNonCombatGroundFormation(formationClass)
    return formationClass == "FORMATION_CLASS_SUPPORT" or formationClass == "FORMATION_CLASS_CIVILIAN"
end

-- Detect whether another unit on `pPlot` blocks `pUnit` from entering (Civ 6 1UPT rules)
local function IsPlotBlockedByUnit(pPlot, pUnit, playerID)
    if pPlot == nil or pUnit == nil or Units == nil or Units.GetUnitsInPlot == nil then
        return false
    end
    local unitInfo = GameInfo.Units[pUnit:GetUnitType()]
    local myFormation = unitInfo and unitInfo.FormationClass or nil
    local pLocal = (Players ~= nil and playerID ~= nil and playerID >= 0) and Players[playerID] or nil
    local pDiplo = (pLocal ~= nil and pLocal.GetDiplomacy ~= nil) and pLocal:GetDiplomacy() or nil

    local unitsInPlot = Units.GetUnitsInPlot(pPlot)
    if unitsInPlot == nil then
        return false
    end
    for _, other in ipairs(unitsInPlot) do
        if other ~= nil and other:GetID() ~= pUnit:GetID() and (other.IsDead == nil or not other:IsDead()) then
            local otherOwner = other:GetOwner()
            local otherInfo = GameInfo.Units[other:GetUnitType()]
            local isTrader = (otherInfo ~= nil and otherInfo.MakeTradeRoute == true)
            local isSpy = (otherInfo ~= nil and otherInfo.Spy == true)
            local otherFormation = otherInfo and otherInfo.FormationClass or nil
            local isAir = (otherFormation == "FORMATION_CLASS_AIR")
            local isReligious = (otherInfo ~= nil and (tonumber(otherInfo.ReligiousStrength) or 0) > 0)

            -- Traders, Spies, and Air units never occupy the land non-combat stacking slot
            if not isTrader and not isSpy and not isAir then
                if otherOwner ~= playerID then
                    -- Non-hostile foreign religious units occupy the separate religious layer
                    local atWar = (pDiplo ~= nil and pDiplo.IsAtWarWith ~= nil and pDiplo:IsAtWarWith(otherOwner))
                    if atWar or not isReligious then
                        return true
                    end
                else
                    -- Own non-religious Support + Civilian units share the same non-combat 1UPT slot
                    if not isReligious and otherFormation ~= nil and myFormation ~= nil then
                        if otherFormation == myFormation
                            or (IsNonCombatGroundFormation(myFormation) and IsNonCombatGroundFormation(otherFormation))
                        then
                            return true
                        end
                    end
                end
            end
        end
    end
    return false
end

-- Compute approximate movement point cost for entering adjacent `nextPlot` from `curPlot`
local function GetActualStepMP(curPlot, nextPlot, maxMoves)
    if curPlot == nil or nextPlot == nil then
        return 1
    end
    local maxMP = tonumber(maxMoves) or 2

    -- Embarkation / disembarkation outside City Center or Harbor consumes up to 3 MP / remaining MP
    if curPlot.IsWater ~= nil and nextPlot.IsWater ~= nil and curPlot:IsWater() ~= nextPlot:IsWater() then
        if not IsEmbarkDisembarkFreePlot(curPlot) and not IsEmbarkDisembarkFreePlot(nextPlot) then
            return math.max(3, maxMP)
        end
        return 1
    end

    local fromRoute = GetActivePlotRoute(curPlot)
    local toRoute = GetActivePlotRoute(nextPlot)
    local isRiver = (curPlot.IsRiverCrossingToPlot ~= nil and curPlot:IsRiverCrossingToPlot(nextPlot))
    local hasBridge = (fromRoute >= 0 and toRoute >= 0 and m_RouteSupportsBridges[fromRoute] == true and m_RouteSupportsBridges[toRoute] == true)
    local riverMinMP = (maxMP >= 3) and 3 or maxMP

    if m_RailroadIndex >= 0 and fromRoute == m_RailroadIndex and toRoute == m_RailroadIndex then
        return 0.25
    end
    if fromRoute >= 0 and toRoute >= 0 then
        local fromRow = GameInfo.Routes and GameInfo.Routes[fromRoute] or nil
        local toRow = GameInfo.Routes and GameInfo.Routes[toRoute] or nil
        local fromCost = (fromRow ~= nil and tonumber(fromRow.MovementCost)) or 1
        local toCost = (toRow ~= nil and tonumber(toRow.MovementCost)) or 1
        local baseRouteCost = math.max(fromCost, toCost)
        if isRiver and not hasBridge then
            return math.max(baseRouteCost, riverMinMP)
        end
        return baseRouteCost
    end
    local tRow = GameInfo.Terrains and GameInfo.Terrains[nextPlot:GetTerrainType()] or nil
    local tCost = (tRow ~= nil and tonumber(tRow.MovementCost)) or 1
    local fIdx = nextPlot:GetFeatureType()
    local fCost = 0
    if fIdx ~= nil and fIdx ~= -1 and GameInfo.Features and GameInfo.Features[fIdx] then
        fCost = tonumber(GameInfo.Features[fIdx].MovementCost) or 0
    end
    local total = math.max(1, tCost + fCost)
    if isRiver then
        return math.max(total, riverMinMP)
    end
    return total
end

-- ===========================================================================
-- Tokenized Timer Helpers (Exact pattern from Quick Deals MP Automator)
-- ===========================================================================
local function CancelDispatchTimer()
    m_DispatchToken = m_DispatchToken + 1
    if Controls and Controls.DispatchTimer then
        Controls.DispatchTimer:Stop()
        Controls.DispatchTimer:ClearEndCallback()
    end
end

local function StartDispatchTimer(callback)
    CancelDispatchTimer()
    if Controls == nil or Controls.DispatchTimer == nil then
        if callback then callback() end
        return
    end
    local token = m_DispatchToken
    Controls.DispatchTimer:SetHide(false)
    Controls.DispatchTimer:SetToBeginning()
    Controls.DispatchTimer:RegisterEndCallback(function()
        if token ~= m_DispatchToken then return end
        m_DispatchToken = m_DispatchToken + 1
        Controls.DispatchTimer:ClearEndCallback()
        if callback then callback() end
    end)
    Controls.DispatchTimer:Play()
end

local function CancelStepTimer()
    m_StepToken = m_StepToken + 1
    if Controls and Controls.StepTimer then
        Controls.StepTimer:Stop()
        Controls.StepTimer:ClearEndCallback()
    end
end

local function StartStepTimer(callback)
    CancelStepTimer()
    if Controls == nil or Controls.StepTimer == nil then
        return
    end
    local token = m_StepToken
    Controls.StepTimer:SetHide(false)
    Controls.StepTimer:SetToBeginning()
    Controls.StepTimer:RegisterEndCallback(function()
        if token ~= m_StepToken then return end
        m_StepToken = m_StepToken + 1
        Controls.StepTimer:ClearEndCallback()
        if callback then callback() end
    end)
    Controls.StepTimer:Play()
end

local function CancelToastTimer()
    m_ToastToken = m_ToastToken + 1
    if Controls and Controls.ToastTimer then
        Controls.ToastTimer:Stop()
        Controls.ToastTimer:ClearEndCallback()
    end
end

local function StartToastTimer(callback)
    CancelToastTimer()
    if Controls == nil or Controls.ToastTimer == nil then
        return
    end
    local token = m_ToastToken
    Controls.ToastTimer:SetHide(false)
    Controls.ToastTimer:SetToBeginning()
    Controls.ToastTimer:RegisterEndCallback(function()
        if token ~= m_ToastToken then return end
        m_ToastToken = m_ToastToken + 1
        Controls.ToastTimer:ClearEndCallback()
        if callback then callback() end
    end)
    Controls.ToastTimer:Play()
end

-- ===========================================================================
-- Banner & Toast UI
-- ===========================================================================
local function UpdateBannerLayout()
    if Controls == nil or Controls.AutoRailroadBanner == nil then return end
    if Controls.BannerTextStack then Controls.BannerTextStack:CalculateSize() end
    if Controls.BannerButtonStack then Controls.BannerButtonStack:CalculateSize() end
    if Controls.BannerContentStack then Controls.BannerContentStack:CalculateSize() end
    Controls.AutoRailroadBanner:DoAutoSize()
    Controls.AutoRailroadBanner:ReprocessAnchoring()
end

local function HideBanner()
    CancelToastTimer()
    m_ToastMode = false
    m_LocateUnitID = -1
    if Controls and Controls.AutoRailroadBanner then
        Controls.AutoRailroadBanner:SetHide(true)
    end
end

local function ShowSelectionBanner(message)
    CancelToastTimer()
    m_ToastMode = false
    m_LocateUnitID = -1
    if Controls == nil or Controls.AutoRailroadBanner == nil then return end
    if Controls.BannerMessage then
        Controls.BannerMessage:SetText(message or "")
    end
    if Controls.BannerLocateButton then
        Controls.BannerLocateButton:SetHide(true)
    end
    if Controls.BannerCancelButton then
        Controls.BannerCancelButton:SetText(Locale.Lookup("LOC_MPPACK_AUTORAIL_BTN_CLOSE"))
        Controls.BannerCancelButton:SetHide(false)
    end
    Controls.AutoRailroadBanner:SetHide(false)
    UpdateBannerLayout()
end

local function ShowStatusToast(message, locateUnitID, autoHide)
    if m_SelectStage ~= STAGE_NONE then
        -- Do not overwrite active selection guidance banner
        return
    end
    CancelToastTimer()
    m_ToastMode = true
    m_LocateUnitID = locateUnitID or -1
    if Controls == nil or Controls.AutoRailroadBanner == nil then return end
    if Controls.BannerMessage then
        Controls.BannerMessage:SetText(message or "")
    end
    if Controls.BannerLocateButton then
        Controls.BannerLocateButton:SetHide(m_LocateUnitID < 0)
    end
    if Controls.BannerCancelButton then
        Controls.BannerCancelButton:SetText(Locale.Lookup("LOC_MPPACK_AUTORAIL_BTN_DISMISS"))
        Controls.BannerCancelButton:SetHide(false)
    end
    Controls.AutoRailroadBanner:SetHide(false)
    UpdateBannerLayout()

    if autoHide then
        StartToastTimer(function()
            if m_ToastMode then
                HideBanner()
            end
        end)
    end
end

-- ===========================================================================
-- Map Route Highlighting (UILens)
-- ===========================================================================
ClearAllHighlights = function()
    if m_SelectLayerOn and m_SelectLensLayer ~= nil then
        UILens.ClearLayerHexes(m_SelectLensLayer)
        UILens.ToggleLayerOff(m_SelectLensLayer)
        m_SelectLayerOn = false
    end
    if m_ActiveLayerOn and m_ActiveLensLayer ~= nil then
        UILens.ClearLayerHexes(m_ActiveLensLayer)
        UILens.ToggleLayerOff(m_ActiveLensLayer)
        m_ActiveLayerOn = false
    end
end

local function ShowSelectionHighlight(plots)
    if m_SelectLensLayer == nil then return end
    local pid = Game.GetLocalPlayer()
    if pid == nil or pid < 0 then return end
    UILens.ClearLayerHexes(m_SelectLensLayer)
    if plots ~= nil and #plots > 0 then
        if not m_SelectLayerOn then
            UILens.ToggleLayerOn(m_SelectLensLayer)
            m_SelectLayerOn = true
        end
        UILens.SetLayerHexesArea(m_SelectLensLayer, pid, plots)
    elseif m_SelectLayerOn then
        UILens.ToggleLayerOff(m_SelectLensLayer)
        m_SelectLayerOn = false
    end
end

local function ShowActiveRouteHighlight(plots)
    if m_ActiveLensLayer == nil then return end
    local pid = Game.GetLocalPlayer()
    if pid == nil or pid < 0 then return end
    UILens.ClearLayerHexes(m_ActiveLensLayer)
    if plots ~= nil and #plots > 0 then
        if not m_ActiveLayerOn then
            UILens.ToggleLayerOn(m_ActiveLensLayer)
            m_ActiveLayerOn = true
        end
        UILens.SetLayerHexesArea(m_ActiveLensLayer, pid, plots)
    elseif m_ActiveLayerOn then
        UILens.ToggleLayerOff(m_ActiveLensLayer)
        m_ActiveLayerOn = false
    end
end

local function IsGreatPersonUnit(pUnit)
    if pUnit == nil or pUnit.GetGreatPerson == nil then
        return false
    end
    local gp = pUnit:GetGreatPerson()
    return gp ~= nil and gp.IsGreatPerson ~= nil and gp:IsGreatPerson()
end

local function ClearActiveRouteHighlight(preserveIfGreatPerson)
    if not m_ActiveLayerOn then
        return
    end
    m_ActiveLayerOn = false
    if m_ActiveLensLayer == nil then
        return
    end
    if preserveIfGreatPerson and IsGreatPersonUnit(UI.GetHeadSelectedUnit()) then
        -- SelectedUnit.lua owns Hex_Coloring_Great_People for the newly selected Great Person
        return
    end
    UILens.ClearLayerHexes(m_ActiveLensLayer)
    UILens.ToggleLayerOff(m_ActiveLensLayer)
end

RefreshSelectedUnitHighlight = function()
    if m_SelectStage ~= STAGE_NONE then
        return
    end
    local pUnit = UI.GetHeadSelectedUnit()
    if pUnit ~= nil and pUnit:GetOwner() == Game.GetLocalPlayer() then
        local task = m_Tasks[pUnit:GetID()]
        if task ~= nil and task.route ~= nil and #task.route > 0 then
            local remaining = {}
            local startIdx = (task.phase == PHASE_LAYING) and math.max(1, task.cursor) or 1
            for i = startIdx, #task.route do
                remaining[#remaining + 1] = task.route[i]
            end
            ShowActiveRouteHighlight(remaining)
            return
        end
    end
    ClearActiveRouteHighlight(true)
end

-- ===========================================================================
-- Temporary Hover Tracker (Strictly scoped to STAGE_PICK_END only)
-- ===========================================================================
local function StopHoverTracking()
    if m_CancelHoverPoll ~= nil then
        m_CancelHoverPoll()
        m_CancelHoverPoll = nil
    end
end

local function UpdateEndHoverPreview(cursorPlotID)
    if m_SelectStage ~= STAGE_PICK_END or m_StartPlotID < 0 then
        return
    end
    if cursorPlotID == m_LastHoverPlotID then
        return
    end
    m_LastHoverPlotID = cursorPlotID
    m_LastPreviewPath = nil
    m_LastPreviewErr = nil

    if cursorPlotID == nil or cursorPlotID < 0 then
        ShowSelectionHighlight({ m_StartPlotID })
        ShowSelectionBanner(Locale.Lookup("LOC_MPPACK_AUTORAIL_STEP2_HINT"))
        return
    end

    local pid = Game.GetLocalPlayer()
    local pUnit = GetLocalUnit(m_SelectUnitID)
    local baseMoves = (pUnit ~= nil and pUnit:GetMaxMoves()) or 2

    local path, errKey = PF.FindRailroadPath(m_StartPlotID, cursorPlotID, pid, {
        railroadIndex = m_RailroadIndex,
        baseMoves = baseMoves,
    })

    if path == nil then
        m_LastPreviewErr = errKey or "LOC_MPPACK_AUTORAIL_ERR_NO_PATH"
        ShowSelectionHighlight({ m_StartPlotID })
        ShowSelectionBanner("[COLOR:Red]" .. Locale.Lookup(m_LastPreviewErr) .. "[ENDCOLOR]")
        return
    end

    m_LastPreviewPath = path
    ShowSelectionHighlight(path.plots)

    if path.buildCount <= 0 then
        ShowSelectionBanner(Locale.Lookup("LOC_MPPACK_AUTORAIL_PREVIEW_ALL_DONE", path.totalTiles))
    else
        local resourceNeed = (path.resourceBuildCount ~= nil) and path.resourceBuildCount or path.buildCount
        local _, _, costText = CheckRailroadResources(pid, resourceNeed)
        if costText == "" then
            costText = Locale.Lookup("LOC_MPPACK_AUTORAIL_COST_NONE")
        end
        ShowSelectionBanner(Locale.Lookup(
            "LOC_MPPACK_AUTORAIL_PREVIEW_OK",
            path.totalTiles,
            path.buildCount,
            path.existingCount,
            path.estimatedTurns,
            costText
        ))
    end
end

local function StartHoverTracking()
    StopHoverTracking()
    local frameCount = 0
    local function OnFrame()
        if m_SelectStage ~= STAGE_PICK_END then
            StopHoverTracking()
            return
        end
        frameCount = frameCount + 1
        if frameCount < HOVER_POLL_INTERVAL then
            return
        end
        frameCount = 0
        local cursorPlotID = UI.GetCursorPlotID()
        if cursorPlotID ~= m_LastHoverPlotID then
            UpdateEndHoverPreview(cursorPlotID)
        end
    end
    Events.GameCoreEventPublishComplete.Add(OnFrame)
    m_CancelHoverPoll = function()
        Events.GameCoreEventPublishComplete.Remove(OnFrame)
    end
end

-- ===========================================================================
-- Plot Selection Mode (Start A -> End B)
-- ===========================================================================
ExitSelectionMode = function(restoreSelectionInterface, preserveSelectLayer)
    StopHoverTracking()
    local wasSelecting = (m_SelectStage ~= STAGE_NONE)
    m_SelectStage = STAGE_NONE
    m_SelectUnitID = -1
    m_StartPlotID = -1
    m_LastHoverPlotID = -1
    m_LastPreviewPath = nil
    m_LastPreviewErr = nil

    if m_SelectLayerOn and m_SelectLensLayer ~= nil then
        if not preserveSelectLayer then
            UILens.ClearLayerHexes(m_SelectLensLayer)
            UILens.ToggleLayerOff(m_SelectLensLayer)
        end
        m_SelectLayerOn = false
    end

    if wasSelecting then
        if not m_ToastMode then
            HideBanner()
        end
        if restoreSelectionInterface and UI.GetInterfaceMode() == InterfaceModeTypes.WB_SELECT_PLOT then
            UI.SetInterfaceMode(InterfaceModeTypes.SELECTION)
        end
    end
end

local function EnterSelectionMode(pUnit)
    if not IsLocalTurnActive() or not IsEligibleUnit(pUnit) then
        return
    end
    ExitSelectionMode(false)
    ClearAllHighlights()

    -- If another mod (e.g. Haikesi_Teleport) is already using WB_SELECT_PLOT,
    -- toggle through SELECTION first so it receives InterfaceModeChanged and exits cleanly.
    if UI.GetInterfaceMode() == InterfaceModeTypes.WB_SELECT_PLOT then
        UI.SetInterfaceMode(InterfaceModeTypes.SELECTION)
    end

    m_SelectStage = STAGE_PICK_START
    m_SelectUnitID = pUnit:GetID()
    m_StartPlotID = -1
    m_LastHoverPlotID = -1
    m_LastPreviewPath = nil
    m_LastPreviewErr = nil

    UI.SetInterfaceMode(InterfaceModeTypes.WB_SELECT_PLOT)
    ShowSelectionHighlight({ pUnit:GetPlotId() })
    ShowSelectionBanner(Locale.Lookup("LOC_MPPACK_AUTORAIL_STEP1_HINT"))
end

local function StartAutoRailroadTask(pUnit, path)
    if pUnit == nil or path == nil or path.plots == nil or #path.plots == 0 then
        return
    end
    local unitID = pUnit:GetID()
    local ownerID = pUnit:GetOwner()
    local route = {}
    for i = 1, #path.plots do
        route[i] = path.plots[i]
    end

    -- Orient route so the endpoint closer to the engineer is route[1] (reduces empty travel)
    local ux, uy = pUnit:GetX(), pUnit:GetY()
    local firstPlot = Map.GetPlotByIndex(route[1])
    local lastPlot = Map.GetPlotByIndex(route[#route])
    if firstPlot ~= nil and lastPlot ~= nil and #route > 1 then
        local distFirst = Map.GetPlotDistance(ux, uy, firstPlot:GetX(), firstPlot:GetY())
        local distLast = Map.GetPlotDistance(ux, uy, lastPlot:GetX(), lastPlot:GetY())
        if distLast < distFirst then
            local rev = {}
            for i = #route, 1, -1 do
                rev[#rev + 1] = route[i]
            end
            route = rev
        end
    end

    local curPlotId = pUnit:GetPlotId()

    -- Skip leading tiles that already have an active unpillaged Railroad (e.g. City Center A -> City Center B)
    local firstWorkCursor = nil
    for i = 1, #route do
        local pPlot = Map.GetPlotByIndex(route[i])
        if pPlot ~= nil and not HasActiveRailroad(pPlot) then
            firstWorkCursor = i
            break
        end
    end
    if firstWorkCursor == nil then
        UI.PlaySound("Confirm_Tech")
        ShowStatusToast(Locale.Lookup("LOC_MPPACK_AUTORAIL_COMPLETED"), unitID, true)
        RefreshSelectedUnitHighlight()
        RefreshUnitPanelUI()
        return
    end

    local targetStartPlotId = route[firstWorkCursor]
    local targetStartPlot = Map.GetPlotByIndex(targetStartPlotId)
    local initialTravelDist = (targetStartPlot ~= nil)
        and Map.GetPlotDistance(ux, uy, targetStartPlot:GetX(), targetStartPlot:GetY())
        or 16
    local maxTravelSteps = math.max(20, initialTravelDist * 3 + 12)
    local phase = (curPlotId == targetStartPlotId) and PHASE_LAYING or PHASE_TRAVEL_TO_START

    m_Tasks[unitID] = {
        ownerID            = ownerID,
        unitID             = unitID,
        route              = route,
        cursor             = firstWorkCursor,
        phase              = phase,
        pendingOp          = OP_NONE,
        pendingPlot        = nil,
        lateExpectedOp     = nil,
        lateExpectedOpHash = nil,
        lateExpectedPlot   = nil,
        retryCount         = 0,
        blockedTurns       = 0,
        doneThisTurn       = false,
        skippedTurn        = -1,
        skipBuildPlot      = -1,
        expectCancelCmd    = 0,
        travelVisited      = {},
        lastTravelFromPlot = -1,
        travelSteps        = 0,
        maxTravelSteps     = maxTravelSteps,
    }

    UI.PlaySound("Confirm_Tech")
    ShowStatusToast(Locale.Lookup("LOC_MPPACK_AUTORAIL_STARTED", path.totalTiles, path.buildCount), unitID, true)
    RefreshSelectedUnitHighlight()
    RefreshUnitPanelUI()
    ScheduleDispatch()
end

local function OnWorldInputSelectPlot(plotID, plotEdge, lbutton, rbutton)
    if m_SelectStage == STAGE_NONE then
        return
    end

    -- Right-click: Step 2 returns to Step 1; Step 1 exits selection mode
    if rbutton then
        if m_SelectStage == STAGE_PICK_END then
            StopHoverTracking()
            m_SelectStage = STAGE_PICK_START
            m_StartPlotID = -1
            m_LastHoverPlotID = -1
            m_LastPreviewPath = nil
            m_LastPreviewErr = nil
            local pUnit = GetLocalUnit(m_SelectUnitID)
            if pUnit ~= nil then
                ShowSelectionHighlight({ pUnit:GetPlotId() })
            else
                ShowSelectionHighlight({})
            end
            ShowSelectionBanner(Locale.Lookup("LOC_MPPACK_AUTORAIL_STEP1_HINT"))
        else
            ExitSelectionMode(true)
            RefreshSelectedUnitHighlight()
        end
        return
    end

    if not lbutton then
        return
    end

    local pid = Game.GetLocalPlayer()
    local pUnit = GetLocalUnit(m_SelectUnitID)
    if pUnit == nil or not IsLocalTurnActive() then
        ExitSelectionMode(true)
        return
    end

    if m_SelectStage == STAGE_PICK_START then
        local pPlot = (plotID ~= nil and plotID >= 0) and Map.GetPlotByIndex(plotID) or nil
        local pVis = (PlayersVisibility ~= nil and pid >= 0) and PlayersVisibility[pid] or nil
        if not PF.IsPlotValidForRailroad(pPlot, pid, pVis) then
            UI.PlaySound("UI_Click_Disabled")
            ShowSelectionBanner("[COLOR:Red]" .. Locale.Lookup("LOC_MPPACK_AUTORAIL_ERR_INVALID_START") .. "[ENDCOLOR]")
            return
        end

        m_StartPlotID = plotID
        m_SelectStage = STAGE_PICK_END
        m_LastHoverPlotID = -1
        m_LastPreviewPath = nil
        m_LastPreviewErr = nil

        UI.PlaySound("UI_Click_Sweetener_Metal_Button_Small")
        ShowSelectionHighlight({ m_StartPlotID })
        ShowSelectionBanner(Locale.Lookup("LOC_MPPACK_AUTORAIL_STEP2_HINT"))
        StartHoverTracking()
        return
    end

    if m_SelectStage == STAGE_PICK_END then
        local baseMoves = pUnit:GetMaxMoves() or 2
        local path, errKey
        if plotID == m_LastHoverPlotID and m_LastPreviewPath ~= nil then
            path = m_LastPreviewPath
        else
            path, errKey = PF.FindRailroadPath(m_StartPlotID, plotID, pid, {
                railroadIndex = m_RailroadIndex,
                baseMoves = baseMoves,
            })
        end

        if path == nil then
            UI.PlaySound("UI_Click_Disabled")
            ShowSelectionBanner("[COLOR:Red]" .. Locale.Lookup(errKey or "LOC_MPPACK_AUTORAIL_ERR_NO_PATH") .. "[ENDCOLOR]")
            return
        end

        local unitRef = pUnit
        ExitSelectionMode(true)

        if path.buildCount <= 0 then
            ShowStatusToast(Locale.Lookup("LOC_MPPACK_AUTORAIL_PREVIEW_ALL_DONE", path.totalTiles), unitRef:GetID(), true)
            RefreshSelectedUnitHighlight()
            return
        end

        StartAutoRailroadTask(unitRef, path)
    end
end

-- ===========================================================================
-- Operation Dispatch Helpers (Official Synchronized UnitManager Operations)
-- ===========================================================================
local function TryCanBuildRailroad(pUnit)
    if pUnit == nil or m_BuildRouteOpHash == nil then
        return false, nil
    end
    if not HasRailroadUnlocked(pUnit:GetOwner()) then
        return false, nil
    end

    local x, y = pUnit:GetX(), pUnit:GetY()

    -- Probe 1: With PARAM_ROUTE_TYPE if present in enum
    if UnitOperationTypes ~= nil and UnitOperationTypes.PARAM_ROUTE_TYPE ~= nil and m_RailroadIndex >= 0 then
        local pWithRoute = {}
        if UnitOperationTypes.PARAM_X ~= nil then
            pWithRoute[UnitOperationTypes.PARAM_X] = x
            pWithRoute[UnitOperationTypes.PARAM_Y] = y
        end
        pWithRoute[UnitOperationTypes.PARAM_ROUTE_TYPE] = m_RailroadIndex
        if UnitManager.CanStartOperation(pUnit, m_BuildRouteOpHash, nil, pWithRoute, false) then
            return true, pWithRoute
        end
    end

    -- Probe 2: With coordinates
    if UnitOperationTypes ~= nil and UnitOperationTypes.PARAM_X ~= nil then
        local pCoords = {}
        pCoords[UnitOperationTypes.PARAM_X] = x
        pCoords[UnitOperationTypes.PARAM_Y] = y
        if UnitManager.CanStartOperation(pUnit, m_BuildRouteOpHash, nil, pCoords, false) then
            return true, pCoords
        end
    end

    -- Probe 3: Parameterless (vanilla BUILD_ROUTE on current plot)
    if UnitManager.CanStartOperation(pUnit, m_BuildRouteOpHash, nil, false) then
        return true, nil
    end

    return false, nil
end

local function RequestBuildRailroad(pUnit)
    local canStart, tParams = TryCanBuildRailroad(pUnit)
    if not canStart then
        return false
    end
    m_IsIssuingOp = true
    local ok
    if tParams ~= nil then
        ok = pcall(UnitManager.RequestOperation, pUnit, m_BuildRouteOpHash, tParams)
    else
        ok = pcall(UnitManager.RequestOperation, pUnit, m_BuildRouteOpHash)
    end
    m_IsIssuingOp = false
    return ok
end

local function RequestRepairRailroad(pUnit)
    if pUnit == nil or m_RepairOpHash == nil then
        return false
    end
    if not UnitManager.CanStartOperation(pUnit, m_RepairOpHash, nil, false) then
        return false
    end
    m_IsIssuingOp = true
    local ok = pcall(UnitManager.RequestOperation, pUnit, m_RepairOpHash)
    m_IsIssuingOp = false
    return ok
end

local function RequestMoveStep(pUnit, targetPlot)
    if pUnit == nil or targetPlot == nil or m_MoveToOpHash == nil then
        return false
    end
    local tParams = {}
    tParams[UnitOperationTypes.PARAM_X] = targetPlot:GetX()
    tParams[UnitOperationTypes.PARAM_Y] = targetPlot:GetY()
    if not UnitManager.CanStartOperation(pUnit, m_MoveToOpHash, nil, tParams, false) then
        return false
    end
    m_IsIssuingOp = true
    local ok = pcall(UnitManager.RequestOperation, pUnit, m_MoveToOpHash, tParams)
    m_IsIssuingOp = false
    return ok
end

local function RequestSkipTurn(pUnit, task)
    if pUnit == nil or task == nil then
        return
    end
    task.doneThisTurn = true
    task.skippedTurn = (Game.GetCurrentGameTurn ~= nil) and Game.GetCurrentGameTurn() or -1
    if m_SkipTurnOpHash ~= nil and (tonumber(pUnit:GetMovesRemaining()) or 0) > 0 then
        if UnitManager.CanStartOperation(pUnit, m_SkipTurnOpHash, nil, false) then
            m_IsIssuingOp = true
            pcall(UnitManager.RequestOperation, pUnit, m_SkipTurnOpHash)
            m_IsIssuingOp = false
        end
    end
end

local function TryCancelUnitQueue(pUnit, task)
    if pUnit == nil or m_CancelCmdHash == nil then
        return
    end
    if UnitManager.CanStartCommand ~= nil and UnitManager.CanStartCommand(pUnit, m_CancelCmdHash) then
        if task ~= nil then
            task.expectCancelCmd = (task.expectCancelCmd or 0) + 1
        end
        m_IsIssuingOp = true
        local ok = pcall(UnitManager.RequestCommand, pUnit, m_CancelCmdHash)
        m_IsIssuingOp = false
        if not ok and task ~= nil and (task.expectCancelCmd or 0) > 0 then
            task.expectCancelCmd = task.expectCancelCmd - 1
        end
    end
end

-- ===========================================================================
-- Task Lifecycle Helpers (Complete / Pause / Cancel)
-- ===========================================================================
local function ClearTask(unitID)
    m_Tasks[unitID] = nil
    if m_InFlightUnitID == unitID then
        CancelStepTimer()
        m_InFlightUnitID = nil
    end
    RefreshSelectedUnitHighlight()
    RefreshUnitPanelUI()
end

local function FinishTask(unitID, toastMessage, autoHideToast)
    ClearTask(unitID)
    if toastMessage ~= nil then
        ShowStatusToast(toastMessage, unitID, autoHideToast)
    end
    ScheduleDispatch()
end

local function CancelTaskByUser(unitID, silent)
    if m_Tasks[unitID] == nil then
        return
    end
    ClearTask(unitID)
    if not silent then
        ShowStatusToast(Locale.Lookup("LOC_MPPACK_AUTORAIL_CANCELLED"), unitID, true)
    end
    ScheduleDispatch()
end

-- Find next 1-hex plot when traveling from current position to task.route[task.cursor]
local function GetNextApproachPlot(pUnit, targetPlotId, task)
    local curPlotId = pUnit:GetPlotId()
    local pid = pUnit:GetOwner()
    if curPlotId == targetPlotId then
        return nil
    end

    local visited = (task ~= nil) and task.travelVisited or nil
    local lastFrom = (task ~= nil) and task.lastTravelFromPlot or -1

    -- Pass 1: Land A* avoiding both blocking units AND previously visited travel plots (stops X <-> C ping-pong)
    local path = PF.FindRailroadPath(curPlotId, targetPlotId, pid, {
        railroadIndex = m_RailroadIndex,
        baseMoves = pUnit:GetMaxMoves() or 2,
        avoidPlotFn = function(adjPlot, adjId)
            if IsPlotBlockedByUnit(adjPlot, pUnit, pid) then
                return true
            end
            if visited ~= nil and visited[adjId] == true then
                return true
            end
            return false
        end,
    })
    if path ~= nil and #path.plots >= 2 then
        local candidate = Map.GetPlotByIndex(path.plots[2])
        if candidate ~= nil and not IsPlotBlockedByUnit(candidate, pUnit, pid) then
            return candidate
        end
    end

    -- Pass 2: Land A* avoiding only currently blocking units (skip immediate backtrack to lastFrom)
    local path2 = PF.FindRailroadPath(curPlotId, targetPlotId, pid, {
        railroadIndex = m_RailroadIndex,
        baseMoves = pUnit:GetMaxMoves() or 2,
        avoidPlotFn = function(adjPlot, adjId)
            return IsPlotBlockedByUnit(adjPlot, pUnit, pid)
        end,
    })
    if path2 ~= nil and #path2.plots >= 2 then
        local candidate = Map.GetPlotByIndex(path2.plots[2])
        if candidate ~= nil
            and candidate:GetIndex() ~= lastFrom
            and not IsPlotBlockedByUnit(candidate, pUnit, pid)
        then
            return candidate
        end
    end

    -- Pass 3: Fallback to engine GetMoveToPath (handles embarking across water or mountain tunnels)
    if UnitManager.GetMoveToPath ~= nil then
        local movePlots = UnitManager.GetMoveToPath(pUnit, targetPlotId)
        if movePlots ~= nil and #movePlots >= 2 then
            local p2 = Map.GetPlotByIndex(movePlots[2])
            if p2 ~= nil
                and p2:GetIndex() ~= lastFrom
                and not IsPlotBlockedByUnit(p2, pUnit, pid)
            then
                return p2
            end
        end
    end

    return nil
end

local function GetExpectedOpHash(pendingOp)
    if pendingOp == OP_BUILD_ROUTE then
        return m_BuildRouteOpHash
    elseif pendingOp == OP_REPAIR_ROUTE then
        return m_RepairOpHash
    elseif pendingOp == OP_MOVE_STEP or pendingOp == OP_MOVE_TO_START then
        return m_MoveToOpHash
    end
    return nil
end

local function ClearLateExpectation(task)
    if task ~= nil then
        task.lateExpectedOp = nil
        task.lateExpectedOpHash = nil
        task.lateExpectedPlot = nil
    end
end

-- ===========================================================================
-- Core Serial State Machine
-- ===========================================================================
local function OnStepWatchdogTimeout(unitID)
    if m_InFlightUnitID ~= unitID then
        return
    end
    local task = m_Tasks[unitID]
    m_InFlightUnitID = nil

    if task == nil or not IsLocalTurnActive() then
        if task ~= nil then
            task.pendingOp = OP_NONE
            task.pendingPlot = nil
            ClearLateExpectation(task)
        end
        ScheduleDispatch()
        return
    end

    local pUnit = GetLocalUnit(unitID)
    if pUnit == nil then
        ClearTask(unitID)
        ScheduleDispatch()
        return
    end

    local op = task.pendingOp
    local expectedPlot = task.pendingPlot
    task.pendingOp = OP_NONE
    task.pendingPlot = nil

    local curPlotId = pUnit:GetPlotId()
    local curPlot = Map.GetPlotByIndex(curPlotId)
    local moves = tonumber(pUnit:GetMovesRemaining()) or 0
    local maxMoves = tonumber(pUnit:GetMaxMoves()) or 2

    if op == OP_BUILD_ROUTE or op == OP_REPAIR_ROUTE then
        if HasActiveRailroad(curPlot) then
            -- Build/repair succeeded (event just arrived late or missed)
            ClearLateExpectation(task)
            task.retryCount = 0
            task.blockedTurns = 0
            ScheduleDispatch()
            return
        end
        -- Record late expectation so a delayed MP host echo (>4s jitter) won't be misclassified as user cancel
        task.lateExpectedOp = op
        task.lateExpectedOpHash = GetExpectedOpHash(op)
        task.lateExpectedPlot = expectedPlot

        if op == OP_BUILD_ROUTE then
            local hasRes, missingList = CheckRailroadResources(m_LocalPlayerID, 1)
            if not hasRes then
                FinishTask(unitID, Locale.Lookup("LOC_MPPACK_AUTORAIL_PAUSED_NO_RESOURCES", table.concat(missingList, ", ")), false)
                return
            end
        end
        if moves <= 0 then
            task.doneThisTurn = true
            ScheduleDispatch()
            return
        end
        if task.retryCount < MAX_BUILD_RETRIES then
            task.retryCount = task.retryCount + 1
            ScheduleDispatch()
            return
        end
        -- Unbuildable/unrepairable special tile: mark skipped and advance
        if task.cursor >= #task.route or not HasRemainingWork(task, task.cursor + 1) then
            FinishTask(unitID, Locale.Lookup("LOC_MPPACK_AUTORAIL_COMPLETED"), false)
        else
            task.retryCount = 0
            task.skipBuildPlot = curPlotId
            ScheduleDispatch()
        end
        return
    end

    if op == OP_MOVE_STEP or op == OP_MOVE_TO_START then
        if expectedPlot ~= nil and curPlotId == expectedPlot then
            ClearLateExpectation(task)
            task.retryCount = 0
            task.blockedTurns = 0
            if op == OP_MOVE_STEP and task.route[task.cursor + 1] == curPlotId then
                task.cursor = task.cursor + 1
            elseif op == OP_MOVE_TO_START and curPlotId == task.route[task.cursor] then
                task.phase = PHASE_LAYING
                task.travelVisited = {}
                task.lastTravelFromPlot = -1
                task.travelSteps = 0
            end
            ScheduleDispatch()
            return
        end
        -- Record late expectation in case MP host echo for MOVE_TO arrives shortly after watchdog
        task.lateExpectedOp = op
        task.lateExpectedOpHash = m_MoveToOpHash
        task.lateExpectedPlot = expectedPlot

        -- Unit did not enter expectedPlot (e.g. ZOC, higher movement cost, or obstacle)
        TryCancelUnitQueue(pUnit, task)
        if moves <= 0 then
            task.doneThisTurn = true
        elseif moves < maxMoves then
            -- Partial MP left: skip turn cleanly so next turn starts at full MP
            RequestSkipTurn(pUnit, task)
        else
            task.blockedTurns = task.blockedTurns + 1
            if task.blockedTurns >= MAX_BLOCKED_TURNS then
                FinishTask(unitID, Locale.Lookup("LOC_MPPACK_AUTORAIL_PAUSED_BLOCKED"), false)
                return
            end
            RequestSkipTurn(pUnit, task)
        end
        ScheduleDispatch()
        return
    end

    ScheduleDispatch()
end

local function StepUnitTask(task)
    local unitID = task.unitID
    local pUnit = GetLocalUnit(unitID)
    if pUnit == nil then
        ClearTask(unitID)
        return false
    end

    if not HasRailroadUnlocked(m_LocalPlayerID) then
        ClearTask(unitID)
        return false
    end

    local curPlotId = pUnit:GetPlotId()
    local curPlot = Map.GetPlotByIndex(curPlotId)
    if curPlot == nil then
        ClearTask(unitID)
        return false
    end

    -- Check immediate completion even if moves just dropped to 0 on the final needed tile
    if task.phase == PHASE_LAYING and not HasRemainingWork(task, task.cursor) then
        FinishTask(unitID, Locale.Lookup("LOC_MPPACK_AUTORAIL_COMPLETED"), false)
        return false
    end

    local moves = tonumber(pUnit:GetMovesRemaining()) or 0
    local maxMoves = tonumber(pUnit:GetMaxMoves()) or 2
    if moves <= 0 then
        task.doneThisTurn = true
        return false
    end

    -- -----------------------------------------------------------------------
    -- Phase 1: Travel to first unbuilt route plot task.route[task.cursor]
    -- -----------------------------------------------------------------------
    if task.phase == PHASE_TRAVEL_TO_START then
        local targetPlotId = task.route[task.cursor]
        if curPlotId == targetPlotId then
            task.phase = PHASE_LAYING
            task.blockedTurns = 0
            task.travelVisited = {}
            task.lastTravelFromPlot = -1
            task.travelSteps = 0
        else
            local maxTravelSteps = task.maxTravelSteps or 60
            if (task.travelSteps or 0) >= maxTravelSteps then
                FinishTask(unitID, Locale.Lookup("LOC_MPPACK_AUTORAIL_PAUSED_BLOCKED"), false)
                return false
            end

            local nextPlot = GetNextApproachPlot(pUnit, targetPlotId, task)
            if nextPlot == nil then
                task.blockedTurns = task.blockedTurns + 1
                if task.blockedTurns >= MAX_BLOCKED_TURNS then
                    FinishTask(unitID, Locale.Lookup("LOC_MPPACK_AUTORAIL_PAUSED_BLOCKED"), false)
                    return false
                end
                RequestSkipTurn(pUnit, task)
                return false
            end

            local stepMP = GetActualStepMP(curPlot, nextPlot, maxMoves)
            if moves < maxMoves and moves < stepMP then
                RequestSkipTurn(pUnit, task)
                return false
            end

            ClearLateExpectation(task)
            task.travelVisited = task.travelVisited or {}
            task.travelVisited[curPlotId] = true
            task.lastTravelFromPlot = curPlotId
            task.travelSteps = (task.travelSteps or 0) + 1

            m_InFlightUnitID = unitID
            task.pendingOp = OP_MOVE_TO_START
            task.pendingPlot = nextPlot:GetIndex()
            if RequestMoveStep(pUnit, nextPlot) then
                -- Guard against synchronous single-player completion already clearing m_InFlightUnitID
                if m_InFlightUnitID == unitID and task.pendingOp == OP_MOVE_TO_START then
                    StartStepTimer(function() OnStepWatchdogTimeout(unitID) end)
                end
                return true
            else
                m_InFlightUnitID = nil
                task.pendingOp = OP_NONE
                task.pendingPlot = nil
                if moves < maxMoves then
                    RequestSkipTurn(pUnit, task)
                else
                    task.blockedTurns = task.blockedTurns + 1
                    if task.blockedTurns >= MAX_BLOCKED_TURNS then
                        FinishTask(unitID, Locale.Lookup("LOC_MPPACK_AUTORAIL_PAUSED_BLOCKED"), false)
                        return false
                    end
                    RequestSkipTurn(pUnit, task)
                end
                return false
            end
        end
    end

    -- -----------------------------------------------------------------------
    -- Phase 2: Lay Railroads along route[cursor .. #route]
    -- -----------------------------------------------------------------------
    if curPlotId ~= task.route[task.cursor] then
        -- Sync if already stepped to cursor + 1
        if task.cursor < #task.route and curPlotId == task.route[task.cursor + 1] then
            task.cursor = task.cursor + 1
        else
            -- Unit is off-route (e.g. external displacement): cancel safely
            ClearTask(unitID)
            return false
        end
    end

    -- Step 2a: Repair pillaged Railroad (free) or Build new Railroad on current tile
    if not HasActiveRailroad(curPlot) and task.skipBuildPlot ~= curPlotId then
        if IsPillagedRailroad(curPlot) then
            ClearLateExpectation(task)
            m_InFlightUnitID = unitID
            task.pendingOp = OP_REPAIR_ROUTE
            task.pendingPlot = curPlotId
            if RequestRepairRailroad(pUnit) then
                if m_InFlightUnitID == unitID and task.pendingOp == OP_REPAIR_ROUTE then
                    StartStepTimer(function() OnStepWatchdogTimeout(unitID) end)
                end
                return true
            end
            m_InFlightUnitID = nil
            task.pendingOp = OP_NONE
            task.pendingPlot = nil

            if moves < maxMoves then
                RequestSkipTurn(pUnit, task)
                return false
            end

            -- Fallback: if route repair is unavailable at full MP (e.g. ruleset/mod restriction), try rebuilding railroad
            local hasRes, _ = CheckRailroadResources(m_LocalPlayerID, 1)
            if hasRes then
                ClearLateExpectation(task)
                m_InFlightUnitID = unitID
                task.pendingOp = OP_BUILD_ROUTE
                task.pendingPlot = curPlotId
                if RequestBuildRailroad(pUnit) then
                    if m_InFlightUnitID == unitID and task.pendingOp == OP_BUILD_ROUTE then
                        StartStepTimer(function() OnStepWatchdogTimeout(unitID) end)
                    end
                    return true
                end
                m_InFlightUnitID = nil
                task.pendingOp = OP_NONE
                task.pendingPlot = nil
            end
            task.skipBuildPlot = curPlotId
        else
            local hasRes, missingList = CheckRailroadResources(m_LocalPlayerID, 1)
            if not hasRes then
                FinishTask(unitID, Locale.Lookup("LOC_MPPACK_AUTORAIL_PAUSED_NO_RESOURCES", table.concat(missingList, ", ")), false)
                return false
            end

            ClearLateExpectation(task)
            m_InFlightUnitID = unitID
            task.pendingOp = OP_BUILD_ROUTE
            task.pendingPlot = curPlotId
            if RequestBuildRailroad(pUnit) then
                if m_InFlightUnitID == unitID and task.pendingOp == OP_BUILD_ROUTE then
                    StartStepTimer(function() OnStepWatchdogTimeout(unitID) end)
                end
                return true
            end
            m_InFlightUnitID = nil
            task.pendingOp = OP_NONE
            task.pendingPlot = nil

            -- Could not start BUILD_ROUTE even with moves > 0 & resources OK:
            -- If at full MP, mark this tile unbuildable and continue; if partial MP, wait for next turn.
            if moves < maxMoves then
                RequestSkipTurn(pUnit, task)
                return false
            end
            task.skipBuildPlot = curPlotId
        end
    end

    -- Step 2b: Check completion (all remaining tiles on the route already have active Railroads!)
    if task.cursor >= #task.route or not HasRemainingWork(task, task.cursor + 1) then
        -- Do NOT call SKIP_TURN: unit immediately returns to native idle state
        -- so the game alerts "Unit Needs Orders" if MP remains now or next turn!
        FinishTask(unitID, Locale.Lookup("LOC_MPPACK_AUTORAIL_COMPLETED"), false)
        return false
    end

    -- Step 2c: Advance to next plot route[cursor + 1]
    local nextPlotId = task.route[task.cursor + 1]
    local nextPlot = Map.GetPlotByIndex(nextPlotId)
    local pVis = (PlayersVisibility ~= nil and m_LocalPlayerID >= 0) and PlayersVisibility[m_LocalPlayerID] or nil

    -- If borders closed or terrain became impassable mid-route, try dynamic reroute to final needed plot
    if not PF.IsPlotValidForRailroad(nextPlot, m_LocalPlayerID, pVis) then
        local finalPlotId = task.route[#task.route]
        local newPath = PF.FindRailroadPath(curPlotId, finalPlotId, m_LocalPlayerID, {
            railroadIndex = m_RailroadIndex,
            baseMoves = maxMoves,
        })
        if newPath ~= nil and #newPath.plots >= 2 then
            task.route = newPath.plots
            task.cursor = 1
            nextPlotId = task.route[2]
            nextPlot = Map.GetPlotByIndex(nextPlotId)
            RefreshSelectedUnitHighlight()
        else
            FinishTask(unitID, Locale.Lookup("LOC_MPPACK_AUTORAIL_PAUSED_BLOCKED"), false)
            return false
        end
    end

    -- Check if another unit blocks nextPlot
    if IsPlotBlockedByUnit(nextPlot, pUnit, m_LocalPlayerID) then
        if moves < maxMoves then
            RequestSkipTurn(pUnit, task)
            return false
        end
        task.blockedTurns = task.blockedTurns + 1
        if task.blockedTurns >= MAX_BLOCKED_TURNS then
            FinishTask(unitID, Locale.Lookup("LOC_MPPACK_AUTORAIL_PAUSED_BLOCKED"), false)
            return false
        end
        RequestSkipTurn(pUnit, task)
        return false
    end

    -- Check whether remaining MP is sufficient to enter nextPlot this turn
    local stepMP = GetActualStepMP(curPlot, nextPlot, maxMoves)
    if moves < maxMoves and moves < stepMP then
        -- Still mid-route and cannot enter next tile this turn: skip turn so game won't nag
        RequestSkipTurn(pUnit, task)
        return false
    end

    ClearLateExpectation(task)
    m_InFlightUnitID = unitID
    task.pendingOp = OP_MOVE_STEP
    task.pendingPlot = nextPlotId
    if RequestMoveStep(pUnit, nextPlot) then
        if m_InFlightUnitID == unitID and task.pendingOp == OP_MOVE_STEP then
            StartStepTimer(function() OnStepWatchdogTimeout(unitID) end)
        end
        return true
    end
    m_InFlightUnitID = nil
    task.pendingOp = OP_NONE
    task.pendingPlot = nil

    -- Fallback if CanStartOperation(MOVE_TO) returned false
    if moves < maxMoves then
        RequestSkipTurn(pUnit, task)
    else
        task.blockedTurns = task.blockedTurns + 1
        if task.blockedTurns >= MAX_BLOCKED_TURNS then
            FinishTask(unitID, Locale.Lookup("LOC_MPPACK_AUTORAIL_PAUSED_BLOCKED"), false)
            return false
        end
        RequestSkipTurn(pUnit, task)
    end
    return false
end

ProcessNextTask = function()
    if m_InFlightUnitID ~= nil then
        return
    end
    if not IsLocalTurnActive() then
        return
    end

    -- Collect active unit IDs in deterministic ascending order
    local unitIds = {}
    for uid, task in pairs(m_Tasks) do
        if task ~= nil and task.ownerID == m_LocalPlayerID and not task.doneThisTurn then
            unitIds[#unitIds + 1] = uid
        end
    end
    if #unitIds == 0 then
        return
    end
    table.sort(unitIds)

    for _, uid in ipairs(unitIds) do
        local task = m_Tasks[uid]
        if task ~= nil and not task.doneThisTurn then
            local dispatched = StepUnitTask(task)
            if dispatched then
                -- Strictly one in-flight operation at a time
                return
            end
        end
    end
end

ScheduleDispatch = function()
    if m_InFlightUnitID ~= nil then
        return
    end
    if not IsLocalTurnActive() then
        return
    end
    local hasRunnable = false
    for _, task in pairs(m_Tasks) do
        if task ~= nil and task.ownerID == m_LocalPlayerID and not task.doneThisTurn then
            hasRunnable = true
            break
        end
    end
    if not hasRunnable then
        return
    end
    StartDispatchTimer(ProcessNextTask)
end

-- ===========================================================================
-- Completion & Cancellation Event Handlers
-- ===========================================================================
local function CheckInFlightBuildComplete(unitID)
    if m_InFlightUnitID ~= unitID then
        return
    end
    local task = m_Tasks[unitID]
    if task == nil or (task.pendingOp ~= OP_BUILD_ROUTE and task.pendingOp ~= OP_REPAIR_ROUTE) then
        return
    end
    local pUnit = GetLocalUnit(unitID)
    if pUnit == nil then
        ClearTask(unitID)
        ScheduleDispatch()
        return
    end
    local curPlot = Map.GetPlotByIndex(pUnit:GetPlotId())
    if HasActiveRailroad(curPlot) then
        CancelStepTimer()
        m_InFlightUnitID = nil
        task.pendingOp = OP_NONE
        task.pendingPlot = nil
        ClearLateExpectation(task)
        task.retryCount = 0
        task.blockedTurns = 0
        RefreshSelectedUnitHighlight()
        RefreshUnitPanelUI()
        ScheduleDispatch()
    end
end

local function OnUnitMoveComplete(playerID, unitID, x, y)
    if playerID ~= Game.GetLocalPlayer() then
        return
    end
    local task = m_Tasks[unitID]
    if task == nil then
        RefreshFallbackButton()
        return
    end

    local newPlot = Map.GetPlot(x, y)
    local newPlotId = (newPlot ~= nil) and newPlot:GetIndex() or -1

    if m_InFlightUnitID == unitID and (task.pendingOp == OP_MOVE_STEP or task.pendingOp == OP_MOVE_TO_START) then
        CancelStepTimer()
        m_InFlightUnitID = nil
        local op = task.pendingOp
        local expected = task.pendingPlot
        task.pendingOp = OP_NONE
        task.pendingPlot = nil
        ClearLateExpectation(task)
        task.retryCount = 0
        task.blockedTurns = 0

        if op == OP_MOVE_STEP then
            if newPlotId == task.route[task.cursor + 1] then
                task.cursor = task.cursor + 1
            elseif newPlotId ~= expected then
                ClearTask(unitID)
                ScheduleDispatch()
                return
            end
        elseif op == OP_MOVE_TO_START then
            if newPlotId == task.route[task.cursor] then
                task.phase = PHASE_LAYING
                task.travelVisited = {}
                task.lastTravelFromPlot = -1
                task.travelSteps = 0
            elseif expected ~= nil and newPlotId ~= expected then
                -- Allow Mountain Tunnel traversal (entering tunnel entrance lands on tunnel exit)
                local expPlot = Map.GetPlotByIndex(expected)
                if not IsMountainTunnelPlot(expPlot) then
                    ClearTask(unitID)
                    ScheduleDispatch()
                    return
                end
            end
        end

        RefreshSelectedUnitHighlight()
        RefreshUnitPanelUI()
        ScheduleDispatch()
        return
    end

    -- Late MP host echo arriving after watchdog timeout: absorb gracefully instead of cancelling
    if task.lateExpectedOp == OP_MOVE_STEP or task.lateExpectedOp == OP_MOVE_TO_START then
        local lateOp = task.lateExpectedOp
        local lateExpected = task.lateExpectedPlot
        local expPlot = (lateExpected ~= nil) and Map.GetPlotByIndex(lateExpected) or nil
        if lateExpected ~= nil and (newPlotId == lateExpected or (lateOp == OP_MOVE_TO_START and IsMountainTunnelPlot(expPlot))) then
            ClearLateExpectation(task)
            task.retryCount = 0
            task.blockedTurns = 0
            if lateOp == OP_MOVE_STEP and newPlotId == task.route[task.cursor + 1] then
                task.cursor = task.cursor + 1
            elseif lateOp == OP_MOVE_TO_START and newPlotId == task.route[task.cursor] then
                task.phase = PHASE_LAYING
                task.travelVisited = {}
                task.lastTravelFromPlot = -1
                task.travelSteps = 0
            end
            RefreshSelectedUnitHighlight()
            RefreshUnitPanelUI()
            ScheduleDispatch()
            return
        end
    end

    -- Manual player movement while task was idle/waiting: cancel automation cleanly
    CancelTaskByUser(unitID, true)
end

local function OnRouteAddedToMap(plotX, plotY, routeType)
    if m_InFlightUnitID == nil then
        return
    end
    local task = m_Tasks[m_InFlightUnitID]
    if task == nil or (task.pendingOp ~= OP_BUILD_ROUTE and task.pendingOp ~= OP_REPAIR_ROUTE) then
        return
    end
    local pPlot = Map.GetPlot(plotX, plotY)
    if pPlot ~= nil and pPlot:GetIndex() == task.pendingPlot then
        CheckInFlightBuildComplete(m_InFlightUnitID)
    end
end

local function OnUnitMovementPointsChanged(playerID, unitID)
    if playerID ~= Game.GetLocalPlayer() then
        return
    end
    if m_InFlightUnitID == unitID then
        CheckInFlightBuildComplete(unitID)
    end
    RefreshFallbackButton()
end

local function OnUnitOperationDeactivated(playerID, unitID, hOperation)
    if playerID ~= Game.GetLocalPlayer() then
        return
    end
    if m_InFlightUnitID == unitID then
        CheckInFlightBuildComplete(unitID)
    end
end

local function OnUnitMovementPointsRestored(playerID, unitID)
    if playerID ~= Game.GetLocalPlayer() then
        return
    end
    local task = m_Tasks[unitID]
    if task ~= nil then
        local curTurn = (Game.GetCurrentGameTurn ~= nil) and Game.GetCurrentGameTurn() or -1
        if task.skippedTurn ~= curTurn then
            task.doneThisTurn = false
            ScheduleDispatch()
        end
    end
    RefreshFallbackButton()
end

local function OnUnitOperationStarted(playerID, unitID, hOperation)
    if m_IsIssuingOp then
        return
    end
    if playerID ~= Game.GetLocalPlayer() then
        return
    end
    local task = m_Tasks[unitID]
    if task == nil then
        return
    end
    -- Allow our own in-flight operation echo, but cancel if user manually started a different operation
    if m_InFlightUnitID == unitID then
        local expectedHash = GetExpectedOpHash(task.pendingOp)
        if hOperation == expectedHash or (hOperation == m_SkipTurnOpHash and task.doneThisTurn) then
            return
        end
        CancelTaskByUser(unitID, true)
        return
    end
    -- Absorb delayed MP host echo of an operation that previously hit the watchdog timeout
    if task.lateExpectedOpHash ~= nil and hOperation == task.lateExpectedOpHash then
        task.lateExpectedOpHash = nil
        if task.lateExpectedOp == OP_BUILD_ROUTE or task.lateExpectedOp == OP_REPAIR_ROUTE then
            ClearLateExpectation(task)
            ScheduleDispatch()
        end
        return
    end
    if hOperation == m_SkipTurnOpHash and task.doneThisTurn then
        return
    end
    -- Player manually started another operation (e.g. Fortify, Sleep, Build Fort/Airstrip, manual Move)
    CancelTaskByUser(unitID, true)
end

local function OnUnitCommandStarted(playerID, unitID, hCommand)
    if playerID ~= Game.GetLocalPlayer() then
        return
    end
    local task = m_Tasks[unitID]
    if task == nil then
        return
    end
    -- Consume both synchronous (SP) and async (MP) echoes of our own watchdog UNITCOMMAND_CANCEL
    if hCommand == m_CancelCmdHash and (task.expectCancelCmd or 0) > 0 then
        task.expectCancelCmd = task.expectCancelCmd - 1
        return
    end
    if m_IsIssuingOp then
        return
    end
    if m_InFlightUnitID == unitID then
        return
    end
    -- Player manually issued a unit command (e.g. Cancel/Wake/Delete)
    CancelTaskByUser(unitID, true)
end

local function OnUnitRemovedFromMap(playerID, unitID)
    if m_SelectStage ~= STAGE_NONE and unitID == m_SelectUnitID and playerID == Game.GetLocalPlayer() then
        ExitSelectionMode(true)
    end
    if m_Tasks[unitID] ~= nil and playerID == m_Tasks[unitID].ownerID then
        ClearTask(unitID)
    end
    RefreshFallbackButton()
end

local function OnUnitSelectionChanged(playerID, unitID, hexI, hexJ, hexK, bSelected, bEditable)
    if not bSelected then
        -- Clear our active-route highlight on deselect BEFORE a newly selected Great Person paints its layer
        if m_ActiveLayerOn and playerID == Game.GetLocalPlayer() then
            ClearActiveRouteHighlight(false)
        end
        RefreshFallbackButton()
        return
    end
    if m_SelectStage ~= STAGE_NONE and unitID ~= m_SelectUnitID then
        ExitSelectionMode(true)
    end
    RefreshSelectedUnitHighlight()
    RefreshFallbackButton()
end

local function OnInterfaceModeChanged(oldMode, newMode)
    if m_SelectStage ~= STAGE_NONE and newMode ~= InterfaceModeTypes.WB_SELECT_PLOT then
        -- When returning to SELECTION with a unit selected, SelectedUnit.lua may have already
        -- painted Hex_Coloring_Movement; avoid wiping its freshly restored movement highlight.
        local keepLayer = (newMode == InterfaceModeTypes.SELECTION and UI.GetHeadSelectedUnit() ~= nil)
        ExitSelectionMode(false, keepLayer)
        RefreshSelectedUnitHighlight()
    end
end

local function OnLocalPlayerTurnBegin()
    m_LocalPlayerID = Game.GetLocalPlayer()
    m_IsIssuingOp = false
    CancelStepTimer()
    CancelDispatchTimer()
    m_InFlightUnitID = nil

    for uid, task in pairs(m_Tasks) do
        if task.ownerID == m_LocalPlayerID then
            task.doneThisTurn = false
            task.pendingOp = OP_NONE
            task.pendingPlot = nil
            ClearLateExpectation(task)
            task.retryCount = 0
            task.expectCancelCmd = 0
            if task.phase == PHASE_TRAVEL_TO_START then
                task.travelVisited = {}
                task.lastTravelFromPlot = -1
            end
        end
    end

    RefreshFallbackButton()
    RefreshSelectedUnitHighlight()
    ScheduleDispatch()
end

local function OnLocalPlayerTurnEnd()
    ExitSelectionMode(true)
    m_IsIssuingOp = false
    CancelStepTimer()
    CancelDispatchTimer()
    if m_InFlightUnitID ~= nil then
        local t = m_Tasks[m_InFlightUnitID]
        if t ~= nil then
            t.pendingOp = OP_NONE
            t.pendingPlot = nil
        end
        m_InFlightUnitID = nil
    end
    for _, task in pairs(m_Tasks) do
        if task ~= nil then
            task.expectCancelCmd = 0
            ClearLateExpectation(task)
        end
    end
    HideBanner()
    if Controls and Controls.AutoRailroadFallbackGrid then
        Controls.AutoRailroadFallbackGrid:SetHide(true)
    end
end

local function OnLocalPlayerChanged()
    ExitSelectionMode(true)
    ClearAllHighlights()
    m_IsIssuingOp = false
    CancelStepTimer()
    CancelDispatchTimer()
    HideBanner()
    m_Tasks = {}
    m_InFlightUnitID = nil
    m_LocalPlayerID = Game.GetLocalPlayer()
    RefreshFallbackButton()
end

local function OnResearchCompleted(playerID)
    if playerID == Game.GetLocalPlayer() then
        RefreshFallbackButton()
        RefreshUnitPanelUI()
    end
end

-- ===========================================================================
-- Exposed API for UnitPanel Hook (Same Box as Build Railroad) & Fallback Button
-- ===========================================================================
local function GetButtonStateForUnit(pUnit)
    if not IsEligibleUnit(pUnit) then
        return false, false, nil, nil, nil, false
    end
    local unitID = pUnit:GetID()
    local task = m_Tasks[unitID]
    if task ~= nil then
        local done, total, remainBuild = GetTaskProgress(task)
        local title = Locale.Lookup("LOC_MPPACK_AUTORAIL_BTN_CANCEL_TITLE")
        local desc = Locale.Lookup("LOC_MPPACK_AUTORAIL_BTN_CANCEL_DESC", done, total, remainBuild)
        return true, true, title, title .. "[NEWLINE][NEWLINE]" .. desc, "ICON_UNITCOMMAND_CANCEL", false
    else
        local title = Locale.Lookup("LOC_MPPACK_AUTORAIL_BTN_TITLE")
        local desc = Locale.Lookup("LOC_MPPACK_AUTORAIL_BTN_DESC")
        local isDisabled = not IsLocalTurnActive()
        return true, false, title, title .. "[NEWLINE][NEWLINE]" .. desc, "ICON_UNITOPERATION_BUILD_ROUTE", isDisabled
    end
end

local function OnActionButtonClicked(unitID)
    local pUnit = (unitID ~= nil and unitID >= 0) and GetLocalUnit(unitID) or UI.GetHeadSelectedUnit()
    if pUnit == nil or not IsEligibleUnit(pUnit) then
        return
    end
    local uid = pUnit:GetID()
    if m_Tasks[uid] ~= nil then
        CancelTaskByUser(uid, false)
        return
    end
    if m_SelectStage ~= STAGE_NONE and m_SelectUnitID == uid then
        ExitSelectionMode(true)
        RefreshSelectedUnitHighlight()
        return
    end
    EnterSelectionMode(pUnit)
end

RefreshUnitPanelUI = function()
    if m_UnitPanelHooked then
        if m_UnitPanelRefresh ~= nil then
            pcall(m_UnitPanelRefresh)
        end
    else
        RefreshFallbackButton()
    end
end

-- Fallback mounting (only used if a panel overhaul mod disables UnitPanel_MPPack_Perf.lua)
local function RefreshFallbackStackLayout(pStack)
    if pStack == nil then return end
    if pStack.CalculateSize ~= nil then pStack:CalculateSize() end
    if pStack.ReprocessAnchoring ~= nil then pStack:ReprocessAnchoring() end
    local pParent = (pStack.GetParent ~= nil) and pStack:GetParent() or nil
    if pParent ~= nil then
        if pParent.CalculateSize ~= nil then pParent:CalculateSize() end
        if pParent.ReprocessAnchoring ~= nil then pParent:ReprocessAnchoring() end
    end
end

local function GetFallbackParentStack()
    return ContextPtr:LookUpControl("/InGame/UnitPanel/StandardActionsStack")
        or ContextPtr:LookUpControl("/InGame/UnitPanel/BuildActionsStack")
end

RefreshFallbackButton = function()
    if m_UnitPanelHooked or Controls == nil or Controls.AutoRailroadFallbackGrid == nil then
        if Controls and Controls.AutoRailroadFallbackGrid and not Controls.AutoRailroadFallbackGrid:IsHidden() then
            Controls.AutoRailroadFallbackGrid:SetHide(true)
        end
        return
    end
    local pStack = GetFallbackParentStack()
    if pStack == nil then
        return
    end
    if not m_FallbackMounted or Controls.AutoRailroadFallbackGrid:GetParent() ~= pStack then
        Controls.AutoRailroadFallbackGrid:ChangeParent(pStack)
        if Controls.AutoRailroadFallbackButton then
            Controls.AutoRailroadFallbackButton:RegisterCallback(Mouse.eLClick, function()
                OnActionButtonClicked(nil)
            end)
        end
        m_FallbackMounted = true
    end

    local pUnit = UI.GetHeadSelectedUnit()
    local visible, _, _, tooltip, icon = GetButtonStateForUnit(pUnit)
    if not visible or not IsLocalTurnActive() then
        local wasVisible = not Controls.AutoRailroadFallbackGrid:IsHidden()
        Controls.AutoRailroadFallbackGrid:SetHide(true)
        if wasVisible then
            RefreshFallbackStackLayout(pStack)
        end
        return
    end

    Controls.AutoRailroadFallbackGrid:SetHide(false)
    if Controls.AutoRailroadFallbackIcon and icon ~= nil then
        Controls.AutoRailroadFallbackIcon:SetIcon(icon)
    end
    if Controls.AutoRailroadFallbackButton then
        Controls.AutoRailroadFallbackButton:SetToolTipString(tooltip or "")
    end
    Controls.AutoRailroadFallbackGrid:SetToolTipString(tooltip or "")
    RefreshFallbackStackLayout(pStack)
end

-- ===========================================================================
-- Banner Button Callbacks
-- ===========================================================================
local function OnBannerCancelClicked()
    if m_SelectStage ~= STAGE_NONE then
        ExitSelectionMode(true)
        RefreshSelectedUnitHighlight()
    else
        HideBanner()
    end
end

local function OnBannerLocateClicked()
    if m_LocateUnitID < 0 then
        return
    end
    local pUnit = GetLocalUnit(m_LocateUnitID)
    if pUnit ~= nil then
        UI.LookAtPlot(pUnit:GetX(), pUnit:GetY())
        UI.SelectUnit(pUnit)
    end
    HideBanner()
end

-- ===========================================================================
-- Initialization & Shutdown (Full MP Lifecycle Cleanup)
-- ===========================================================================
local function Initialize()
    if m_Initialized then
        return
    end
    m_LocalPlayerID = Game.GetLocalPlayer()

    BuildDatabaseCache()
    PF.ResetCache()

    if m_RailroadIndex < 0 then
        -- Gathering Storm Railroads not present in this ruleset; remain dormant
        return
    end
    m_Initialized = true

    m_SelectLensLayer = UILens.CreateLensLayerHash("Hex_Coloring_Movement")
    m_ActiveLensLayer = UILens.CreateLensLayerHash("Hex_Coloring_Great_People")

    if Controls.BannerCancelButton then
        Controls.BannerCancelButton:RegisterCallback(Mouse.eLClick, OnBannerCancelClicked)
    end
    if Controls.BannerLocateButton then
        Controls.BannerLocateButton:RegisterCallback(Mouse.eLClick, OnBannerLocateClicked)
    end

    -- Expose clean API for UnitPanel BUILD-box button injection
    ExposedMembers.MPPack_AutoRailroad = {
        GetButtonStateForUnit = GetButtonStateForUnit,
        OnActionButtonClicked = OnActionButtonClicked,
        RegisterUnitPanelHook = function(refreshFn)
            m_UnitPanelHooked = true
            if type(refreshFn) == "function" then
                m_UnitPanelRefresh = refreshFn
            end
            if Controls and Controls.AutoRailroadFallbackGrid then
                local wasVisible = not Controls.AutoRailroadFallbackGrid:IsHidden()
                Controls.AutoRailroadFallbackGrid:SetHide(true)
                if wasVisible and m_FallbackMounted then
                    RefreshFallbackStackLayout(Controls.AutoRailroadFallbackGrid:GetParent())
                end
            end
        end,
        UnregisterUnitPanelHook = function()
            m_UnitPanelHooked = false
            m_UnitPanelRefresh = nil
        end,
    }

    LuaEvents.WorldInput_WBSelectPlot.Add(OnWorldInputSelectPlot)
    Events.InterfaceModeChanged.Add(OnInterfaceModeChanged)
    Events.UnitSelectionChanged.Add(OnUnitSelectionChanged)
    Events.UnitMoveComplete.Add(OnUnitMoveComplete)
    Events.UnitMovementPointsChanged.Add(OnUnitMovementPointsChanged)
    Events.UnitRemovedFromMap.Add(OnUnitRemovedFromMap)
    Events.ResearchCompleted.Add(OnResearchCompleted)
    Events.LocalPlayerTurnBegin.Add(OnLocalPlayerTurnBegin)
    Events.LocalPlayerTurnEnd.Add(OnLocalPlayerTurnEnd)
    Events.LocalPlayerChanged.Add(OnLocalPlayerChanged)

    if Events.UnitMovementPointsRestored ~= nil then
        Events.UnitMovementPointsRestored.Add(OnUnitMovementPointsRestored)
    end
    if Events.RouteAddedToMap ~= nil then
        Events.RouteAddedToMap.Add(OnRouteAddedToMap)
    end
    if Events.UnitOperationDeactivated ~= nil then
        Events.UnitOperationDeactivated.Add(OnUnitOperationDeactivated)
    end
    if Events.UnitOperationStarted ~= nil then
        Events.UnitOperationStarted.Add(OnUnitOperationStarted)
    end
    if Events.UnitCommandStarted ~= nil then
        Events.UnitCommandStarted.Add(OnUnitCommandStarted)
    end

    LuaEvents.MPPack_AutoRailroad_Ready()
    RefreshFallbackButton()
end

local function OnShutdown()
    ExitSelectionMode(false)
    ClearAllHighlights()
    m_IsIssuingOp = false
    CancelStepTimer()
    CancelDispatchTimer()
    HideBanner()
    m_Tasks = {}
    m_InFlightUnitID = nil

    if m_Initialized then
        m_Initialized = false
        LuaEvents.WorldInput_WBSelectPlot.Remove(OnWorldInputSelectPlot)
        Events.InterfaceModeChanged.Remove(OnInterfaceModeChanged)
        Events.UnitSelectionChanged.Remove(OnUnitSelectionChanged)
        Events.UnitMoveComplete.Remove(OnUnitMoveComplete)
        Events.UnitMovementPointsChanged.Remove(OnUnitMovementPointsChanged)
        Events.UnitRemovedFromMap.Remove(OnUnitRemovedFromMap)
        Events.ResearchCompleted.Remove(OnResearchCompleted)
        Events.LocalPlayerTurnBegin.Remove(OnLocalPlayerTurnBegin)
        Events.LocalPlayerTurnEnd.Remove(OnLocalPlayerTurnEnd)
        Events.LocalPlayerChanged.Remove(OnLocalPlayerChanged)

        if Events.UnitMovementPointsRestored ~= nil then
            Events.UnitMovementPointsRestored.Remove(OnUnitMovementPointsRestored)
        end
        if Events.RouteAddedToMap ~= nil then
            Events.RouteAddedToMap.Remove(OnRouteAddedToMap)
        end
        if Events.UnitOperationDeactivated ~= nil then
            Events.UnitOperationDeactivated.Remove(OnUnitOperationDeactivated)
        end
        if Events.UnitOperationStarted ~= nil then
            Events.UnitOperationStarted.Remove(OnUnitOperationStarted)
        end
        if Events.UnitCommandStarted ~= nil then
            Events.UnitCommandStarted.Remove(OnUnitCommandStarted)
        end
    end

    Events.LoadGameViewStateDone.Remove(Initialize)

    if ExposedMembers ~= nil and ExposedMembers.MPPack_AutoRailroad ~= nil then
        ExposedMembers.MPPack_AutoRailroad = nil
    end
    m_UnitPanelHooked = false
    m_UnitPanelRefresh = nil

    if m_FallbackMounted and Controls ~= nil and Controls.AutoRailroadFallbackGrid ~= nil then
        local pParent = Controls.AutoRailroadFallbackGrid:GetParent()
        if pParent ~= nil then
            pcall(function() pParent:DestroyChild(Controls.AutoRailroadFallbackGrid) end)
            RefreshFallbackStackLayout(pParent)
        end
        m_FallbackMounted = false
    end
end

local function OnInit(isReload)
    if isReload then
        Initialize()
    end
end

ContextPtr:SetInitHandler(OnInit)
ContextPtr:SetShutdown(OnShutdown)
Events.LoadGameViewStateDone.Add(Initialize)
