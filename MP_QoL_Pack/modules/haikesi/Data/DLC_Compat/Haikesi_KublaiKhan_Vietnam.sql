-- ===========================================================================
-- Haikesi_KublaiKhan_Vietnam.sql — 忽必烈&越南 DLC 专属海克斯（按需加载）
--
-- 依赖 DLC: KublaiKhan_Vietnam (Steam mod GUID: A3F42CD4-6C3E-4F5A-BC81-BE29E0C0B87C)
-- 仅当该 DLC 启用时才由 modinfo 的 ActionCriteria (ModInUse) 加载本文件。
--
-- 受影响海克斯：
--   MASTEROFDUALITYRUNE  城池 —— 特色区域 DISTRICT_THANH（越南）
-- ===========================================================================

-- Relic 定义
INSERT INTO Haikesi_Relics (RelicType, Name, Description, Flavor, Icon, Rarity) VALUES
('MASTEROFDUALITYRUNE', 'LOC_HAIKESI_RELIC_MASTEROFDUALITYRUNE_NAME', 'LOC_HAIKESI_RELIC_MASTEROFDUALITYRUNE_DESCRIPTION', 'LOC_HAIKESI_RELIC_MASTEROFDUALITYRUNE_FLAVOR', 'ICON_HAIKESI_RELIC_MASTEROFDUALITYRUNE', 'PRISMATIC');

-- 调参
UPDATE Haikesi_Relics SET IsActive = 1 WHERE RelicType = 'MASTEROFDUALITYRUNE';     -- 城池（越南）
UPDATE Haikesi_Relics SET IsRepeatable = 0 WHERE RelicType = 'MASTEROFDUALITYRUNE';
UPDATE Haikesi_Relics SET Weight = 9000 WHERE RelicType = 'MASTEROFDUALITYRUNE';

-- 前置门槛
INSERT INTO Haikesi_Relic_Prerequisites
    (RelicType, PrerequisiteKind, PrerequisiteType, AllowInProgress) VALUES
    ('MASTEROFDUALITYRUNE', 'TRAIT', 'TRAIT_CIVILIZATION_DISTRICT_THANH', 0);

-- 效果 Modifier 链
-- 城池 (MASTEROFDUALITYRUNE): 城池每与 1 个区域相邻,额外 +2 文化值
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_THANH_CULTURE_ADJACENCY', 'MODIFIER_PLAYER_CITIES_DISTRICT_ADJACENCY');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_THANH_CULTURE_ADJACENCY', 'DistrictType', 'DISTRICT_THANH'),
    ('MODIFIER_NW_THANH_CULTURE_ADJACENCY', 'YieldType', 'YIELD_CULTURE'),
    ('MODIFIER_NW_THANH_CULTURE_ADJACENCY', 'Amount', '2'),
    ('MODIFIER_NW_THANH_CULTURE_ADJACENCY', 'TilesRequired', '1'),
    ('MODIFIER_NW_THANH_CULTURE_ADJACENCY', 'Description', 'LOC_HAIKESI_THANH_DISTRICT_ADJACENCY');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('MASTEROFDUALITYRUNE', 'MODIFIER_NW_THANH_CULTURE_ADJACENCY');
