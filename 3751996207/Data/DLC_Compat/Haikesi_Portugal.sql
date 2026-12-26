-- ===========================================================================
-- Haikesi_Portugal.sql — 葡萄牙 DLC 专属海克斯（按需加载）
--
-- 依赖 DLC: Portugal (Steam mod GUID: FFDF4E79-DEE2-47BB-919B-F5739106627A)
-- 仅当该 DLC 启用时才由 modinfo 的 ActionCriteria (ModInUse) 加载本文件。
--
-- 受影响海克斯：
--   GOLDRENDRUNE  夺金 —— 效果用 MODIFIER_PLAYER_ADJUST_INTERNATIONAL_TRADE_ROUTE_YIELD_MODIFIER（本 DLC 定义）
-- ===========================================================================

-- Relic 定义
INSERT INTO Haikesi_Relics (RelicType, Name, Description, Flavor, Icon, Rarity) VALUES
('GOLDRENDRUNE', 'LOC_HAIKESI_RELIC_GOLDRENDRUNE_NAME', 'LOC_HAIKESI_RELIC_GOLDRENDRUNE_DESCRIPTION', 'LOC_HAIKESI_RELIC_GOLDRENDRUNE_FLAVOR', 'ICON_HAIKESI_RELIC_GOLDRENDRUNE', 'PRISMATIC');

-- 调参
UPDATE Haikesi_Relics SET IsActive = 1 WHERE RelicType = 'GOLDRENDRUNE';
UPDATE Haikesi_Relics SET IsRepeatable = 0 WHERE RelicType = 'GOLDRENDRUNE';         -- 夺金

-- 效果 Modifier 链（无前置门槛，通用海克斯）
-- 夺金 (GOLDRENDRUNE): 国际贸易路线 +50% 金币
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_GOLDRENDER_TRADE_GOLD', 'MODIFIER_PLAYER_ADJUST_INTERNATIONAL_TRADE_ROUTE_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_GOLDRENDER_TRADE_GOLD', 'Amount', '50');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_GOLDRENDER_TRADE_GOLD', 'YieldType', 'YIELD_GOLD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('GOLDRENDRUNE', 'MODIFIER_NW_GOLDRENDER_TRADE_GOLD');
