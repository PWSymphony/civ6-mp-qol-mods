-- ===========================================================================
-- Haikesi_Trigger.lua — 海克斯大乱斗 选择次数追踪
-- 注意：触发逻辑在 UI Panel 中（避免 PROP 同步延迟）
-- ===========================================================================

--||======================= 选择后递增计数 ========================||--
function OnRelicSelected(playerID, param)
    local pPlayer = Players[playerID]
    if pPlayer == nil then
        print("[Haikesi Trigger] 错误: OnRelicSelected — 无效玩家ID: " .. tostring(playerID))
        return
    end
    -- 量子计算触发的额外选择不计入常规选择次数，也不推进 PVE 时代计数，避免吃掉下一次常规回合海克斯
    if param ~= nil and param.IsQuantumPick == true then
        print("[Haikesi Trigger] 玩家" .. playerID .. " 完成量子计算额外选择（常规计数不变）")
        return
    end
    local count = pPlayer:GetProperty('PROP_NW_HAIKESI_SELECT_COUNT') or 0
    pPlayer:SetProperty('PROP_NW_HAIKESI_SELECT_COUNT', count + 1)
    -- PVE模式：记录本次选择时的时代，供下次触发判断是否进入新时代
    local currentEra = pPlayer:GetEra()
    pPlayer:SetProperty('PROP_NW_HAIKESI_PVE_ERA', currentEra)
    print("[Haikesi Trigger] 玩家" .. playerID .. " 确认选择，次数=" .. (count + 1) .. "，时代=" .. currentEra)
end

--||======================= INIT ========================||--
local g_Initialized = false
function Initialize()
    if g_Initialized then return end
    g_Initialized = true
    GameEvents.HaikesiSelectRelic.Add(OnRelicSelected)
    print("[Haikesi Trigger] 选择次数追踪初始化完成")
end

-- 【联机防重载】必须在 GameplayScript 加载期立即注册，禁止延迟到客户端本地 Events.LoadScreenClose
Initialize()
