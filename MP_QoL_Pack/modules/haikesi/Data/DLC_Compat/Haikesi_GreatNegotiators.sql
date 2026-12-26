-- ===========================================================================
-- Haikesi_GreatNegotiators.sql — 大谈判家领袖包 DLC 专属海克斯（按需加载）
--
-- 依赖 DLC: GreatNegotiators (Steam mod GUID: 7A66DB58-B354-4061-8C80-95B638DD6F6C)
-- 仅当该 DLC 启用时才由 modinfo 的 ActionCriteria (ModInUse) 加载本文件。
--
-- 受影响海克斯：
--   FEELTHEBURNRUNE  曼丁哥商埠升级 —— 宜居效果用 MODIFIER_PLAYER_DISTRICTS_ADJUST_DISTRICT_AMENITY（本 DLC 定义）
-- ===========================================================================

-- Relic 定义
INSERT INTO Haikesi_Relics (RelicType, Name, Description, Flavor, Icon, Rarity) VALUES
('FEELTHEBURNRUNE', 'LOC_HAIKESI_RELIC_FEELTHEBURNRUNE_NAME', 'LOC_HAIKESI_RELIC_FEELTHEBURNRUNE_DESCRIPTION', 'LOC_HAIKESI_RELIC_FEELTHEBURNRUNE_FLAVOR', 'ICON_HAIKESI_RELIC_FEELTHEBURNRUNE', 'PRISMATIC');

-- 调参
UPDATE Haikesi_Relics SET IsActive = 1 WHERE RelicType = 'FEELTHEBURNRUNE';         -- 曼丁哥商埠升级（马里）
UPDATE Haikesi_Relics SET IsRepeatable = 0 WHERE RelicType = 'FEELTHEBURNRUNE';
UPDATE Haikesi_Relics SET Weight = 9000 WHERE RelicType = 'FEELTHEBURNRUNE';

-- 前置门槛
INSERT INTO Haikesi_Relic_Prerequisites
    (RelicType, PrerequisiteKind, PrerequisiteType, AllowInProgress) VALUES
    ('FEELTHEBURNRUNE', 'TRAIT', 'TRAIT_CIVILIZATION_DISTRICT_SUGUBA', 0);

-- 效果 Modifier 链
-- 曼丁哥商埠升级 (FEELTHEBURNRUNE): 每个 SUGUBA +2 宜居、+1 住房、+2 生产力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_SUGUBA_AMENITY',   'MODIFIER_PLAYER_DISTRICTS_ADJUST_DISTRICT_AMENITY', 'NW_DISTRICT_IS_DISTRICT_SUGUBA'),
    ('MODIFIER_NW_SUGUBA_HOUSING',   'MODIFIER_PLAYER_DISTRICTS_ADJUST_HOUSING',          'NW_DISTRICT_IS_DISTRICT_SUGUBA'),
    ('MODIFIER_NW_SUGUBA_PRODUCTION','MODIFIER_PLAYER_DISTRICTS_ADJUST_YIELD_CHANGE',     'NW_DISTRICT_IS_DISTRICT_SUGUBA');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SUGUBA_AMENITY',    'Amount',    '2'),
    ('MODIFIER_NW_SUGUBA_HOUSING',    'Amount',    '1'),
    ('MODIFIER_NW_SUGUBA_PRODUCTION', 'Amount',    '2'),
    ('MODIFIER_NW_SUGUBA_PRODUCTION', 'YieldType', 'YIELD_PRODUCTION');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('FEELTHEBURNRUNE', 'MODIFIER_NW_SUGUBA_AMENITY'),
    ('FEELTHEBURNRUNE', 'MODIFIER_NW_SUGUBA_HOUSING'),
    ('FEELTHEBURNRUNE', 'MODIFIER_NW_SUGUBA_PRODUCTION');
