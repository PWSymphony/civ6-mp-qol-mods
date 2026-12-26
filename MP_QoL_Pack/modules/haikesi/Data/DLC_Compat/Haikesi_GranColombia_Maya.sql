-- ===========================================================================
-- Haikesi_GranColombia_Maya.sql — 玛雅 DLC 专属海克斯（按需加载）
--
-- 依赖 DLC: GranColombia_Maya (Steam mod GUID: 9DE86512-DE1A-400D-8C0A-AB46EBBF76B9)
-- 仅当该 DLC 启用时才由 modinfo 的 ActionCriteria (ModInUse) 加载本文件。
--
-- 受影响海克斯：
--   MAYABUPGRADERUNE  升级：玛雅布 —— 前置玛雅文明 Trait，效果"首都 6 格内建城给建造者"
--
-- 效果复用原版 Lady Six Sky 领袖能力的现成引擎实现：
--   MODIFIER_PLAYER_CITIES_GRANT_UNIT_IN_CITY_GRANCOLOMBIA_MAYA（本 DLC 定义）
--   OBJECT_IS_FOUNDED_6_TILES_FROM_CAPITAL_NOT_CAPITAL_REQUIREMENTS（本 DLC 定义）
-- ===========================================================================

-- Relic 定义
INSERT INTO Haikesi_Relics (RelicType, Name, Description, Flavor, Icon, Rarity) VALUES
('MAYABUPGRADERUNE', 'LOC_HAIKESI_RELIC_MAYABUPGRADERUNE_NAME', 'LOC_HAIKESI_RELIC_MAYABUPGRADERUNE_DESCRIPTION', 'LOC_HAIKESI_RELIC_MAYABUPGRADERUNE_FLAVOR', 'ICON_HAIKESI_RELIC_MAYABUPGRADERUNE', 'PRISMATIC');

-- 调参
UPDATE Haikesi_Relics SET IsActive = 1 WHERE RelicType = 'MAYABUPGRADERUNE';     -- 升级：玛雅布（玛雅）
UPDATE Haikesi_Relics SET IsRepeatable = 0 WHERE RelicType = 'MAYABUPGRADERUNE';
UPDATE Haikesi_Relics SET Weight = 9000 WHERE RelicType = 'MAYABUPGRADERUNE';

-- 前置门槛：玛雅文明 Trait（TRAIT_CIVILIZATION_MAYAB）
INSERT INTO Haikesi_Relic_Prerequisites
    (RelicType, PrerequisiteKind, PrerequisiteType, AllowInProgress) VALUES
    ('MAYABUPGRADERUNE', 'TRAIT', 'TRAIT_CIVILIZATION_MAYAB', 0);

-- 效果 Modifier 链
-- 升级：玛雅布 (MAYABUPGRADERUNE): 首都 6 格内（非首都、原始拥有者）每建成一城，立刻获得 1 建造者
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, Permanent, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_MAYAB_GRANT_BUILDER', 'MODIFIER_PLAYER_CITIES_GRANT_UNIT_IN_CITY_GRANCOLOMBIA_MAYA', 1, 'OBJECT_IS_FOUNDED_6_TILES_FROM_CAPITAL_NOT_CAPITAL_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_MAYAB_GRANT_BUILDER', 'UnitType', 'UNIT_BUILDER'),
    ('MODIFIER_NW_MAYAB_GRANT_BUILDER', 'Amount', '1');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('MAYABUPGRADERUNE', 'MODIFIER_NW_MAYAB_GRANT_BUILDER');
