-- ===========================================================================
-- Haikesi_Cap_Gate.sql — 海克斯上限与舍弃门控层（LoadOrder = 16810）
--
-- 架构说明（经 Phase 0 实机探针验证）：
--   1. MODIFIER_NW_HAIKESI_CAP_GATE = COLLECTION_PLAYER_CAPITAL_CITY +
--      EFFECT_ATTACH_MODIFIER + SubjectRequirementSetId(REQUIREMENT_PLOT_PROPERTY_MATCHES)。
--      实测对城市产出、免费电力及绝大多数 COLLECTION_OWNER 玩家级修饰符（文化、
--      商路容量、影响力、政策槽位等）均可当回合即时开启与归零关闭。
--   2. 对 Phase 0 实测要求 Owner=Player 的数值型修饰符（MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS
--      及 MODIFIER_PLAYER_ADJUST_PROPERTY）自动生成对称负值对冲修饰符（支持 20 层独立槽位）。
--   3. 对 7 个事件触发/利息类海克斯改为由 Gameplay Lua 确定性监听（防迁都重发 + 舍弃即停 +
--      保留历史收益）：
--      DUALWIELDRUNE(U型港使者), DRAWYOURSWORDRUNE(船坞赠船), FEYMAGICRUNE(卫城赠兵),
--      MADSCIENTISTRUNE(大科赠科技), STARLIGHTSPLENDORRUNE(伟人赠市政),
--      MAYABUPGRADERUNE(玛雅布6格赠工人), COMPOUNDINTERESTRUNE(4%国库利息)。
--   4. 修复 SUNDICHORDRUNE(Permanent=1)、COMPENSATIONRUNE(-3%金)、HASTYSCRIBBLERUNE /
--      SINGULARITYAIRUNE(送伟人 RunOnce=0) 在舍弃与迁都时的边界漏洞。
--   5. 自动为全部持续海克斯（含 18 个新增扩展海克斯、DLC 兼容海克斯与 AI 海克斯）、
--      全部可模仿文明/领袖 Trait（MIMICRUNE）及全部进贡城邦宗主国效果（TRIBUTERUNE）
--      生成门控包装或对冲注册表，一次性奖励（RunOnce/Grant）保持不门控、舍弃保留。
--   6. 为所有可重复持续海克斯（IsRepeatable=1）生成 20 层阈值门控（S1..S20），
--      支持叠多层后精准单层舍弃（如 3 层丢 1 层剩 2 层）。
-- ===========================================================================

-- ===========================================================================
-- 0. 注册通用首都门控动态修饰符类型
-- ===========================================================================
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
    ('MODIFIER_NW_HAIKESI_CAP_GATE', 'KIND_MODIFIER');

INSERT OR IGNORE INTO DynamicModifiers (ModifierType, CollectionType, EffectType) VALUES
    ('MODIFIER_NW_HAIKESI_CAP_GATE', 'COLLECTION_PLAYER_CAPITAL_CITY', 'EFFECT_ATTACH_MODIFIER');

-- ===========================================================================
-- 1. 修复个别存量海克斯 Modifier 标志位（防舍弃不回收 & 防迁都重发）
-- ===========================================================================

-- 宿敌之舞(SUNDICHORDRUNE): 去掉 Permanent=1 / RunOnce=1，与街头狂欢节一致，舍弃可回收额外区域位
UPDATE Modifiers
SET RunOnce = 0, Permanent = 0
WHERE ModifierId = 'MODIFIER_NW_SUNDICHORD_EXTRA_DISTRICT_CITY';

-- 代偿(COMPENSATIONRUNE): -3% 金币改为持续可门控（去掉外层 RunOnce=1），+150金/城保持一次性不门控
UPDATE Modifiers
SET RunOnce = 0, Permanent = 0
WHERE ModifierId = 'MODIFIER_NW_COMPENSATION_GOLD_PENALTY';

-- 急就章(HASTYSCRIBBLERUNE) & 鬼斧(SINGULARITYAIRUNE): 一次性送伟人（内外层均标 RunOnce=1, Permanent=1，防迁都新首都重发）
UPDATE Modifiers
SET RunOnce = 1, Permanent = 1
WHERE ModifierId IN (
    'MODIFIER_NW_HASTYSCRIBBLE_GRANT_GENERAL_IN_CITY',
    'MODIFIER_NW_HASTYSCRIBBLE_GRANT_GENERAL',
    'MODIFIER_NW_SINGULARITY_GRANT_ENGINEER_IN_CITY',
    'MODIFIER_NW_SINGULARITY_GRANT_ENGINEER'
);

-- ===========================================================================
-- 2. 构建 1..20 层索引辅助表（用于可重复海克斯阈值门控与对冲槽位）
-- ===========================================================================
CREATE TEMP TABLE MPPack_CapLayers (Layer INTEGER PRIMARY KEY);
INSERT INTO MPPack_CapLayers (Layer) VALUES
    (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),
    (11),(12),(13),(14),(15),(16),(17),(18),(19),(20);

-- ===========================================================================
-- 3. 海克斯修饰符分类注册表：Haikesi_Cap_Modifier_Registry
--    Mode 取值：
--      'LUA_HANDLED' : Gameplay Lua 按当前激活态实时处理（不挂 SQL Modifier）
--      'ONE_SHOT'    : 一次性即时收益，选入时直接挂一次，舍弃保留不回退
--      'COUNTER'     : Player 级数值对冲（如 GREAT_PERSON_POINTS）
--      'CAP_GATE'    : 首都地块属性门控（不可重复 1 层 / 可重复 20 层 S1..S20）
-- ===========================================================================
CREATE TABLE IF NOT EXISTS Haikesi_Cap_Modifier_Registry (
    RelicType     TEXT NOT NULL,
    ModifierId    TEXT NOT NULL,
    Mode          TEXT NOT NULL,
    GatePrefix    TEXT,
    PropName      TEXT,
    MaxLayers     INTEGER NOT NULL DEFAULT 1,
    PRIMARY KEY (RelicType, ModifierId)
);

-- 3a. 7 个事件/利息类修饰符交由 Lua 确定性处理
INSERT OR REPLACE INTO Haikesi_Cap_Modifier_Registry
    (RelicType, ModifierId, Mode, GatePrefix, PropName, MaxLayers)
SELECT hrm.RelicType, hrm.ModifierId, 'LUA_HANDLED', NULL, NULL, 0
FROM Haikesi_Relic_Modifiers hrm
WHERE hrm.ModifierId IN (
    'MODIFIER_NW_COTHON_ENVOY',
    'MODIFIER_NW_DOCKYARDREEF_GRANT_FRIGATE_ATTACH',
    'MODIFIER_NW_ACROPOLIS_GRANT_HOPLITE_ATTACH',
    'MODIFIER_NW_MADSCIENTIST_BOOST',
    'MODIFIER_NW_STARLIGHT_GREATPERSON_ATTACH',
    'MODIFIER_NW_MAYAB_GRANT_BUILDER',
    'MODIFIER_NW_COMPOUNDINTEREST_GOLD'
);

-- 3b. 一次性即时收益类修饰符（绝不门控，已获得的金币/信仰/人口/单位/使者/总督点/伟人永久保留）
INSERT OR IGNORE INTO Haikesi_Cap_Modifier_Registry
    (RelicType, ModifierId, Mode, GatePrefix, PropName, MaxLayers)
SELECT hrm.RelicType, hrm.ModifierId, 'ONE_SHOT', NULL, NULL, 0
FROM Haikesi_Relic_Modifiers hrm
JOIN Modifiers m ON m.ModifierId = hrm.ModifierId
LEFT JOIN ModifierArguments ma ON ma.ModifierId = m.ModifierId AND ma.Name = 'ModifierId'
LEFT JOIN Modifiers cm ON cm.ModifierId = ma.Value
WHERE m.RunOnce = 1
   OR m.ModifierType IN (
        'MODIFIER_PLAYER_GRANT_YIELD',
        'MODIFIER_PLAYER_GRANT_INFLUENCE_TOKEN',
        'MODIFIER_PLAYER_ADJUST_GOVERNOR_POINTS',
        'MODIFIER_PLAYER_CITIES_ADD_POPULATION',
        'MODIFIER_PLAYER_CITIES_GRANT_UNIT_IN_CITY',
        'MODIFIER_PLAYER_GRANT_RANDOM_TECHNOLOGY',
        'MODIFIER_PLAYER_GRANT_RANDOM_CIVIC',
        'MODIFIER_PLAYER_ADJUST_PROPERTY'
      )
   OR (m.ModifierType = 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER'
       AND cm.ModifierType IN (
            'MODIFIER_SINGLE_CITY_GRANT_UNIT_IN_CITY',
            'MODIFIER_SINGLE_CITY_GRANT_GREAT_PERSON_CLASS_IN_CITY',
            'MODIFIER_PLAYER_GRANT_YIELD'
          ));

-- 3c. Player 级伟人点数（Phase 0 实测要求 Owner=Player）→ 对称负值对冲模式
INSERT OR IGNORE INTO Haikesi_Cap_Modifier_Registry
    (RelicType, ModifierId, Mode, GatePrefix, PropName, MaxLayers)
SELECT
    hrm.RelicType,
    hrm.ModifierId,
    'COUNTER',
    'MOD_NW_HK_CNTR_' || hrm.ModifierId || '_',
    NULL,
    CASE WHEN COALESCE(hr.IsRepeatable, 0) = 1 THEN 20 ELSE 1 END
FROM Haikesi_Relic_Modifiers hrm
JOIN Modifiers m ON m.ModifierId = hrm.ModifierId
JOIN Haikesi_Relics hr ON hr.RelicType = hrm.RelicType
WHERE m.ModifierType = 'MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS';

-- 3d. 其余全部持续效果 → 首都地块属性门控（CAP_GATE）
INSERT OR IGNORE INTO Haikesi_Cap_Modifier_Registry
    (RelicType, ModifierId, Mode, GatePrefix, PropName, MaxLayers)
SELECT
    hrm.RelicType,
    hrm.ModifierId,
    'CAP_GATE',
    'MOD_NW_HK_GATE_' || hrm.RelicType || '_' || hrm.ModifierId || '_S',
    'NW_HK_R_' || hrm.RelicType,
    CASE WHEN COALESCE(hr.IsRepeatable, 0) = 1 THEN 20 ELSE 1 END
FROM Haikesi_Relic_Modifiers hrm
JOIN Modifiers m ON m.ModifierId = hrm.ModifierId
JOIN Haikesi_Relics hr ON hr.RelicType = hrm.RelicType;

-- ===========================================================================
-- 4. 批量生成海克斯 CAP_GATE 的 Requirements / RequirementSets / 门控 Modifiers
-- ===========================================================================
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT DISTINCT
    'REQ_' || r.PropName || '_S' || l.Layer,
    'REQUIREMENT_PLOT_PROPERTY_MATCHES'
FROM Haikesi_Cap_Modifier_Registry r
JOIN MPPack_CapLayers l ON l.Layer <= r.MaxLayers
WHERE r.Mode = 'CAP_GATE';

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT DISTINCT
    'REQ_' || r.PropName || '_S' || l.Layer,
    'PropertyName',
    r.PropName
FROM Haikesi_Cap_Modifier_Registry r
JOIN MPPack_CapLayers l ON l.Layer <= r.MaxLayers
WHERE r.Mode = 'CAP_GATE'
UNION ALL
SELECT DISTINCT
    'REQ_' || r.PropName || '_S' || l.Layer,
    'PropertyMinimum',
    CAST(l.Layer AS TEXT)
FROM Haikesi_Cap_Modifier_Registry r
JOIN MPPack_CapLayers l ON l.Layer <= r.MaxLayers
WHERE r.Mode = 'CAP_GATE';

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT DISTINCT
    'REQSET_' || r.PropName || '_S' || l.Layer,
    'REQUIREMENTSET_TEST_ALL'
FROM Haikesi_Cap_Modifier_Registry r
JOIN MPPack_CapLayers l ON l.Layer <= r.MaxLayers
WHERE r.Mode = 'CAP_GATE';

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT DISTINCT
    'REQSET_' || r.PropName || '_S' || l.Layer,
    'REQ_' || r.PropName || '_S' || l.Layer
FROM Haikesi_Cap_Modifier_Registry r
JOIN MPPack_CapLayers l ON l.Layer <= r.MaxLayers
WHERE r.Mode = 'CAP_GATE';

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
SELECT
    r.GatePrefix || l.Layer,
    'MODIFIER_NW_HAIKESI_CAP_GATE',
    'REQSET_' || r.PropName || '_S' || l.Layer
FROM Haikesi_Cap_Modifier_Registry r
JOIN MPPack_CapLayers l ON l.Layer <= r.MaxLayers
WHERE r.Mode = 'CAP_GATE';

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT
    r.GatePrefix || l.Layer,
    'ModifierId',
    r.ModifierId
FROM Haikesi_Cap_Modifier_Registry r
JOIN MPPack_CapLayers l ON l.Layer <= r.MaxLayers
WHERE r.Mode = 'CAP_GATE';

-- ===========================================================================
-- 5. 批量生成海克斯 COUNTER 模式（伟人点数）的负值对冲 Modifiers
-- ===========================================================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId, SubjectRequirementSetId)
SELECT
    r.GatePrefix || l.Layer,
    m.ModifierType,
    m.OwnerRequirementSetId,
    m.SubjectRequirementSetId
FROM Haikesi_Cap_Modifier_Registry r
JOIN Modifiers m ON m.ModifierId = r.ModifierId
JOIN MPPack_CapLayers l ON l.Layer <= r.MaxLayers
WHERE r.Mode = 'COUNTER';

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT
    r.GatePrefix || l.Layer,
    ma.Name,
    CASE
        WHEN ma.Name = 'Amount' THEN CAST(-CAST(ma.Value AS INTEGER) AS TEXT)
        ELSE ma.Value
    END
FROM Haikesi_Cap_Modifier_Registry r
JOIN ModifierArguments ma ON ma.ModifierId = r.ModifierId
JOIN MPPack_CapLayers l ON l.Layer <= r.MaxLayers
WHERE r.Mode = 'COUNTER';

-- ===========================================================================
-- 6. 进贡(TRIBUTERUNE)：城邦宗主国效果门控注册表（Haikesi_Cap_Tribute_Registry）
-- ===========================================================================
CREATE TABLE IF NOT EXISTS Haikesi_Cap_Tribute_Registry (
    TraitType     TEXT NOT NULL,
    ModifierId    TEXT NOT NULL,
    Mode          TEXT NOT NULL,
    GateModifier  TEXT,
    PropName      TEXT,
    PRIMARY KEY (TraitType, ModifierId)
);

-- 6a0. ModCore 生成的 PROPERTY_<TraitType> 标记交由 Lua 直接同步（不走门控）
INSERT OR IGNORE INTO Haikesi_Cap_Tribute_Registry
    (TraitType, ModifierId, Mode, GateModifier, PropName)
SELECT te.TraitType, te.ModifierId, 'PROP_MARKER', NULL, NULL
FROM NW_HAIKESI_TRIBUTE_EFFECTS te
WHERE te.ModifierId LIKE 'MODIFIER_NW_HAIKESI_TRIBUTE_MODFEAT_TRAIT_PROPERTY_%';

-- 6a. 一次性城邦效果（含外层 Cities Attach 一次性子修饰符，保留不回退）
INSERT OR IGNORE INTO Haikesi_Cap_Tribute_Registry
    (TraitType, ModifierId, Mode, GateModifier, PropName)
SELECT te.TraitType, te.ModifierId, 'ONE_SHOT', NULL, NULL
FROM NW_HAIKESI_TRIBUTE_EFFECTS te
JOIN Modifiers m ON m.ModifierId = te.ModifierId
LEFT JOIN ModifierArguments ma ON ma.ModifierId = m.ModifierId AND ma.Name = 'ModifierId'
LEFT JOIN Modifiers cm ON cm.ModifierId = ma.Value
WHERE m.RunOnce = 1
   OR m.ModifierType IN (
        'MODIFIER_PLAYER_GRANT_YIELD',
        'MODIFIER_PLAYER_GRANT_INFLUENCE_TOKEN',
        'MODIFIER_PLAYER_ADJUST_GOVERNOR_POINTS',
        'MODIFIER_PLAYER_CITIES_ADD_POPULATION',
        'MODIFIER_PLAYER_CITIES_GRANT_UNIT_IN_CITY',
        'MODIFIER_PLAYER_GRANT_RANDOM_TECHNOLOGY',
        'MODIFIER_PLAYER_GRANT_RANDOM_CIVIC'
      )
   OR (m.ModifierType = 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER'
       AND cm.ModifierType IN (
            'MODIFIER_SINGLE_CITY_GRANT_UNIT_IN_CITY',
            'MODIFIER_SINGLE_CITY_GRANT_GREAT_PERSON_CLASS_IN_CITY',
            'MODIFIER_PLAYER_GRANT_YIELD'
          ));

-- 6b. 城邦伟人点数及带数值 Amount 的 Player 级属性（Player 级对冲，含 TraitType 防跨城邦 ID 覆盖）
INSERT OR IGNORE INTO Haikesi_Cap_Tribute_Registry
    (TraitType, ModifierId, Mode, GateModifier, PropName)
SELECT te.TraitType, te.ModifierId, 'COUNTER', 'MOD_NW_HK_TCNTR_' || te.TraitType || '_' || te.ModifierId, NULL
FROM NW_HAIKESI_TRIBUTE_EFFECTS te
JOIN Modifiers m ON m.ModifierId = te.ModifierId
WHERE m.ModifierType = 'MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS'
   OR (m.ModifierType = 'MODIFIER_PLAYER_ADJUST_PROPERTY'
       AND EXISTS (
            SELECT 1 FROM ModifierArguments ma
            WHERE ma.ModifierId = m.ModifierId AND ma.Name = 'Amount'
       ));

-- 6c. 其余持续城邦效果 → 首都地块属性门控（含 TraitType 防跨城邦 ID 覆盖）
INSERT OR IGNORE INTO Haikesi_Cap_Tribute_Registry
    (TraitType, ModifierId, Mode, GateModifier, PropName)
SELECT
    te.TraitType,
    te.ModifierId,
    'CAP_GATE',
    'MOD_NW_HK_TGATE_' || te.TraitType || '_' || te.ModifierId,
    'NW_HK_T_' || te.TraitType
FROM NW_HAIKESI_TRIBUTE_EFFECTS te
JOIN Modifiers m ON m.ModifierId = te.ModifierId;

-- 生成城邦 CAP_GATE Requirements / RequirementSets / Modifiers
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT DISTINCT 'REQ_' || PropName, 'REQUIREMENT_PLOT_PROPERTY_MATCHES'
FROM Haikesi_Cap_Tribute_Registry WHERE Mode = 'CAP_GATE';

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT DISTINCT 'REQ_' || PropName, 'PropertyName', PropName
FROM Haikesi_Cap_Tribute_Registry WHERE Mode = 'CAP_GATE'
UNION ALL
SELECT DISTINCT 'REQ_' || PropName, 'PropertyMinimum', '1'
FROM Haikesi_Cap_Tribute_Registry WHERE Mode = 'CAP_GATE';

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT DISTINCT 'REQSET_' || PropName, 'REQUIREMENTSET_TEST_ALL'
FROM Haikesi_Cap_Tribute_Registry WHERE Mode = 'CAP_GATE';

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT DISTINCT 'REQSET_' || PropName, 'REQ_' || PropName
FROM Haikesi_Cap_Tribute_Registry WHERE Mode = 'CAP_GATE';

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
SELECT GateModifier, 'MODIFIER_NW_HAIKESI_CAP_GATE', 'REQSET_' || PropName
FROM Haikesi_Cap_Tribute_Registry WHERE Mode = 'CAP_GATE';

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT GateModifier, 'ModifierId', ModifierId
FROM Haikesi_Cap_Tribute_Registry WHERE Mode = 'CAP_GATE';

-- 生成城邦 COUNTER 负值对冲 Modifiers
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId, SubjectRequirementSetId)
SELECT r.GateModifier, m.ModifierType, m.OwnerRequirementSetId, m.SubjectRequirementSetId
FROM Haikesi_Cap_Tribute_Registry r
JOIN Modifiers m ON m.ModifierId = r.ModifierId
WHERE r.Mode = 'COUNTER';

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT r.GateModifier, ma.Name,
    CASE WHEN ma.Name = 'Amount' THEN CAST(-CAST(ma.Value AS INTEGER) AS TEXT) ELSE ma.Value END
FROM Haikesi_Cap_Tribute_Registry r
JOIN ModifierArguments ma ON ma.ModifierId = r.ModifierId
WHERE r.Mode = 'COUNTER';

-- ===========================================================================
-- 7. 仿生模仿(MIMICRUNE)：文明/领袖 Trait 效果门控注册表（Haikesi_Cap_Mimic_Registry）
--    范围与 Haikesi_Ability_Panel.lua 候选池完全一致：
--      CIVILIZATION_LEVEL_FULL_CIV 的 CivilizationTraits + LEADER_DEFAULT 的 LeaderTraits
--      排除 InternalOnly=1 及绑定特色单位/建筑/区域/改良的 Trait
-- ===========================================================================
CREATE TEMP TABLE MPPack_MimickableTraits (TraitType TEXT PRIMARY KEY);

INSERT OR IGNORE INTO MPPack_MimickableTraits (TraitType)
SELECT DISTINCT ct.TraitType
FROM CivilizationTraits ct
JOIN Civilizations c ON c.CivilizationType = ct.CivilizationType
WHERE c.StartingCivilizationLevelType = 'CIVILIZATION_LEVEL_FULL_CIV'
UNION
SELECT DISTINCT lt.TraitType
FROM LeaderTraits lt
JOIN Leaders l ON l.LeaderType = lt.LeaderType
WHERE l.InheritFrom = 'LEADER_DEFAULT';

DELETE FROM MPPack_MimickableTraits
WHERE TraitType NOT IN (
    SELECT TraitType FROM Traits
    WHERE COALESCE(InternalOnly, 0) = 0 AND Name IS NOT NULL AND Description IS NOT NULL
)
   OR TraitType IN (SELECT TraitType FROM Units WHERE TraitType IS NOT NULL)
   OR TraitType IN (SELECT TraitType FROM Buildings WHERE TraitType IS NOT NULL)
   OR TraitType IN (SELECT TraitType FROM Districts WHERE TraitType IS NOT NULL)
   OR TraitType IN (SELECT TraitType FROM Improvements WHERE TraitType IS NOT NULL);

CREATE TABLE IF NOT EXISTS Haikesi_Cap_Mimic_Registry (
    TraitType     TEXT NOT NULL,
    ModifierId    TEXT NOT NULL,
    Mode          TEXT NOT NULL,
    GateModifier  TEXT,
    PropName      TEXT,
    PRIMARY KEY (TraitType, ModifierId)
);

-- 7a. ModCore 生成的 PROPERTY_<TraitType> 标记交由 Lua 直接同步（不走门控）
INSERT OR IGNORE INTO Haikesi_Cap_Mimic_Registry
    (TraitType, ModifierId, Mode, GateModifier, PropName)
SELECT tm.TraitType, tm.ModifierId, 'PROP_MARKER', NULL, NULL
FROM TraitModifiers tm
JOIN MPPack_MimickableTraits mt ON mt.TraitType = tm.TraitType
WHERE tm.ModifierId = 'MODFEAT_TRAIT_PROPERTY_' || tm.TraitType;

-- 7b. 一次性即时 TraitModifier（含外层 Cities Attach 一次性子修饰符，保留不回退）
INSERT OR IGNORE INTO Haikesi_Cap_Mimic_Registry
    (TraitType, ModifierId, Mode, GateModifier, PropName)
SELECT tm.TraitType, tm.ModifierId, 'ONE_SHOT', NULL, NULL
FROM TraitModifiers tm
JOIN MPPack_MimickableTraits mt ON mt.TraitType = tm.TraitType
JOIN Modifiers m ON m.ModifierId = tm.ModifierId
LEFT JOIN ModifierArguments ma ON ma.ModifierId = m.ModifierId AND ma.Name = 'ModifierId'
LEFT JOIN Modifiers cm ON cm.ModifierId = ma.Value
WHERE m.RunOnce = 1
   OR m.ModifierType IN (
        'MODIFIER_PLAYER_GRANT_YIELD',
        'MODIFIER_PLAYER_GRANT_INFLUENCE_TOKEN',
        'MODIFIER_PLAYER_ADJUST_GOVERNOR_POINTS',
        'MODIFIER_PLAYER_CITIES_ADD_POPULATION',
        'MODIFIER_PLAYER_CITIES_GRANT_UNIT_IN_CITY',
        'MODIFIER_PLAYER_GRANT_RANDOM_TECHNOLOGY',
        'MODIFIER_PLAYER_GRANT_RANDOM_CIVIC',
        'MODIFIER_PLAYER_GRANT_SPECIFIC_TECHNOLOGY',
        'MODIFIER_PLAYER_GRANT_SPECIFIC_CIVIC'
      )
   OR (m.ModifierType = 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER'
       AND cm.ModifierType IN (
            'MODIFIER_SINGLE_CITY_GRANT_UNIT_IN_CITY',
            'MODIFIER_SINGLE_CITY_GRANT_GREAT_PERSON_CLASS_IN_CITY',
            'MODIFIER_PLAYER_GRANT_YIELD'
          ));

-- 7c. Player 级伟人点数及带数值 Amount 的 Player 级属性 → 对称负值对冲
INSERT OR IGNORE INTO Haikesi_Cap_Mimic_Registry
    (TraitType, ModifierId, Mode, GateModifier, PropName)
SELECT tm.TraitType, tm.ModifierId, 'COUNTER', 'MOD_NW_HK_MCNTR_' || tm.TraitType || '_' || tm.ModifierId, NULL
FROM TraitModifiers tm
JOIN MPPack_MimickableTraits mt ON mt.TraitType = tm.TraitType
JOIN Modifiers m ON m.ModifierId = tm.ModifierId
WHERE m.ModifierType = 'MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS'
   OR (m.ModifierType = 'MODIFIER_PLAYER_ADJUST_PROPERTY'
       AND EXISTS (
            SELECT 1 FROM ModifierArguments ma
            WHERE ma.ModifierId = m.ModifierId AND ma.Name = 'Amount'
       ));

-- 7d. 其余全部持续文明/领袖 TraitModifier（含政策槽、产出、战力、相邻、折扣、尤里卡等）→ 首都地块属性门控
INSERT OR IGNORE INTO Haikesi_Cap_Mimic_Registry
    (TraitType, ModifierId, Mode, GateModifier, PropName)
SELECT
    tm.TraitType,
    tm.ModifierId,
    'CAP_GATE',
    'MOD_NW_HK_MGATE_' || tm.TraitType || '_' || tm.ModifierId,
    'NW_HK_M_' || tm.TraitType
FROM TraitModifiers tm
JOIN MPPack_MimickableTraits mt ON mt.TraitType = tm.TraitType
JOIN Modifiers m ON m.ModifierId = tm.ModifierId;

-- 生成模仿 Trait CAP_GATE Requirements / RequirementSets / Modifiers
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT DISTINCT 'REQ_' || PropName, 'REQUIREMENT_PLOT_PROPERTY_MATCHES'
FROM Haikesi_Cap_Mimic_Registry WHERE Mode = 'CAP_GATE';

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT DISTINCT 'REQ_' || PropName, 'PropertyName', PropName
FROM Haikesi_Cap_Mimic_Registry WHERE Mode = 'CAP_GATE'
UNION ALL
SELECT DISTINCT 'REQ_' || PropName, 'PropertyMinimum', '1'
FROM Haikesi_Cap_Mimic_Registry WHERE Mode = 'CAP_GATE';

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT DISTINCT 'REQSET_' || PropName, 'REQUIREMENTSET_TEST_ALL'
FROM Haikesi_Cap_Mimic_Registry WHERE Mode = 'CAP_GATE';

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT DISTINCT 'REQSET_' || PropName, 'REQ_' || PropName
FROM Haikesi_Cap_Mimic_Registry WHERE Mode = 'CAP_GATE';

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
SELECT GateModifier, 'MODIFIER_NW_HAIKESI_CAP_GATE', 'REQSET_' || PropName
FROM Haikesi_Cap_Mimic_Registry WHERE Mode = 'CAP_GATE';

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT GateModifier, 'ModifierId', ModifierId
FROM Haikesi_Cap_Mimic_Registry WHERE Mode = 'CAP_GATE';

-- 生成模仿 Trait COUNTER 负值对冲 Modifiers
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId, SubjectRequirementSetId)
SELECT r.GateModifier, m.ModifierType, m.OwnerRequirementSetId, m.SubjectRequirementSetId
FROM Haikesi_Cap_Mimic_Registry r
JOIN Modifiers m ON m.ModifierId = r.ModifierId
WHERE r.Mode = 'COUNTER';

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT r.GateModifier, ma.Name,
    CASE WHEN ma.Name = 'Amount' THEN CAST(-CAST(ma.Value AS INTEGER) AS TEXT) ELSE ma.Value END
FROM Haikesi_Cap_Mimic_Registry r
JOIN ModifierArguments ma ON ma.ModifierId = r.ModifierId
WHERE r.Mode = 'COUNTER';

DROP TABLE IF EXISTS MPPack_MimickableTraits;
DROP TABLE IF EXISTS MPPack_CapLayers;

-- ===========================================================================
-- 8. 礁石船坞(DRAWYOURSWORDRUNE) 赠船 +1 海洋移动力单体能力（供 Lua 赠船使用）
-- ===========================================================================
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
    ('ABILITY_NW_HK_DOCKYARD_SEA_MOVE', 'KIND_ABILITY');
INSERT OR IGNORE INTO TypeTags (Type, Tag) VALUES
    ('ABILITY_NW_HK_DOCKYARD_SEA_MOVE', 'CLASS_NAVAL_RANGED');
INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive, ShowFloatTextWhenEarned) VALUES
    ('ABILITY_NW_HK_DOCKYARD_SEA_MOVE', NULL, NULL, 1, 0);
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_HK_DOCKYARD_SEA_MOVE', 'MODIFIER_PLAYER_UNIT_ADJUST_SEA_MOVEMENT');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_HK_DOCKYARD_SEA_MOVE', 'Amount', '1');
INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId) VALUES
    ('ABILITY_NW_HK_DOCKYARD_SEA_MOVE', 'MODIFIER_NW_HK_DOCKYARD_SEA_MOVE');

