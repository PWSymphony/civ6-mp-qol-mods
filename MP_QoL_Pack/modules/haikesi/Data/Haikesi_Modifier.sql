
DROP TABLE IF EXISTS Haikesi_Relic_Modifiers;
CREATE TABLE Haikesi_Relic_Modifiers
(
    RelicType  TEXT NOT NULL,
    ModifierId TEXT NOT NULL,
    PRIMARY KEY (RelicType, ModifierId),
    FOREIGN KEY (RelicType) REFERENCES Haikesi_Relics (RelicType) ON DELETE CASCADE ON UPDATE CASCADE
);

-- 腐化树枝 (CORRUPTEDBRANCHRUNE): 移除地貌获得的收益 +50%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_CORRUPTEDBRANCH_HARVEST', 'MODIFIER_CITY_ADJUST_RESOURCE_HARVEST_BONUS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_CORRUPTEDBRANCH_HARVEST', 'Amount', '50');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_CORRUPTEDBRANCH_ATTACH', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_CORRUPTEDBRANCH_ATTACH', 'ModifierId', 'MODIFIER_NW_CORRUPTEDBRANCH_HARVEST');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('CORRUPTEDBRANCHRUNE', 'MODIFIER_NW_CORRUPTEDBRANCH_ATTACH');

-- 大号匕首 (BIGKNIFERUNE): 携带大将军战斗力加成 Ability 的单位再 +3 战斗力
INSERT OR IGNORE INTO Types (Type, Kind)
    VALUES ('ABILITY_NW_BIGKNIFE', 'KIND_ABILITY');
INSERT OR IGNORE INTO TypeTags (Type, Tag)
    VALUES ('ABILITY_NW_BIGKNIFE', 'CLASS_ALL_COMBAT_UNITS');

INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive)
    VALUES ('ABILITY_NW_BIGKNIFE', 'LOC_HAIKESI_RELIC_BIGKNIFERUNE_NAME', 'LOC_HAIKESI_RELIC_BIGKNIFERUNE_DESCRIPTION', 1);

INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId)
VALUES ('ABILITY_NW_BIGKNIFE', 'MODIFIER_NW_BIGKNIFE_COMBAT');
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_BIGKNIFE_COMBAT', 'MODIFIER_UNIT_ADJUST_COMBAT_STRENGTH');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_BIGKNIFE_COMBAT', 'Amount', '3');

INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text)
    VALUES ('MODIFIER_NW_BIGKNIFE_COMBAT', 'Preview', 'LOC_HAIKESI_BIGKNIFE_COMBAT_PREVIEW');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_BIGKNIFE_HAS_GENERAL_STRENGTH_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
VALUES ('NW_BIGKNIFE_HAS_GENERAL_STRENGTH_REQUIREMENTS', 'NW_BIGKNIFE_REQUIRES_HAS_GENERAL_STRENGTH');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
    VALUES ('NW_BIGKNIFE_REQUIRES_HAS_GENERAL_STRENGTH', 'REQUIREMENT_UNIT_HAS_ABILITY');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
    VALUES ('NW_BIGKNIFE_REQUIRES_HAS_GENERAL_STRENGTH', 'UnitAbilityType', 'ABILITY_GREAT_GENERAL_STRENGTH');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
VALUES ('BIGKNIFERUNE', 'MODIFIER_NW_BIGKNIFE_GRANT');
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
VALUES ('MODIFIER_NW_BIGKNIFE_GRANT', 'MODIFIER_PLAYER_UNITS_GRANT_ABILITY',
            'NW_BIGKNIFE_HAS_GENERAL_STRENGTH_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_BIGKNIFE_GRANT', 'AbilityType', 'ABILITY_NW_BIGKNIFE');

-- 代偿 (COMPENSATIONRUNE): 当前每个城市 +150 金币(一次性);这些城市金币 -3%(常驻)
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_COMPENSATION_GRANT_GOLD_PER_CITY', 'MODIFIER_PLAYER_GRANT_YIELD');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COMPENSATION_GRANT_GOLD_PER_CITY', 'Amount', '150');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COMPENSATION_GRANT_GOLD_PER_CITY', 'Scale', '1');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COMPENSATION_GRANT_GOLD_PER_CITY', 'YieldType', 'YIELD_GOLD');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce)
    VALUES ('MODIFIER_NW_COMPENSATION_GRANT_GOLD', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COMPENSATION_GRANT_GOLD', 'ModifierId', 'MODIFIER_NW_COMPENSATION_GRANT_GOLD_PER_CITY');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_COMPENSATION_GOLD_PENALTY_CITY', 'MODIFIER_SINGLE_CITY_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COMPENSATION_GOLD_PENALTY_CITY', 'Amount', '-3');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COMPENSATION_GOLD_PENALTY_CITY', 'YieldType', 'YIELD_GOLD');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce)
    VALUES ('MODIFIER_NW_COMPENSATION_GOLD_PENALTY', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COMPENSATION_GOLD_PENALTY', 'ModifierId', 'MODIFIER_NW_COMPENSATION_GOLD_PENALTY_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('COMPENSATIONRUNE', 'MODIFIER_NW_COMPENSATION_GRANT_GOLD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('COMPENSATIONRUNE', 'MODIFIER_NW_COMPENSATION_GOLD_PENALTY');

-- 回归基本功 (BACKTOBASICSRUNE): 除食物外所有产出 +6%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_BACKTOBASICS_SCIENCE',    'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_BACKTOBASICS_CULTURE',   'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_BACKTOBASICS_FAITH',     'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_BACKTOBASICS_GOLD',      'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_BACKTOBASICS_PRODUCTION','MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_BACKTOBASICS_SCIENCE',    'Amount', '6');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_BACKTOBASICS_SCIENCE',    'YieldType', 'YIELD_SCIENCE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_BACKTOBASICS_CULTURE',   'Amount', '6');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_BACKTOBASICS_CULTURE',   'YieldType', 'YIELD_CULTURE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_BACKTOBASICS_FAITH',     'Amount', '6');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_BACKTOBASICS_FAITH',     'YieldType', 'YIELD_FAITH');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_BACKTOBASICS_GOLD',      'Amount', '6');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_BACKTOBASICS_GOLD',      'YieldType', 'YIELD_GOLD');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_BACKTOBASICS_PRODUCTION','Amount', '6');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_BACKTOBASICS_PRODUCTION','YieldType', 'YIELD_PRODUCTION');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('BACKTOBASICSRUNE', 'MODIFIER_NW_BACKTOBASICS_SCIENCE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('BACKTOBASICSRUNE', 'MODIFIER_NW_BACKTOBASICS_CULTURE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('BACKTOBASICSRUNE', 'MODIFIER_NW_BACKTOBASICS_FAITH');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('BACKTOBASICSRUNE', 'MODIFIER_NW_BACKTOBASICS_GOLD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('BACKTOBASICSRUNE', 'MODIFIER_NW_BACKTOBASICS_PRODUCTION');

-- 面包三明治 (BREADSANDWICHRUNE): 所有城市 +1 宜居度
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_BREADSANDWICH_AMENITY', 'MODIFIER_PLAYER_CITIES_ADJUST_TRAIT_AMENITY');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_BREADSANDWICH_AMENITY', 'Amount', '1');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('BREADSANDWICHRUNE', 'MODIFIER_NW_BREADSANDWICH_AMENITY');

-- 小丑学院 (CLOWNCOLLEGERUNE): 学院 +2 科技、图书馆 +1 科技
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_CLOWNCOLLEGE_SCIENCE', 'MODIFIER_PLAYER_DISTRICTS_ADJUST_YIELD_CHANGE', 'DISTRICT_IS_CAMPUS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_CLOWNCOLLEGE_SCIENCE', 'Amount', '2');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_CLOWNCOLLEGE_SCIENCE', 'YieldType', 'YIELD_SCIENCE');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES ('MODIFIER_NW_CLOWNCOLLEGE_LIBRARY_SCIENCE', 'MODIFIER_PLAYER_CITIES_ADJUST_BUILDING_YIELD_CHANGE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_CLOWNCOLLEGE_LIBRARY_SCIENCE', 'Amount', '1');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_CLOWNCOLLEGE_LIBRARY_SCIENCE', 'BuildingType', 'BUILDING_LIBRARY');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_CLOWNCOLLEGE_LIBRARY_SCIENCE', 'YieldType', 'YIELD_SCIENCE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('CLOWNCOLLEGERUNE', 'MODIFIER_NW_CLOWNCOLLEGE_SCIENCE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('CLOWNCOLLEGERUNE', 'MODIFIER_NW_CLOWNCOLLEGE_LIBRARY_SCIENCE');

-- 超负荷 (COREOVERLOADRUNE): +15 清洁电力 + 工业区前置降至采矿
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_COREOVERLOAD_POWER', 'MODIFIER_PLAYER_CITIES_ADJUST_FREE_POWER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COREOVERLOAD_POWER', 'Amount', '15');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COREOVERLOAD_POWER', 'SourceType', 'FREE_POWER_SOURCE_MISC');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_COREOVERLOAD_UNLOCK_IZ', 'MODIFIER_PLAYER_ADJUST_DISTRICT_UNLOCK');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COREOVERLOAD_UNLOCK_IZ', 'DistrictType', 'DISTRICT_INDUSTRIAL_ZONE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COREOVERLOAD_UNLOCK_IZ', 'TechType', 'TECH_MINING');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('COREOVERLOADRUNE', 'MODIFIER_NW_COREOVERLOAD_POWER');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('COREOVERLOADRUNE', 'MODIFIER_NW_COREOVERLOAD_UNLOCK_IZ');

-- 真信者 (ZHENXINZHERUNE): 圣地前置科技降至制陶术，每回合 +2 信仰

-- 效果 1：圣地前置科技改为制陶术
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_ZHENXINZHE_UNLOCK_HOLY_SITE', 'MODIFIER_PLAYER_ADJUST_DISTRICT_UNLOCK');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_ZHENXINZHE_UNLOCK_HOLY_SITE', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_ZHENXINZHE_UNLOCK_HOLY_SITE', 'TechType', 'TECH_POTTERY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('ZHENXINZHERUNE', 'MODIFIER_NW_ZHENXINZHE_UNLOCK_HOLY_SITE');

-- 效果 2：每回合 +2信仰（固定值，非百分比）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_ZHENXINZHE_FAITH', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_ZHENXINZHE_FAITH', 'YieldType', 'YIELD_FAITH'),
    ('MODIFIER_NW_ZHENXINZHE_FAITH', 'Amount', '2');

-- 挂到海克斯
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('ZHENXINZHERUNE', 'MODIFIER_NW_ZHENXINZHE_FAITH');

-- 活力再生 (LIFESPRINGRUNE): 任意单位在任意领土中生命恢复 +5

-- 1. 注册 Ability
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
    ('ABILITY_NW_LIFESPRING_HEAL', 'KIND_ABILITY');

INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive, ShowFloatTextWhenEarned) VALUES
    ('ABILITY_NW_LIFESPRING_HEAL',
     'LOC_ABILITY_NW_LIFESPRING_HEAL_NAME',
     'LOC_ABILITY_NW_LIFESPRING_HEAL_DESCRIPTION',
     1, 1);

INSERT OR IGNORE INTO TypeTags (Type, Tag) VALUES
    ('ABILITY_NW_LIFESPRING_HEAL', 'CLASS_ALL_COMBAT_UNITS');

-- 2. 定义效果
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_LIFESPRING_HEAL_EVERYWHERE', 'MODIFIER_PLAYER_UNIT_ADJUST_HEAL_PER_TURN');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LIFESPRING_HEAL_EVERYWHERE', 'Type', 'ALL'),
    ('MODIFIER_NW_LIFESPRING_HEAL_EVERYWHERE', 'Amount', '5');

-- 3. 把效果挂到 Ability
INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId) VALUES
    ('ABILITY_NW_LIFESPRING_HEAL', 'MODIFIER_NW_LIFESPRING_HEAL_EVERYWHERE');

-- 4. 给海克斯选择者的所有单位授予这个 Ability
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_LIFESPRING_GRANT', 'MODIFIER_PLAYER_UNITS_GRANT_ABILITY');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LIFESPRING_GRANT', 'AbilityType', 'ABILITY_NW_LIFESPRING_HEAL');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('LIFESPRINGRUNE', 'MODIFIER_NW_LIFESPRING_GRANT');

-- 巨像的勇气 (COURAGEOFCOLOSSUSRUNE): 建造奇观 +45% 生产力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_COURAGEOFCOLOSSUS_WONDER', 'MODIFIER_PLAYER_CITIES_ADJUST_WONDER_PRODUCTION');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COURAGEOFCOLOSSUS_WONDER', 'Amount', '45');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('COURAGEOFCOLOSSUSRUNE', 'MODIFIER_NW_COURAGEOFCOLOSSUS_WONDER');

-- 利刃华尔兹 (BLADEWALTZRUNE): 进攻时+1力
INSERT OR REPLACE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_BLADEWALTZ_ATTACK', 'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH', 'NW_GLASSCANNON_ATTACK_REQUIREMENTS');
INSERT OR REPLACE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_BLADEWALTZ_ATTACK', 'Amount', '1');
INSERT OR REPLACE INTO ModifierStrings (ModifierId, Context, Text)
    VALUES ('MODIFIER_NW_BLADEWALTZ_ATTACK', 'Preview', '+{1_Amount} 利刃华尔兹进攻战斗力');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('BLADEWALTZRUNE', 'MODIFIER_NW_BLADEWALTZ_ATTACK');

-- 地狱三头犬 (CERBERUSRUNE): 所有城市各获得 3 个侦察兵
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
    VALUES ('MODIFIER_NW_CERBERUS_SCOUT', 'MODIFIER_PLAYER_CITIES_GRANT_UNIT_IN_CITY', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_CERBERUS_SCOUT', 'UnitType', 'UNIT_SCOUT');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_CERBERUS_SCOUT', 'Amount', '3');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('CERBERUSRUNE', 'MODIFIER_NW_CERBERUS_SCOUT');

-- 风驰 (EXTREMESPEEDRUNE): 非黑暗时代时军事单位 +1 移动力
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType, Inverse)
    VALUES ('NW_REQUIRES_NOT_DARK_AGE', 'REQUIREMENT_PLAYER_HAS_DARK_AGE', 1);
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_NOT_DARK_AGE_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_NOT_DARK_AGE_REQUIREMENTS', 'NW_REQUIRES_NOT_DARK_AGE');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
    VALUES ('NW_REQUIRES_UNIT_IS_COMBAT', 'REQUIREMENT_UNIT_IS_COMBAT');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_NOT_DARK_AGE_REQUIREMENTS', 'NW_REQUIRES_UNIT_IS_COMBAT');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_EXTREMESPEED_MOVEMENT', 'MODIFIER_PLAYER_UNITS_ADJUST_MOVEMENT', 'NW_NOT_DARK_AGE_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_EXTREMESPEED_MOVEMENT', 'Amount', '1');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('EXTREMESPEEDRUNE', 'MODIFIER_NW_EXTREMESPEED_MOVEMENT');

-- 蛋白粉奶昔 (PROTEINSHAKERUNE): 所有单位获得的经验值 +100%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_PROTEINSHAKE_XP', 'MODIFIER_PLAYER_UNITS_ADJUST_UNIT_EXPERIENCE_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_PROTEINSHAKE_XP', 'Amount', '100');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('PROTEINSHAKERUNE', 'MODIFIER_NW_PROTEINSHAKE_XP');

-- 玻璃大炮 (GLASSCANNONRUNE): 攻击时 +5 战斗力,防御时 - 5战斗力
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType, Inverse)
    VALUES ('NW_GLASSCANNON_REQUIRES_IS_ATTACKING', 'REQUIREMENT_PLAYER_IS_ATTACKING', 0);
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_GLASSCANNON_ATTACK_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_GLASSCANNON_ATTACK_REQUIREMENTS', 'NW_GLASSCANNON_REQUIRES_IS_ATTACKING');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType, Inverse)
    VALUES ('NW_GLASSCANNON_REQUIRES_IS_DEFENDING', 'REQUIREMENT_PLAYER_IS_ATTACKING', 1);
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_GLASSCANNON_DEFEND_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_GLASSCANNON_DEFEND_REQUIREMENTS', 'NW_GLASSCANNON_REQUIRES_IS_DEFENDING');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_GLASSCANNON_ATTACK', 'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH', 'NW_GLASSCANNON_ATTACK_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_GLASSCANNON_ATTACK', 'Amount', '5');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text)
VALUES ('MODIFIER_NW_GLASSCANNON_ATTACK', 'Preview', '+{1_Amount} 进攻战斗力增益');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_GLASSCANNON_DEFEND', 'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH', 'NW_GLASSCANNON_DEFEND_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_GLASSCANNON_DEFEND', 'Amount', '-5');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text)
VALUES ('MODIFIER_NW_GLASSCANNON_DEFEND', 'Preview', '{1_Amount} 防御战斗力减益');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('GLASSCANNONRUNE', 'MODIFIER_NW_GLASSCANNON_ATTACK');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('GLASSCANNONRUNE', 'MODIFIER_NW_GLASSCANNON_DEFEND');

-- 连拨击锤 (FANTHEHAMMERRUNE): 远程单位每回合 +1 次攻击(攻击时 -5 战斗力)
INSERT OR IGNORE INTO Types (Type, Kind)
    VALUES ('ABILITY_NW_FANTHEHAMMER', 'KIND_ABILITY');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
    VALUES ('ABILITY_NW_FANTHEHAMMER', 'CLASS_RANGED');

INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive)
    VALUES ('ABILITY_NW_FANTHEHAMMER', 'LOC_HAIKESI_RELIC_FANTHEHAMMERRUNE_NAME', 'LOC_HAIKESI_RELIC_FANTHEHAMMERRUNE_DESCRIPTION', 1);

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_FANTHEHAMMER_NUM_ATTACKS', 'MODIFIER_UNIT_ADJUST_NUM_ATTACKS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_FANTHEHAMMER_NUM_ATTACKS', 'Amount', '1');

INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId)
    VALUES ('ABILITY_NW_FANTHEHAMMER', 'MODIFIER_NW_FANTHEHAMMER_NUM_ATTACKS');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_FANTHEHAMMER_ATTACK_PENALTY', 'MODIFIER_UNIT_ADJUST_COMBAT_STRENGTH', 'NW_GLASSCANNON_ATTACK_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_FANTHEHAMMER_ATTACK_PENALTY', 'Amount', '-5');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text)
    VALUES ('MODIFIER_NW_FANTHEHAMMER_ATTACK_PENALTY', 'Preview', '{1_Amount} 连拨击锤攻击战斗力减益');
INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId)
    VALUES ('ABILITY_NW_FANTHEHAMMER', 'MODIFIER_NW_FANTHEHAMMER_ATTACK_PENALTY');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_FANTHEHAMMER_GRANT', 'MODIFIER_PLAYER_UNITS_GRANT_ABILITY');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_FANTHEHAMMER_GRANT', 'AbilityType', 'ABILITY_NW_FANTHEHAMMER');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('FANTHEHAMMERRUNE', 'MODIFIER_NW_FANTHEHAMMER_GRANT');

-- 金铲铲 (GOLDENSPATULARUNE): 建造者 +1 移动力、+1 使用次数
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_GOLDENSPATULA_MOVEMENT', 'MODIFIER_PLAYER_UNITS_ADJUST_MOVEMENT', 'UNIT_IS_BUILDER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_GOLDENSPATULA_MOVEMENT', 'Amount', '1');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_GOLDENSPATULA_CHARGES', 'MODIFIER_PLAYER_UNITS_ADJUST_BUILDER_CHARGES', 'UNIT_IS_BUILDER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_GOLDENSPATULA_CHARGES', 'Amount', '1');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('GOLDENSPATULARUNE', 'MODIFIER_NW_GOLDENSPATULA_MOVEMENT');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('GOLDENSPATULARUNE', 'MODIFIER_NW_GOLDENSPATULA_CHARGES');

-- 米凯尔的祝福 (MIKAELSBLESSINGRUNE): 圣地信仰值相邻加成提供两遍信仰值
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_MIKAELS_FAITH', 'MODIFIER_NW_PLAYER_DISTRICTS_ADJUST_YIELD_BASED_ON_ADJACENCY_BONUS', 'DISTRICT_IS_HOLY_SITE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_MIKAELS_FAITH', 'YieldTypeToMirror', 'YIELD_FAITH');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_MIKAELS_FAITH', 'YieldTypeToGrant', 'YIELD_FAITH');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('MIKAELSBLESSINGRUNE', 'MODIFIER_NW_MIKAELS_FAITH');

-- ============================================
-- 然神の祝福 (RANSHENZHUFURUNE): 学院科技值相邻加成提供两遍科技值
-- 参考：米凯尔的祝福 (MIKAELSBLESSINGRUNE)
-- ============================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_BLESSING_SCIENCE', 'MODIFIER_NW_PLAYER_DISTRICTS_ADJUST_YIELD_BASED_ON_ADJACENCY_BONUS', 'DISTRICT_IS_CAMPUS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_RANSHEN_BLESSING_SCIENCE', 'YieldTypeToMirror', 'YIELD_SCIENCE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_RANSHEN_BLESSING_SCIENCE', 'YieldTypeToGrant', 'YIELD_SCIENCE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('RANSHENZHUFURUNE', 'MODIFIER_NW_RANSHEN_BLESSING_SCIENCE');

-- 面包和果酱 (MIANBAOHEGUOJIANG): 第一个特色区域 +30% 生产力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_HOLYSITE_BOOST_CITY', 'MODIFIER_SINGLE_CITY_ADJUST_DISTRICT_PRODUCTION_MODIFIER', 'CITY_HAS_0_SPECIALTY_DISTRICTS_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_HOLYSITE_BOOST_CITY', 'Amount', '30');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_HOLYSITE_BOOST', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_HOLYSITE_BOOST', 'ModifierId', 'MODIFIER_NW_HOLYSITE_BOOST_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('MIANBAOHEGUOJIANG', 'MODIFIER_NW_HOLYSITE_BOOST');

-- 面包和奶酪 (MIANBAOHENAILAO): 第一个特色区域 +30% 生产力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_CAMPUS_BOOST_CITY', 'MODIFIER_SINGLE_CITY_ADJUST_DISTRICT_PRODUCTION_MODIFIER', 'CITY_HAS_0_SPECIALTY_DISTRICTS_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_CAMPUS_BOOST_CITY', 'Amount', '30');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_CAMPUS_BOOST', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_CAMPUS_BOOST', 'ModifierId', 'MODIFIER_NW_CAMPUS_BOOST_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('MIANBAOHENAILAO', 'MODIFIER_NW_CAMPUS_BOOST');

-- 甲鱼黑科技 (JIAYUHEIKEJI): 所有城市 +5% 科技
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_JIAYU_SCIENCE', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_JIAYU_SCIENCE', 'Amount', '5');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_JIAYU_SCIENCE', 'YieldType', 'YIELD_SCIENCE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('JIAYUHEIKEJI', 'MODIFIER_NW_JIAYU_SCIENCE');

-- 甲鱼文化 (JIAYUWENHUA): 所有城市 +5% 文化
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_JIAYU_CULTURE', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_JIAYU_CULTURE', 'Amount', '5');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_JIAYU_CULTURE', 'YieldType', 'YIELD_CULTURE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('JIAYUWENHUA', 'MODIFIER_NW_JIAYU_CULTURE');

-- Thunderman之力 (LEIYESHENGCHANLI): 所有城市 +5% 生产力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_LEIYE_PRODUCTION', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LEIYE_PRODUCTION', 'Amount', '5');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LEIYE_PRODUCTION', 'YieldType', 'YIELD_PRODUCTION');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('LEIYESHENGCHANLI', 'MODIFIER_NW_LEIYE_PRODUCTION');

-- ============================================
-- ============================================
-- 暗影疾奔 (ANYINGJIBEN): 侦察系单位 +1 移动力
-- ============================================

-- 1. 侦察系条件（保留）
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
    VALUES ('NW_REQUIRES_UNIT_IS_RECON', 'REQUIREMENT_UNIT_PROMOTION_CLASS_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
    VALUES ('NW_REQUIRES_UNIT_IS_RECON', 'UnitPromotionClass', 'PROMOTION_CLASS_RECON');
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_UNIT_IS_RECON', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_UNIT_IS_RECON', 'NW_REQUIRES_UNIT_IS_RECON');

-- 2. 移动 modifier 直接带需求集（不再挂 Ability）
INSERT OR REPLACE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_ANYING_SCOUT_MOVEMENT', 'MODIFIER_PLAYER_UNITS_ADJUST_MOVEMENT', 'NW_UNIT_IS_RECON');
INSERT OR REPLACE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ANYING_SCOUT_MOVEMENT', 'Amount', '1');

-- 3. 直接绑定到遗物
INSERT OR IGNORE INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('ANYINGJIBEN', 'MODIFIER_NW_ANYING_SCOUT_MOVEMENT');
-- ============================================
-- 保狗战术 (BAOGOUZHANSHU): 侦察系兵种防御/被攻击时 +5 战斗力
-- ============================================

-- 1. 单位类别条件：侦察系（覆盖整条升级链）
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
    VALUES ('NW_REQUIRES_UNIT_IS_RECON', 'REQUIREMENT_UNIT_PROMOTION_CLASS_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
    VALUES ('NW_REQUIRES_UNIT_IS_RECON', 'UnitPromotionClass', 'PROMOTION_CLASS_RECON');
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_UNIT_IS_RECON', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_UNIT_IS_RECON', 'NW_REQUIRES_UNIT_IS_RECON');

-- 2. 组合条件：侦察系 + 防御中
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_RECON_DEFEND_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_RECON_DEFEND_REQUIREMENTS', 'NW_REQUIRES_UNIT_IS_RECON');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_RECON_DEFEND_REQUIREMENTS', 'NW_GLASSCANNON_REQUIRES_IS_DEFENDING');

-- 3. 效果本体：防御时 +10 战斗力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RECON_DEFEND_COMBAT', 'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH', 'NW_RECON_DEFEND_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_RECON_DEFEND_COMBAT', 'Amount', '5');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text)
    VALUES ('MODIFIER_NW_RECON_DEFEND_COMBAT', 'Preview', '+{1_Amount} 防御战斗力增益');

-- 4. 绑定到遗物
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('BAOGOUZHANSHU', 'MODIFIER_NW_RECON_DEFEND_COMBAT');

-- 小赌怡情（赢）: +350 金币（固定值，不随游戏速度缩放）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce)
    VALUES ('MODIFIER_NW_XIAODU_GAIN', 'MODIFIER_PLAYER_GRANT_YIELD', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XIAODU_GAIN', 'Amount', '350');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XIAODU_GAIN', 'Scale', '0');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XIAODU_GAIN', 'YieldType', 'YIELD_GOLD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('XIAODUYIQING_YING', 'MODIFIER_NW_XIAODU_GAIN');

-- 小赌怡情（输）: -200 金币（固定值，不随游戏速度缩放）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce)
    VALUES ('MODIFIER_NW_XIAODU_LOSE', 'MODIFIER_PLAYER_GRANT_YIELD', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XIAODU_LOSE', 'Amount', '-200');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XIAODU_LOSE', 'Scale', '0');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XIAODU_LOSE', 'YieldType', 'YIELD_GOLD');
INSERT OR IGNORE INTO Modifiers
    (ModifierId, ModifierType, RunOnce, Permanent, NewOnly, SubjectStackLimit)
    VALUES ('MODIFIER_NW_XIAODU_LOSE_GRANT_BUILDER_CITY',
            'MODIFIER_SINGLE_CITY_GRANT_UNIT_IN_CITY', 1, 1, 0, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XIAODU_LOSE_GRANT_BUILDER_CITY', 'UnitType', 'UNIT_BUILDER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XIAODU_LOSE_GRANT_BUILDER_CITY', 'Amount', '1');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XIAODU_LOSE_GRANT_BUILDER_CITY', 'AllowUniqueOverride', 'false');
INSERT OR IGNORE INTO Modifiers
    (ModifierId, ModifierType, SubjectRequirementSetId, SubjectStackLimit)
    VALUES ('MODIFIER_NW_XIAODU_LOSE_GRANT_BUILDER',
            'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER',
            'NW_CITY_HAS_BUILDING_PALACE', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XIAODU_LOSE_GRANT_BUILDER', 'ModifierId',
            'MODIFIER_NW_XIAODU_LOSE_GRANT_BUILDER_CITY');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('XIAODUYIQING_SHU', 'MODIFIER_NW_XIAODU_LOSE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('XIAODUYIQING_SHU', 'MODIFIER_NW_XIAODU_LOSE_GRANT_BUILDER');


-- ============================================
-- 梭哈吧！朋友！（赢）(SUOHA_YING): +650 金币（固定值）
-- ============================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce)
    VALUES ('MODIFIER_NW_SUOHA_GAIN', 'MODIFIER_PLAYER_GRANT_YIELD', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUOHA_GAIN', 'Amount', '650');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUOHA_GAIN', 'Scale', '0');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUOHA_GAIN', 'YieldType', 'YIELD_GOLD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('SUOHA_YING', 'MODIFIER_NW_SUOHA_GAIN');

-- ============================================
-- 梭哈吧！朋友！（输）(SUOHA_SHU): -400 金币（固定值）
-- ============================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce)
    VALUES ('MODIFIER_NW_SUOHA_LOSE', 'MODIFIER_PLAYER_GRANT_YIELD', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUOHA_LOSE', 'Amount', '-400');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUOHA_LOSE', 'Scale', '0');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUOHA_LOSE', 'YieldType', 'YIELD_GOLD');

-- 首都获得 2 个建造者
INSERT OR IGNORE INTO Modifiers
    (ModifierId, ModifierType, RunOnce, Permanent, NewOnly, SubjectStackLimit)
    VALUES ('MODIFIER_NW_SUOHA_LOSE_GRANT_BUILDER_CITY',
            'MODIFIER_SINGLE_CITY_GRANT_UNIT_IN_CITY', 1, 1, 0, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUOHA_LOSE_GRANT_BUILDER_CITY', 'UnitType', 'UNIT_BUILDER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUOHA_LOSE_GRANT_BUILDER_CITY', 'Amount', '2');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUOHA_LOSE_GRANT_BUILDER_CITY', 'AllowUniqueOverride', 'false');

INSERT OR IGNORE INTO Modifiers
    (ModifierId, ModifierType, SubjectRequirementSetId, SubjectStackLimit)
    VALUES ('MODIFIER_NW_SUOHA_LOSE_GRANT_BUILDER',
            'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER',
            'NW_CITY_HAS_BUILDING_PALACE', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUOHA_LOSE_GRANT_BUILDER', 'ModifierId',
            'MODIFIER_NW_SUOHA_LOSE_GRANT_BUILDER_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('SUOHA_SHU', 'MODIFIER_NW_SUOHA_LOSE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('SUOHA_SHU', 'MODIFIER_NW_SUOHA_LOSE_GRANT_BUILDER');

-- ============================================
-- 会心防御 (HUIXINFANGYU): 所有单位防御时 +3 战斗力
-- ============================================

-- 效果本体：防御时 +3 战斗力（复用玻璃大炮的防御条件）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_HUIXIN_DEFEND_COMBAT', 'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH', 'NW_GLASSCANNON_DEFEND_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_HUIXIN_DEFEND_COMBAT', 'Amount', '3');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text)
    VALUES ('MODIFIER_NW_HUIXIN_DEFEND_COMBAT', 'Preview', '+{1_Amount} 防御战斗力增益');

-- 绑定到遗物
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('HUIXINFANGYU', 'MODIFIER_NW_HUIXIN_DEFEND_COMBAT');

-- ============================================
-- 亮出你的剑 (LIANGCHUNIDEJIAN): 弓箭手类远程单位
-- 射程 -1，攻击时 +7 战斗力，防御时 +10 战斗力
-- ============================================

-- 1. 单位类型条件：远程单位
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
    VALUES ('NW_REQUIRES_UNIT_IS_RANGED', 'REQUIREMENT_UNIT_PROMOTION_CLASS_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
    VALUES ('NW_REQUIRES_UNIT_IS_RANGED', 'UnitPromotionClass', 'PROMOTION_CLASS_RANGED');
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_UNIT_IS_RANGED', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_UNIT_IS_RANGED', 'NW_REQUIRES_UNIT_IS_RANGED');

-- 2. 组合条件：远程单位 + 攻击中
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_RANGED_ATTACK_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_RANGED_ATTACK_REQUIREMENTS', 'NW_REQUIRES_UNIT_IS_RANGED');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_RANGED_ATTACK_REQUIREMENTS', 'NW_GLASSCANNON_REQUIRES_IS_ATTACKING');

-- 3. 组合条件：远程单位 + 防御中
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_RANGED_DEFEND_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_RANGED_DEFEND_REQUIREMENTS', 'NW_REQUIRES_UNIT_IS_RANGED');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_RANGED_DEFEND_REQUIREMENTS', 'NW_GLASSCANNON_REQUIRES_IS_DEFENDING');

-- 4. 射程 -1
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_LIANGJIAN_RANGE', 'MODIFIER_PLAYER_UNITS_ADJUST_ATTACK_RANGE', 'NW_UNIT_IS_RANGED');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_LIANGJIAN_RANGE', 'Amount', '-1');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text)
    VALUES ('MODIFIER_NW_LIANGJIAN_RANGE', 'Preview', '{1_Amount} 射程减益');

-- 5. 攻击时 +7（改成 PLAYER_UNITS 复数）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_LIANGJIAN_ATTACK', 'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH', 'NW_RANGED_ATTACK_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_LIANGJIAN_ATTACK', 'Amount', '7');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text)
    VALUES ('MODIFIER_NW_LIANGJIAN_ATTACK', 'Preview', '+{1_Amount} 进攻战斗力增益');

-- 6. 防御时 +10（改成 PLAYER_UNITS 复数）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_LIANGJIAN_DEFEND', 'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH', 'NW_RANGED_DEFEND_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_LIANGJIAN_DEFEND', 'Amount', '10');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text)
    VALUES ('MODIFIER_NW_LIANGJIAN_DEFEND', 'Preview', '+{1_Amount} 防御战斗力增益');

-- 7. 移动力 +1
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_LIANGJIAN_MOVEMENT', 'MODIFIER_PLAYER_UNITS_ADJUST_MOVEMENT', 'NW_UNIT_IS_RANGED');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_LIANGJIAN_MOVEMENT', 'Amount', '1');

-- 1. 注册 Ability
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
    ('ABILITY_NW_LIANGJIAN_HEAL', 'KIND_ABILITY');
INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive, ShowFloatTextWhenEarned) VALUES
    ('ABILITY_NW_LIANGJIAN_HEAL',
     'LOC_ABILITY_NW_LIANGJIAN_HEAL_NAME',
     'LOC_ABILITY_NW_LIANGJIAN_HEAL_DESCRIPTION',
     1, 1);
INSERT OR IGNORE INTO TypeTags (Type, Tag) VALUES
    ('ABILITY_NW_LIANGJIAN_HEAL', 'CLASS_RANGED');

-- 2. 定义效果
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_LIANGJIAN_HEAL_EVERYWHERE', 'MODIFIER_PLAYER_UNIT_ADJUST_HEAL_PER_TURN');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LIANGJIAN_HEAL_EVERYWHERE', 'Type', 'ALL'),
    ('MODIFIER_NW_LIANGJIAN_HEAL_EVERYWHERE', 'Amount', '5');

-- 3. 挂到 Ability
INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId) VALUES
    ('ABILITY_NW_LIANGJIAN_HEAL', 'MODIFIER_NW_LIANGJIAN_HEAL_EVERYWHERE');

-- 4. 给远程单位授予 Ability（用你的 NW_UNIT_IS_RANGED 需求集）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_LIANGJIAN_HEAL_GRANT', 'MODIFIER_PLAYER_UNITS_GRANT_ABILITY', 'NW_UNIT_IS_RANGED');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LIANGJIAN_HEAL_GRANT', 'AbilityType', 'ABILITY_NW_LIANGJIAN_HEAL');

-- 5. 绑定到亮剑
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
VALUES ('LIANGCHUNIDEJIAN', 'MODIFIER_NW_LIANGJIAN_HEAL_GRANT');

-- 7. 绑定到遗物
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('LIANGCHUNIDEJIAN', 'MODIFIER_NW_LIANGJIAN_RANGE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('LIANGCHUNIDEJIAN', 'MODIFIER_NW_LIANGJIAN_ATTACK');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('LIANGCHUNIDEJIAN', 'MODIFIER_NW_LIANGJIAN_DEFEND');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('LIANGCHUNIDEJIAN', 'MODIFIER_NW_LIANGJIAN_MOVEMENT');

-- ===========================================================================
-- 玩家海克斯·赠建筑类（当前城市 + 后续新城永久获得）
-- 参考创世纪 (GENESISRUNE) 的赠建筑写法
-- 依赖市中心附属建筑：BUILDING_FAIR / BUILDING_TRIUMPHAL_ARCH /
--   BUILDING_KAREZ / BUILDING_OFFICIAL_RUN_HANDCRAFT /
--   BUILDING_MONUMENT / BUILDING_WATER_MILL
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 集市搭建 (NW_ECHO_FAIR): 现在及之后的城市永久获得集市
-- ---------------------------------------------------------------------------
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
    VALUES ('MODIFIER_NW_ECHO_FAIR_CITY', 'MODIFIER_SINGLE_CITY_GRANT_BUILDING_IN_CITY', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ECHO_FAIR_CITY', 'BuildingType', 'BUILDING_FAIR');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_ECHO_FAIR', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ECHO_FAIR', 'ModifierId', 'MODIFIER_NW_ECHO_FAIR_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('NW_ECHO_FAIR', 'MODIFIER_NW_ECHO_FAIR');

-- ---------------------------------------------------------------------------
-- 凯旋广场 (NW_ECHO_TRIUMPHAL_ARCH): 现在及之后的城市永久获得凯旋门
-- ---------------------------------------------------------------------------
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
    VALUES ('MODIFIER_NW_ECHO_TRIUMPHAL_ARCH_CITY', 'MODIFIER_SINGLE_CITY_GRANT_BUILDING_IN_CITY', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ECHO_TRIUMPHAL_ARCH_CITY', 'BuildingType', 'BUILDING_TRIUMPHAL_ARCH');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_ECHO_TRIUMPHAL_ARCH', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ECHO_TRIUMPHAL_ARCH', 'ModifierId', 'MODIFIER_NW_ECHO_TRIUMPHAL_ARCH_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('NW_ECHO_TRIUMPHAL_ARCH', 'MODIFIER_NW_ECHO_TRIUMPHAL_ARCH');

-- ---------------------------------------------------------------------------
-- 背井离乡 (NW_ECHO_KAREZ): 现在及之后的城市永久获得坎儿井
-- ---------------------------------------------------------------------------
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
    VALUES ('MODIFIER_NW_ECHO_KAREZ_CITY', 'MODIFIER_SINGLE_CITY_GRANT_BUILDING_IN_CITY', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ECHO_KAREZ_CITY', 'BuildingType', 'BUILDING_KAREZ');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_ECHO_KAREZ', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ECHO_KAREZ', 'ModifierId', 'MODIFIER_NW_ECHO_KAREZ_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('NW_ECHO_KAREZ', 'MODIFIER_NW_ECHO_KAREZ');

-- ---------------------------------------------------------------------------
-- 千工万匠 (NW_ECHO_HANDCRAFT): 现在及之后的城市永久获得工官
-- ---------------------------------------------------------------------------
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
    VALUES ('MODIFIER_NW_ECHO_HANDCRAFT_CITY', 'MODIFIER_SINGLE_CITY_GRANT_BUILDING_IN_CITY', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ECHO_HANDCRAFT_CITY', 'BuildingType', 'BUILDING_OFFICIAL_RUN_HANDCRAFT');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_ECHO_HANDCRAFT', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ECHO_HANDCRAFT', 'ModifierId', 'MODIFIER_NW_ECHO_HANDCRAFT_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('NW_ECHO_HANDCRAFT', 'MODIFIER_NW_ECHO_HANDCRAFT');

-- ---------------------------------------------------------------------------
-- 纪念碑 (NW_ECHO_MONUMENT): 现在及之后的城市永久获得纪念碑
-- ---------------------------------------------------------------------------
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
    VALUES ('MODIFIER_NW_ECHO_MONUMENT_CITY', 'MODIFIER_SINGLE_CITY_GRANT_BUILDING_IN_CITY', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ECHO_MONUMENT_CITY', 'BuildingType', 'BUILDING_MONUMENT');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_ECHO_MONUMENT', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ECHO_MONUMENT', 'ModifierId', 'MODIFIER_NW_ECHO_MONUMENT_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('NW_ECHO_MONUMENT', 'MODIFIER_NW_ECHO_MONUMENT');

-- ---------------------------------------------------------------------------
-- 水磨 (NW_ECHO_WATER_MILL): 现在及之后的城市永久获得水磨
-- ---------------------------------------------------------------------------
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
    VALUES ('MODIFIER_NW_ECHO_WATER_MILL_CITY', 'MODIFIER_SINGLE_CITY_GRANT_BUILDING_IN_CITY', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ECHO_WATER_MILL_CITY', 'BuildingType', 'BUILDING_WATER_MILL');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_ECHO_WATER_MILL', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ECHO_WATER_MILL', 'ModifierId', 'MODIFIER_NW_ECHO_WATER_MILL_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('NW_ECHO_WATER_MILL', 'MODIFIER_NW_ECHO_WATER_MILL');

-- ============================================
-- 猎魂 (HUNHUNRUNE): 击杀敌军获其战斗力 100% 文化
-- ============================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_HUNHUN_KILL_CULTURE', 'MODIFIER_PLAYER_UNITS_ADJUST_POST_COMBAT_YIELD');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_HUNHUN_KILL_CULTURE', 'PercentDefeatedStrength', '100');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_HUNHUN_KILL_CULTURE', 'YieldType', 'YIELD_CULTURE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('HUNHUNRUNE', 'MODIFIER_NW_HUNHUN_KILL_CULTURE');

-- ============================================
-- 猎首 (HUNSHOURUNE): 击杀敌军获其战斗力 100% 科技
-- ============================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_HUNSHOU_KILL_SCIENCE', 'MODIFIER_PLAYER_UNITS_ADJUST_POST_COMBAT_YIELD');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_HUNSHOU_KILL_SCIENCE', 'PercentDefeatedStrength', '100');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_HUNSHOU_KILL_SCIENCE', 'YieldType', 'YIELD_SCIENCE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('HUNSHOURUNE', 'MODIFIER_NW_HUNSHOU_KILL_SCIENCE');

-- ============================================
-- 榨金 (ZHAGJINRUNE): 击杀敌军获其战斗力 100% 金币
-- 猎魂/猎首同款范式，收益率 200%
-- ============================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_ZHAGJIN_KILL_GOLD', 'MODIFIER_PLAYER_UNITS_ADJUST_POST_COMBAT_YIELD');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ZHAGJIN_KILL_GOLD', 'PercentDefeatedStrength', '100');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ZHAGJIN_KILL_GOLD', 'YieldType', 'YIELD_GOLD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('ZHAGJINRUNE', 'MODIFIER_NW_ZHAGJIN_KILL_GOLD');

-- ============================================
-- 灵巧 (YINGYANLIANJI): 侦察系单位每回合 +1 次攻击
-- 标准三层结构：Ability → UnitAbilityModifiers → MODIFIER_PLAYER_UNITS_GRANT_ABILITY
-- ============================================

-- 1. 注册 Ability
INSERT OR IGNORE INTO Types (Type, Kind)
    VALUES ('ABILITY_NW_YINGYAN_EXTRA_ATTACK', 'KIND_ABILITY');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
    VALUES ('ABILITY_NW_YINGYAN_EXTRA_ATTACK', 'CLASS_ALL_COMBAT_UNITS');

INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive)
    VALUES ('ABILITY_NW_YINGYAN_EXTRA_ATTACK',
            'LOC_HAIKESI_RELIC_YINGYANLIANJI_NAME',
            'LOC_HAIKESI_RELIC_YINGYANLIANJI_DESCRIPTION',
            1);

-- 2. 效果本体：+1 攻击次数，挂到 Ability 上
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_YINGYAN_EXTRA_ATTACK', 'MODIFIER_UNIT_ADJUST_NUM_ATTACKS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_YINGYAN_EXTRA_ATTACK', 'Amount', '1');

INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId)
    VALUES ('ABILITY_NW_YINGYAN_EXTRA_ATTACK', 'MODIFIER_NW_YINGYAN_EXTRA_ATTACK');

-- 3. 授予 Ability：只给侦察系单位
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_YINGYAN_GRANT', 'MODIFIER_PLAYER_UNITS_GRANT_ABILITY', 'NW_UNIT_IS_RECON');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_YINGYAN_GRANT', 'AbilityType', 'ABILITY_NW_YINGYAN_EXTRA_ATTACK');

-- 4. 绑定到遗物
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('YINGYANLIANJI', 'MODIFIER_NW_YINGYAN_GRANT');

-- 达弗的陈酿 (DUFFSVINTAGERUNE): 商业中心/市场/银行依次 +1/+2/+3 金币
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_DUFFS_GOLD', 'MODIFIER_PLAYER_DISTRICTS_ADJUST_YIELD_CHANGE', 'DISTRICT_IS_COMMERCIAL_HUB');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_DUFFS_GOLD', 'Amount', '1');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_DUFFS_GOLD', 'YieldType', 'YIELD_GOLD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('DUFFSVINTAGERUNE', 'MODIFIER_NW_DUFFS_GOLD');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_DUFFS_MARKET_GOLD', 'MODIFIER_PLAYER_CITIES_ADJUST_BUILDING_YIELD_CHANGE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_DUFFS_MARKET_GOLD', 'Amount', '2');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_DUFFS_MARKET_GOLD', 'BuildingType', 'BUILDING_MARKET');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_DUFFS_MARKET_GOLD', 'YieldType', 'YIELD_GOLD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('DUFFSVINTAGERUNE', 'MODIFIER_NW_DUFFS_MARKET_GOLD');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_DUFFS_BANK_GOLD', 'MODIFIER_PLAYER_CITIES_ADJUST_BUILDING_YIELD_CHANGE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_DUFFS_BANK_GOLD', 'Amount', '3');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_DUFFS_BANK_GOLD', 'BuildingType', 'BUILDING_BANK');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_DUFFS_BANK_GOLD', 'YieldType', 'YIELD_GOLD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('DUFFSVINTAGERUNE', 'MODIFIER_NW_DUFFS_BANK_GOLD');

-- 圣域 (SANCTUARYRUNE): 圣地从相邻的所有地形单元格获得 +1 信仰
-- 覆盖：草原/平原/沙漠/冻土/雪地 及其丘陵，山脉，海岸，海洋

-- ===== 草原 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SANCTUARY_GRASS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_GRASS', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_GRASS', 'TerrainType',  'TERRAIN_GRASS'),
    ('MODIFIER_NW_SANCTUARY_GRASS', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_GRASS', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_GRASS', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 草原丘陵 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SANCTUARY_GRASS_HILLS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_GRASS_HILLS', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_GRASS_HILLS', 'TerrainType',  'TERRAIN_GRASS_HILLS'),
    ('MODIFIER_NW_SANCTUARY_GRASS_HILLS', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_GRASS_HILLS', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_GRASS_HILLS', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 平原 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SANCTUARY_PLAINS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_PLAINS', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_PLAINS', 'TerrainType',  'TERRAIN_PLAINS'),
    ('MODIFIER_NW_SANCTUARY_PLAINS', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_PLAINS', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_PLAINS', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 平原丘陵 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SANCTUARY_PLAINS_HILLS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_PLAINS_HILLS', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_PLAINS_HILLS', 'TerrainType',  'TERRAIN_PLAINS_HILLS'),
    ('MODIFIER_NW_SANCTUARY_PLAINS_HILLS', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_PLAINS_HILLS', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_PLAINS_HILLS', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 沙漠 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SANCTUARY_DESERT', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_DESERT', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_DESERT', 'TerrainType',  'TERRAIN_DESERT'),
    ('MODIFIER_NW_SANCTUARY_DESERT', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_DESERT', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_DESERT', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 沙漠丘陵 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SANCTUARY_DESERT_HILLS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_DESERT_HILLS', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_DESERT_HILLS', 'TerrainType',  'TERRAIN_DESERT_HILLS'),
    ('MODIFIER_NW_SANCTUARY_DESERT_HILLS', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_DESERT_HILLS', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_DESERT_HILLS', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 冻土 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SANCTUARY_TUNDRA', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_TUNDRA', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA', 'TerrainType',  'TERRAIN_TUNDRA'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 冻土丘陵 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SANCTUARY_TUNDRA_HILLS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_TUNDRA_HILLS', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA_HILLS', 'TerrainType',  'TERRAIN_TUNDRA_HILLS'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA_HILLS', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA_HILLS', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA_HILLS', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 雪地 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SANCTUARY_SNOW', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_SNOW', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_SNOW', 'TerrainType',  'TERRAIN_SNOW'),
    ('MODIFIER_NW_SANCTUARY_SNOW', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_SNOW', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_SNOW', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 雪地丘陵 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SANCTUARY_SNOW_HILLS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_SNOW_HILLS', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_SNOW_HILLS', 'TerrainType',  'TERRAIN_SNOW_HILLS'),
    ('MODIFIER_NW_SANCTUARY_SNOW_HILLS', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_SNOW_HILLS', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_SNOW_HILLS', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 海洋 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SANCTUARY_OCEAN', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_OCEAN', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_OCEAN', 'TerrainType',  'TERRAIN_OCEAN'),
    ('MODIFIER_NW_SANCTUARY_OCEAN', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_OCEAN', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_OCEAN', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 海岸 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SANCTUARY_COAST', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_COAST', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_COAST', 'TerrainType',  'TERRAIN_COAST'),
    ('MODIFIER_NW_SANCTUARY_COAST', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_COAST', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_COAST', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 5 种山脉地形 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_SANCTUARY_GRASS_MOUNTAIN',  'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL),
    ('MODIFIER_NW_SANCTUARY_PLAINS_MOUNTAIN', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL),
    ('MODIFIER_NW_SANCTUARY_DESERT_MOUNTAIN', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL),
    ('MODIFIER_NW_SANCTUARY_TUNDRA_MOUNTAIN', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL),
    ('MODIFIER_NW_SANCTUARY_SNOW_MOUNTAIN',   'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SANCTUARY_GRASS_MOUNTAIN',  'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_GRASS_MOUNTAIN',  'TerrainType',  'TERRAIN_GRASS_MOUNTAIN'),
    ('MODIFIER_NW_SANCTUARY_GRASS_MOUNTAIN',  'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_GRASS_MOUNTAIN',  'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_GRASS_MOUNTAIN',  'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT'),
    ('MODIFIER_NW_SANCTUARY_PLAINS_MOUNTAIN', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_PLAINS_MOUNTAIN', 'TerrainType',  'TERRAIN_PLAINS_MOUNTAIN'),
    ('MODIFIER_NW_SANCTUARY_PLAINS_MOUNTAIN', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_PLAINS_MOUNTAIN', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_PLAINS_MOUNTAIN', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT'),
    ('MODIFIER_NW_SANCTUARY_DESERT_MOUNTAIN', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_DESERT_MOUNTAIN', 'TerrainType',  'TERRAIN_DESERT_MOUNTAIN'),
    ('MODIFIER_NW_SANCTUARY_DESERT_MOUNTAIN', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_DESERT_MOUNTAIN', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_DESERT_MOUNTAIN', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA_MOUNTAIN', 'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA_MOUNTAIN', 'TerrainType',  'TERRAIN_TUNDRA_MOUNTAIN'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA_MOUNTAIN', 'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA_MOUNTAIN', 'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_TUNDRA_MOUNTAIN', 'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT'),
    ('MODIFIER_NW_SANCTUARY_SNOW_MOUNTAIN',   'DistrictType', 'DISTRICT_HOLY_SITE'),
    ('MODIFIER_NW_SANCTUARY_SNOW_MOUNTAIN',   'TerrainType',  'TERRAIN_SNOW_MOUNTAIN'),
    ('MODIFIER_NW_SANCTUARY_SNOW_MOUNTAIN',   'YieldType',    'YIELD_FAITH'),
    ('MODIFIER_NW_SANCTUARY_SNOW_MOUNTAIN',   'Amount',       '1'),
    ('MODIFIER_NW_SANCTUARY_SNOW_MOUNTAIN',   'Description',  'LOC_HAIKESI_SANCTUARY_DISTRICT');

-- ===== 挂载到海克斯 =====
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_GRASS'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_GRASS_HILLS'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_PLAINS'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_PLAINS_HILLS'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_DESERT'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_DESERT_HILLS'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_TUNDRA'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_TUNDRA_HILLS'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_SNOW'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_SNOW_HILLS'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_COAST'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_OCEAN'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_GRASS_MOUNTAIN'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_PLAINS_MOUNTAIN'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_DESERT_MOUNTAIN'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_TUNDRA_MOUNTAIN'),
    ('SANCTUARYRUNE', 'MODIFIER_NW_SANCTUARY_SNOW_MOUNTAIN');

-- 范进中举 (FANJINZHONGJURUNE): 科技 +15%，文化 -6%，生产力 -6%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_FANJIN_SCIENCE',    'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER'),
    ('MODIFIER_NW_FANJIN_CULTURE',    'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER'),
    ('MODIFIER_NW_FANJIN_PRODUCTION', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_FANJIN_SCIENCE',    'Amount', '15'),
    ('MODIFIER_NW_FANJIN_SCIENCE',    'YieldType', 'YIELD_SCIENCE'),
    ('MODIFIER_NW_FANJIN_CULTURE',    'Amount', '-6'),
    ('MODIFIER_NW_FANJIN_CULTURE',    'YieldType', 'YIELD_CULTURE'),
    ('MODIFIER_NW_FANJIN_PRODUCTION', 'Amount', '-6'),
    ('MODIFIER_NW_FANJIN_PRODUCTION', 'YieldType', 'YIELD_PRODUCTION');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('FANJINZHONGJURUNE', 'MODIFIER_NW_FANJIN_SCIENCE'),
    ('FANJINZHONGJURUNE', 'MODIFIER_NW_FANJIN_CULTURE'),
    ('FANJINZHONGJURUNE', 'MODIFIER_NW_FANJIN_PRODUCTION');

-- 叶公好龙 (YEGONGHAOLONGRUNE): 文化 +15%，科技 -6%，生产力 -6%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_YEGONG_SCIENCE',    'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER'),
    ('MODIFIER_NW_YEGONG_CULTURE',    'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER'),
    ('MODIFIER_NW_YEGONG_PRODUCTION', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_YEGONG_SCIENCE',    'Amount', '-6'),
    ('MODIFIER_NW_YEGONG_SCIENCE',    'YieldType', 'YIELD_SCIENCE'),
    ('MODIFIER_NW_YEGONG_CULTURE',    'Amount', '15'),
    ('MODIFIER_NW_YEGONG_CULTURE',    'YieldType', 'YIELD_CULTURE'),
    ('MODIFIER_NW_YEGONG_PRODUCTION', 'Amount', '-6'),
    ('MODIFIER_NW_YEGONG_PRODUCTION', 'YieldType', 'YIELD_PRODUCTION');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('YEGONGHAOLONGRUNE', 'MODIFIER_NW_YEGONG_SCIENCE'),
    ('YEGONGHAOLONGRUNE', 'MODIFIER_NW_YEGONG_CULTURE'),
    ('YEGONGHAOLONGRUNE', 'MODIFIER_NW_YEGONG_PRODUCTION');

-- 愚公移山 (YUGONGYISHANRUNE): 生产力 +15%，科技 -6%，文化 -6%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_YUGONG_SCIENCE',    'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER'),
    ('MODIFIER_NW_YUGONG_CULTURE',    'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER'),
    ('MODIFIER_NW_YUGONG_PRODUCTION', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_YUGONG_SCIENCE',    'Amount', '-6'),
    ('MODIFIER_NW_YUGONG_SCIENCE',    'YieldType', 'YIELD_SCIENCE'),
    ('MODIFIER_NW_YUGONG_CULTURE',    'Amount', '-6'),
    ('MODIFIER_NW_YUGONG_CULTURE',    'YieldType', 'YIELD_CULTURE'),
    ('MODIFIER_NW_YUGONG_PRODUCTION', 'Amount', '15'),
    ('MODIFIER_NW_YUGONG_PRODUCTION', 'YieldType', 'YIELD_PRODUCTION');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('YUGONGYISHANRUNE', 'MODIFIER_NW_YUGONG_SCIENCE'),
    ('YUGONGYISHANRUNE', 'MODIFIER_NW_YUGONG_CULTURE'),
    ('YUGONGYISHANRUNE', 'MODIFIER_NW_YUGONG_PRODUCTION');

-- 穷兵黩武 (QIONGBINGDUMOURUNE): 回合金 -50%，所有军事单位 +5 战斗力

-- 效果 1：回合金 -50%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_QIONGBING_GOLD_PENALTY', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_QIONGBING_GOLD_PENALTY', 'Amount', '-50'),
    ('MODIFIER_NW_QIONGBING_GOLD_PENALTY', 'YieldType', 'YIELD_GOLD');

-- 效果 2：所有军事单位 +5 战斗力
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES
    ('NW_QIONGBING_REQ_IS_COMBAT', 'REQUIREMENT_UNIT_IS_COMBAT');
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES
    ('NW_QIONGBING_UNIT_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES
    ('NW_QIONGBING_UNIT_REQUIREMENTS', 'NW_QIONGBING_REQ_IS_COMBAT');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_QIONGBING_COMBAT', 'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH', 'NW_QIONGBING_UNIT_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_QIONGBING_COMBAT', 'Amount', '5');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text) VALUES
    ('MODIFIER_NW_QIONGBING_COMBAT', 'Preview', '+{1_Amount} 穷兵黩武战斗力增益');

-- 挂到海克斯
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('QIONGBINGDUMOURUNE', 'MODIFIER_NW_QIONGBING_GOLD_PENALTY'),
    ('QIONGBINGDUMOURUNE', 'MODIFIER_NW_QIONGBING_COMBAT');

-- ============================================
-- 然神の智慧 (RANSHENZHIHUIRUNE): 学院从相邻的所有地形单元格获得 +1 科技
-- 覆盖：草原/平原/沙漠/冻土/雪地 及其丘陵，海洋，海岸
-- ============================================

-- ===== 草原 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_GRASS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_GRASS', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_GRASS', 'TerrainType',  'TERRAIN_GRASS'),
    ('MODIFIER_NW_RANSHEN_GRASS', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_GRASS', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_GRASS', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 草原丘陵 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_GRASS_HILLS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_GRASS_HILLS', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_GRASS_HILLS', 'TerrainType',  'TERRAIN_GRASS_HILLS'),
    ('MODIFIER_NW_RANSHEN_GRASS_HILLS', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_GRASS_HILLS', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_GRASS_HILLS', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 平原 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_PLAINS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_PLAINS', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_PLAINS', 'TerrainType',  'TERRAIN_PLAINS'),
    ('MODIFIER_NW_RANSHEN_PLAINS', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_PLAINS', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_PLAINS', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 平原丘陵 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_PLAINS_HILLS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_PLAINS_HILLS', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_PLAINS_HILLS', 'TerrainType',  'TERRAIN_PLAINS_HILLS'),
    ('MODIFIER_NW_RANSHEN_PLAINS_HILLS', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_PLAINS_HILLS', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_PLAINS_HILLS', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 沙漠 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_DESERT', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_DESERT', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_DESERT', 'TerrainType',  'TERRAIN_DESERT'),
    ('MODIFIER_NW_RANSHEN_DESERT', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_DESERT', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_DESERT', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 沙漠丘陵 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_DESERT_HILLS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_DESERT_HILLS', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_DESERT_HILLS', 'TerrainType',  'TERRAIN_DESERT_HILLS'),
    ('MODIFIER_NW_RANSHEN_DESERT_HILLS', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_DESERT_HILLS', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_DESERT_HILLS', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 冻土 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_TUNDRA', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_TUNDRA', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_TUNDRA', 'TerrainType',  'TERRAIN_TUNDRA'),
    ('MODIFIER_NW_RANSHEN_TUNDRA', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_TUNDRA', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_TUNDRA', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 冻土丘陵 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_TUNDRA_HILLS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_TUNDRA_HILLS', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_TUNDRA_HILLS', 'TerrainType',  'TERRAIN_TUNDRA_HILLS'),
    ('MODIFIER_NW_RANSHEN_TUNDRA_HILLS', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_TUNDRA_HILLS', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_TUNDRA_HILLS', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 雪地 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_SNOW', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_SNOW', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_SNOW', 'TerrainType',  'TERRAIN_SNOW'),
    ('MODIFIER_NW_RANSHEN_SNOW', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_SNOW', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_SNOW', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 雪地丘陵 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_SNOW_HILLS', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_SNOW_HILLS', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_SNOW_HILLS', 'TerrainType',  'TERRAIN_SNOW_HILLS'),
    ('MODIFIER_NW_RANSHEN_SNOW_HILLS', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_SNOW_HILLS', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_SNOW_HILLS', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 海洋 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_OCEAN', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_OCEAN', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_OCEAN', 'TerrainType',  'TERRAIN_OCEAN'),
    ('MODIFIER_NW_RANSHEN_OCEAN', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_OCEAN', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_OCEAN', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 海岸 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_RANSHEN_COAST', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_COAST', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_COAST', 'TerrainType',  'TERRAIN_COAST'),
    ('MODIFIER_NW_RANSHEN_COAST', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_COAST', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_COAST', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 5 种山脉地形 =====
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_RANSHEN_GRASS_MOUNTAIN',  'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL),
    ('MODIFIER_NW_RANSHEN_PLAINS_MOUNTAIN', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL),
    ('MODIFIER_NW_RANSHEN_DESERT_MOUNTAIN', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL),
    ('MODIFIER_NW_RANSHEN_TUNDRA_MOUNTAIN', 'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL),
    ('MODIFIER_NW_RANSHEN_SNOW_MOUNTAIN',   'MODIFIER_PLAYER_CITIES_TERRAIN_ADJACENCY', NULL);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_GRASS_MOUNTAIN',  'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_GRASS_MOUNTAIN',  'TerrainType',  'TERRAIN_GRASS_MOUNTAIN'),
    ('MODIFIER_NW_RANSHEN_GRASS_MOUNTAIN',  'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_GRASS_MOUNTAIN',  'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_GRASS_MOUNTAIN',  'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT'),
    ('MODIFIER_NW_RANSHEN_PLAINS_MOUNTAIN', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_PLAINS_MOUNTAIN', 'TerrainType',  'TERRAIN_PLAINS_MOUNTAIN'),
    ('MODIFIER_NW_RANSHEN_PLAINS_MOUNTAIN', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_PLAINS_MOUNTAIN', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_PLAINS_MOUNTAIN', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT'),
    ('MODIFIER_NW_RANSHEN_DESERT_MOUNTAIN', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_DESERT_MOUNTAIN', 'TerrainType',  'TERRAIN_DESERT_MOUNTAIN'),
    ('MODIFIER_NW_RANSHEN_DESERT_MOUNTAIN', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_DESERT_MOUNTAIN', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_DESERT_MOUNTAIN', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT'),
    ('MODIFIER_NW_RANSHEN_TUNDRA_MOUNTAIN', 'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_TUNDRA_MOUNTAIN', 'TerrainType',  'TERRAIN_TUNDRA_MOUNTAIN'),
    ('MODIFIER_NW_RANSHEN_TUNDRA_MOUNTAIN', 'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_TUNDRA_MOUNTAIN', 'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_TUNDRA_MOUNTAIN', 'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT'),
    ('MODIFIER_NW_RANSHEN_SNOW_MOUNTAIN',   'DistrictType', 'DISTRICT_CAMPUS'),
    ('MODIFIER_NW_RANSHEN_SNOW_MOUNTAIN',   'TerrainType',  'TERRAIN_SNOW_MOUNTAIN'),
    ('MODIFIER_NW_RANSHEN_SNOW_MOUNTAIN',   'YieldType',    'YIELD_SCIENCE'),
    ('MODIFIER_NW_RANSHEN_SNOW_MOUNTAIN',   'Amount',       '1'),
    ('MODIFIER_NW_RANSHEN_SNOW_MOUNTAIN',   'Description',  'LOC_HAIKESI_RANSHEN_DISTRICT');

-- ===== 挂载到海克斯 =====
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_GRASS'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_GRASS_HILLS'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_PLAINS'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_PLAINS_HILLS'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_DESERT'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_DESERT_HILLS'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_TUNDRA'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_TUNDRA_HILLS'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_SNOW'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_SNOW_HILLS'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_COAST'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_OCEAN'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_GRASS_MOUNTAIN'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_PLAINS_MOUNTAIN'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_DESERT_MOUNTAIN'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_TUNDRA_MOUNTAIN'),
    ('RANSHENZHIHUIRUNE', 'MODIFIER_NW_RANSHEN_SNOW_MOUNTAIN');

-- 鲜血君王立誓布 (XIANXUEJUNWANG_RUNE): 所有吸血鬼 +1 移速、+3 进攻战斗力，清空金币和信仰

-- 吸血鬼条件
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES
    ('NW_XIANXUE_REQ_IS_VAMPIRE', 'REQUIREMENT_UNIT_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES
    ('NW_XIANXUE_REQ_IS_VAMPIRE', 'UnitType', 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES
    ('NW_XIANXUE_VAMPIRE_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES
    ('NW_XIANXUE_VAMPIRE_REQUIREMENTS', 'NW_XIANXUE_REQ_IS_VAMPIRE');

-- 效果 1：所有吸血鬼 +1 移速
INSERT OR REPLACE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_XIANXUE_VAMPIRE_MOVEMENT', 'MODIFIER_PLAYER_UNITS_ADJUST_MOVEMENT', 'NW_XIANXUE_VAMPIRE_REQUIREMENTS');
INSERT OR REPLACE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_XIANXUE_VAMPIRE_MOVEMENT', 'Amount', '1');

-- 效果 2：所有吸血鬼 +3 进攻战斗力（复用玻璃大炮的进攻需求集，叠加吸血鬼条件）
-- 注意：需要"吸血鬼 + 进攻中"两个条件同时满足，所以要新建一个组合需求集
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES
    ('NW_XIANXUE_VAMPIRE_ATTACK_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES
    ('NW_XIANXUE_VAMPIRE_ATTACK_REQUIREMENTS', 'NW_XIANXUE_REQ_IS_VAMPIRE'),
    ('NW_XIANXUE_VAMPIRE_ATTACK_REQUIREMENTS', 'NW_GLASSCANNON_REQUIRES_IS_ATTACKING');

INSERT OR REPLACE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_XIANXUE_VAMPIRE_ATTACK', 'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH', 'NW_XIANXUE_VAMPIRE_ATTACK_REQUIREMENTS');
INSERT OR REPLACE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_XIANXUE_VAMPIRE_ATTACK', 'Amount', '3');
INSERT OR REPLACE INTO ModifierStrings (ModifierId, Context, Text) VALUES
    ('MODIFIER_NW_XIANXUE_VAMPIRE_ATTACK', 'Preview', '+{1_Amount} 吸血鬼进攻战斗力');

-- 效果 3：清空金币（固定大额，不随速度缩放）
INSERT OR REPLACE INTO Modifiers (ModifierId, ModifierType, RunOnce) VALUES
    ('MODIFIER_NW_XIANXUE_DRAIN_GOLD', 'MODIFIER_PLAYER_GRANT_YIELD', 1);
INSERT OR REPLACE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_XIANXUE_DRAIN_GOLD', 'YieldType', 'YIELD_GOLD'),
    ('MODIFIER_NW_XIANXUE_DRAIN_GOLD', 'Amount', '-99999'),
    ('MODIFIER_NW_XIANXUE_DRAIN_GOLD', 'Scale', '0');

-- 效果 4：清空信仰（固定值）
INSERT OR REPLACE INTO Modifiers (ModifierId, ModifierType, RunOnce) VALUES
    ('MODIFIER_NW_XIANXUE_DRAIN_FAITH', 'MODIFIER_PLAYER_GRANT_YIELD', 1);
INSERT OR REPLACE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_XIANXUE_DRAIN_FAITH', 'YieldType', 'YIELD_FAITH'),
    ('MODIFIER_NW_XIANXUE_DRAIN_FAITH', 'Amount', '-2000'),
    ('MODIFIER_NW_XIANXUE_DRAIN_FAITH', 'Scale', '0');

-- 挂到海克斯（去掉赠吸血鬼，改为移速 + 进攻 + 清空）
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('XIANXUEJUNWANG_RUNE', 'MODIFIER_NW_XIANXUE_VAMPIRE_MOVEMENT'),
    ('XIANXUEJUNWANG_RUNE', 'MODIFIER_NW_XIANXUE_VAMPIRE_ATTACK'),
    ('XIANXUEJUNWANG_RUNE', 'MODIFIER_NW_XIANXUE_DRAIN_GOLD'),
    ('XIANXUEJUNWANG_RUNE', 'MODIFIER_NW_XIANXUE_DRAIN_FAITH');

-- 无神论者 (WUSHENLUNZHERUNE): 信仰归零，科技 +10%，生产力 +10%，文化 +10%，每回合 +1 大科学家点数

-- 效果 1：信仰产出归零（大额负信仰）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_WUSHEN_FAITH_ZERO', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_WUSHEN_FAITH_ZERO', 'Amount', '-9999'),
    ('MODIFIER_NW_WUSHEN_FAITH_ZERO', 'YieldType', 'YIELD_FAITH');

-- 效果 2：科技 +10%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_WUSHEN_SCIENCE', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_WUSHEN_SCIENCE', 'Amount', '10'),
    ('MODIFIER_NW_WUSHEN_SCIENCE', 'YieldType', 'YIELD_SCIENCE');

-- 效果 3：每回合 +1 大科学家点数
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_WUSHEN_SCIENTIST_POINTS', 'MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_WUSHEN_SCIENTIST_POINTS', 'Amount', '1'),
    ('MODIFIER_NW_WUSHEN_SCIENTIST_POINTS', 'GreatPersonClassType', 'GREAT_PERSON_CLASS_SCIENTIST');

-- 效果 4：生产力 +10%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_WUSHEN_PRODUCTION', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_WUSHEN_PRODUCTION', 'Amount', '10'),
    ('MODIFIER_NW_WUSHEN_PRODUCTION', 'YieldType', 'YIELD_PRODUCTION');

-- 效果 5：文化 +25%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_WUSHEN_CULTURE', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_WUSHEN_CULTURE', 'Amount', '10'),
    ('MODIFIER_NW_WUSHEN_CULTURE', 'YieldType', 'YIELD_CULTURE');

-- 挂到海克斯
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('WUSHENLUNZHERUNE', 'MODIFIER_NW_WUSHEN_FAITH_ZERO'),
    ('WUSHENLUNZHERUNE', 'MODIFIER_NW_WUSHEN_SCIENCE'),
    ('WUSHENLUNZHERUNE', 'MODIFIER_NW_WUSHEN_PRODUCTION'),
    ('WUSHENLUNZHERUNE', 'MODIFIER_NW_WUSHEN_CULTURE'),
    ('WUSHENLUNZHERUNE', 'MODIFIER_NW_WUSHEN_SCIENTIST_POINTS');

-- 三个火枪手 (THREEMUSKETEERSRUNE): 立刻在首都获得三个火枪手，获得100金币，每城市回合金永久降低10+25%去1000信仰

-- 效果 1：在首都获得三个火枪手
INSERT OR IGNORE INTO Modifiers
    (ModifierId, ModifierType, RunOnce, Permanent, NewOnly, SubjectStackLimit) VALUES
    ('MODIFIER_NW_MUSKETEER_GRANT_CAPITAL',
     'MODIFIER_SINGLE_CITY_GRANT_UNIT_IN_CITY', 1, 1, 0, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_MUSKETEER_GRANT_CAPITAL', 'UnitType', 'UNIT_MUSKETMAN'),
    ('MODIFIER_NW_MUSKETEER_GRANT_CAPITAL', 'Amount',   '3'),
    ('MODIFIER_NW_MUSKETEER_GRANT_CAPITAL', 'AllowUniqueOverride', 'false');

-- 用“拥有宫殿”作为首都判定条件挂载
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId, SubjectStackLimit) VALUES
    ('MODIFIER_NW_MUSKETEER_GRANT',
     'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER', 'NW_CITY_HAS_BUILDING_PALACE', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_MUSKETEER_GRANT', 'ModifierId', 'MODIFIER_NW_MUSKETEER_GRANT_CAPITAL');

-- 效果 2：获得 100 金币（固定值）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce) VALUES
    ('MODIFIER_NW_MUSKETEER_GAIN_GOLD', 'MODIFIER_PLAYER_GRANT_YIELD', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_MUSKETEER_GAIN_GOLD', 'YieldType', 'YIELD_GOLD'),
    ('MODIFIER_NW_MUSKETEER_GAIN_GOLD', 'Amount',    '100'),
    ('MODIFIER_NW_MUSKETEER_GAIN_GOLD', 'Scale',     '0');

-- 效果 2b：每城市回合金永久 -10（固定值）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_MUSKETEER_GOLD_PENALTY_FLAT', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_MUSKETEER_GOLD_PENALTY_FLAT', 'YieldType', 'YIELD_GOLD'),
    ('MODIFIER_NW_MUSKETEER_GOLD_PENALTY_FLAT', 'Amount',    '-10');

-- 效果 2c：每城市回合金永久 -25%（百分比）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_MUSKETEER_GOLD_PENALTY_PCT', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_MUSKETEER_GOLD_PENALTY_PCT', 'YieldType', 'YIELD_GOLD'),
    ('MODIFIER_NW_MUSKETEER_GOLD_PENALTY_PCT', 'Amount',    '-25');

-- 效果 3：失去 1000 信仰（固定值）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce) VALUES
    ('MODIFIER_NW_MUSKETEER_DRAIN_FAITH', 'MODIFIER_PLAYER_GRANT_YIELD', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_MUSKETEER_DRAIN_FAITH', 'YieldType', 'YIELD_FAITH'),
    ('MODIFIER_NW_MUSKETEER_DRAIN_FAITH', 'Amount',    '-1000'),
    ('MODIFIER_NW_MUSKETEER_DRAIN_FAITH', 'Scale',     '0');

-- 挂到海克斯
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('THREEMUSKETEERSRUNE', 'MODIFIER_NW_MUSKETEER_GRANT'),
    ('THREEMUSKETEERSRUNE', 'MODIFIER_NW_MUSKETEER_GAIN_GOLD'),
    ('THREEMUSKETEERSRUNE', 'MODIFIER_NW_MUSKETEER_GOLD_PENALTY_FLAT'),
    ('THREEMUSKETEERSRUNE', 'MODIFIER_NW_MUSKETEER_GOLD_PENALTY_PCT'),
    ('THREEMUSKETEERSRUNE', 'MODIFIER_NW_MUSKETEER_DRAIN_FAITH');

-- 犒赏三军 (KAOSHANGSAJUNRUNE): 损失 800 金币，所有军事单位永久 +1 战斗力，所有城市 +1 宜居度

-- 效果 1：损失 800 金币（固定值）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce) VALUES
    ('MODIFIER_NW_KAOSHANG_GOLD_LOSS', 'MODIFIER_PLAYER_GRANT_YIELD', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_KAOSHANG_GOLD_LOSS', 'YieldType', 'YIELD_GOLD'),
    ('MODIFIER_NW_KAOSHANG_GOLD_LOSS', 'Amount', '-800'),
    ('MODIFIER_NW_KAOSHANG_GOLD_LOSS', 'Scale', '0');

-- 效果 2：所有军事单位 +1 战斗力
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES
    ('NW_KAOSHANG_REQ_IS_COMBAT', 'REQUIREMENT_UNIT_IS_COMBAT');
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES
    ('NW_KAOSHANG_UNIT_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES
    ('NW_KAOSHANG_UNIT_REQUIREMENTS', 'NW_KAOSHANG_REQ_IS_COMBAT');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_KAOSHANG_COMBAT', 'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH', 'NW_KAOSHANG_UNIT_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_KAOSHANG_COMBAT', 'Amount', '1');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text) VALUES
    ('MODIFIER_NW_KAOSHANG_COMBAT', 'Preview', '+{1_Amount} 犒赏三军战斗力增益');

-- 效果 3：所有城市 +1 宜居度
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_KAOSHANG_AMENITY', 'MODIFIER_PLAYER_CITIES_ADJUST_TRAIT_AMENITY');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_KAOSHANG_AMENITY', 'Amount', '1');

-- 挂到海克斯
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('KAOSHANGSAJUNRUNE', 'MODIFIER_NW_KAOSHANG_GOLD_LOSS'),
    ('KAOSHANGSAJUNRUNE', 'MODIFIER_NW_KAOSHANG_COMBAT'),
    ('KAOSHANGSAJUNRUNE', 'MODIFIER_NW_KAOSHANG_AMENITY');

-- 星光璀璨 (STARLIGHTSPLENDORRUNE): 招募每个伟人时完成 1 项随机市政;所有城市文化 -15%
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQ_UNIT_IS_GP_GENERAL',   'REQUIREMENT_GREAT_PERSON_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQ_UNIT_IS_GP_GENERAL',   'GreatPersonClassType', 'GREAT_PERSON_CLASS_GENERAL');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQ_UNIT_IS_GP_ADMIRAL',   'REQUIREMENT_GREAT_PERSON_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQ_UNIT_IS_GP_ADMIRAL',   'GreatPersonClassType', 'GREAT_PERSON_CLASS_ADMIRAL');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQ_UNIT_IS_GP_ENGINEER',  'REQUIREMENT_GREAT_PERSON_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQ_UNIT_IS_GP_ENGINEER',  'GreatPersonClassType', 'GREAT_PERSON_CLASS_ENGINEER');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQ_UNIT_IS_GP_MERCHANT',  'REQUIREMENT_GREAT_PERSON_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQ_UNIT_IS_GP_MERCHANT',  'GreatPersonClassType', 'GREAT_PERSON_CLASS_MERCHANT');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQ_UNIT_IS_GP_PROPHET',   'REQUIREMENT_GREAT_PERSON_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQ_UNIT_IS_GP_PROPHET',   'GreatPersonClassType', 'GREAT_PERSON_CLASS_PROPHET');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQ_UNIT_IS_GP_SCIENTIST', 'REQUIREMENT_GREAT_PERSON_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQ_UNIT_IS_GP_SCIENTIST', 'GreatPersonClassType', 'GREAT_PERSON_CLASS_SCIENTIST');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQ_UNIT_IS_GP_WRITER',    'REQUIREMENT_GREAT_PERSON_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQ_UNIT_IS_GP_WRITER',    'GreatPersonClassType', 'GREAT_PERSON_CLASS_WRITER');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQ_UNIT_IS_GP_ARTIST',    'REQUIREMENT_GREAT_PERSON_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQ_UNIT_IS_GP_ARTIST',    'GreatPersonClassType', 'GREAT_PERSON_CLASS_ARTIST');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQ_UNIT_IS_GP_MUSICIAN',  'REQUIREMENT_GREAT_PERSON_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQ_UNIT_IS_GP_MUSICIAN',  'GreatPersonClassType', 'GREAT_PERSON_CLASS_MUSICIAN');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQ_UNIT_IS_GP_COMANDANTE','REQUIREMENT_GREAT_PERSON_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQ_UNIT_IS_GP_COMANDANTE','GreatPersonClassType', 'GREAT_PERSON_CLASS_COMANDANTE_GENERAL');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQ_UNIT_IS_GP_ZONGHAN',   'REQUIREMENT_GREAT_PERSON_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQ_UNIT_IS_GP_ZONGHAN',   'GreatPersonClassType', 'GREAT_PERSON_CLASS_NW_ZONGHAN');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_UNIT_IS_GREAT_PERSON', 'REQUIREMENTSET_TEST_ANY');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_UNIT_IS_GREAT_PERSON', 'NW_REQ_UNIT_IS_GP_GENERAL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_UNIT_IS_GREAT_PERSON', 'NW_REQ_UNIT_IS_GP_ADMIRAL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_UNIT_IS_GREAT_PERSON', 'NW_REQ_UNIT_IS_GP_ENGINEER');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_UNIT_IS_GREAT_PERSON', 'NW_REQ_UNIT_IS_GP_MERCHANT');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_UNIT_IS_GREAT_PERSON', 'NW_REQ_UNIT_IS_GP_PROPHET');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_UNIT_IS_GREAT_PERSON', 'NW_REQ_UNIT_IS_GP_SCIENTIST');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_UNIT_IS_GREAT_PERSON', 'NW_REQ_UNIT_IS_GP_WRITER');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_UNIT_IS_GREAT_PERSON', 'NW_REQ_UNIT_IS_GP_ARTIST');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_UNIT_IS_GREAT_PERSON', 'NW_REQ_UNIT_IS_GP_MUSICIAN');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_UNIT_IS_GREAT_PERSON', 'NW_REQ_UNIT_IS_GP_COMANDANTE');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_UNIT_IS_GREAT_PERSON', 'NW_REQ_UNIT_IS_GP_ZONGHAN');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
    VALUES ('MODIFIER_NW_STARLIGHT_GRANT_CIVIC_OWNER', 'MODIFIER_PLAYER_GRANT_RANDOM_CIVIC', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_STARLIGHT_GRANT_CIVIC_OWNER', 'Amount', '1');
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_STARLIGHT_GREATPERSON_ATTACH', 'MODIFIER_PLAYER_UNITS_ATTACH_MODIFIER', 'NW_UNIT_IS_GREAT_PERSON');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_STARLIGHT_GREATPERSON_ATTACH', 'ModifierId', 'MODIFIER_NW_STARLIGHT_GRANT_CIVIC_OWNER');
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_STARLIGHT_CULTURE_PENALTY', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_STARLIGHT_CULTURE_PENALTY', 'Amount', '-15');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_STARLIGHT_CULTURE_PENALTY', 'YieldType', 'YIELD_CULTURE');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('STARLIGHTSPLENDORRUNE', 'MODIFIER_NW_STARLIGHT_GREATPERSON_ATTACH');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('STARLIGHTSPLENDORRUNE', 'MODIFIER_NW_STARLIGHT_CULTURE_PENALTY');

-- 炼狱导管 (INFERNALCONDUITRUNE): 工业区 +4 产能
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_INFERNAL_PRODUCTION', 'MODIFIER_PLAYER_DISTRICTS_ADJUST_YIELD_CHANGE', 'DISTRICT_IS_INDUSTRIAL_ZONE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_INFERNAL_PRODUCTION', 'Amount', '4');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_INFERNAL_PRODUCTION', 'YieldType', 'YIELD_PRODUCTION');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('INFERNALCONDUITRUNE', 'MODIFIER_NW_INFERNAL_PRODUCTION');

-- 扉八分钱 (EIGHTPENNYGATERUNE): 港口+4 金币、灯塔+3 金币
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_EIGHTPENNY_GOLD', 'MODIFIER_PLAYER_DISTRICTS_ADJUST_YIELD_CHANGE', 'DISTRICT_IS_HARBOR');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_EIGHTPENNY_GOLD', 'Amount', '3');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_EIGHTPENNY_GOLD', 'YieldType', 'YIELD_GOLD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('EIGHTPENNYGATERUNE', 'MODIFIER_NW_EIGHTPENNY_GOLD');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES ('MODIFIER_NW_EIGHTPENNY_LIGHTHOUSE_GOLD', 'MODIFIER_PLAYER_CITIES_ADJUST_BUILDING_YIELD_CHANGE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_EIGHTPENNY_LIGHTHOUSE_GOLD', 'Amount', '2');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_EIGHTPENNY_LIGHTHOUSE_GOLD', 'BuildingType', 'BUILDING_LIGHTHOUSE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_EIGHTPENNY_LIGHTHOUSE_GOLD', 'YieldType', 'YIELD_GOLD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('EIGHTPENNYGATERUNE', 'MODIFIER_NW_EIGHTPENNY_LIGHTHOUSE_GOLD');

-- 滋长 (GROWINGSTRONGERRUNE): +30% 食物增长率、每人口+0.3 生产力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_GROWING_STRONGER_GROWTH', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_GROWTH');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_GROWING_STRONGER_GROWTH', 'Amount', '30');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('GROWINGSTRONGERRUNE', 'MODIFIER_NW_GROWING_STRONGER_GROWTH');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_GROWING_STRONGER_PROD_PER_POP', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_PER_POPULATION');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_GROWING_STRONGER_PROD_PER_POP', 'Amount', '0.3');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_GROWING_STRONGER_PROD_PER_POP', 'YieldType', 'YIELD_PRODUCTION');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('GROWINGSTRONGERRUNE', 'MODIFIER_NW_GROWING_STRONGER_PROD_PER_POP');

-- 创世纪 (GENESISRUNE): 所有城市获得免费粮仓(含后续新城)
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
    VALUES ('MODIFIER_NW_GENESIS_GRANT_GRANARY_CITY', 'MODIFIER_SINGLE_CITY_GRANT_BUILDING_IN_CITY', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_GENESIS_GRANT_GRANARY_CITY', 'BuildingType', 'BUILDING_GRANARY');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_GENESIS_GRANT_GRANARY', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_GENESIS_GRANT_GRANARY', 'ModifierId', 'MODIFIER_NW_GENESIS_GRANT_GRANARY_CITY');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('GENESISRUNE', 'MODIFIER_NW_GENESIS_GRANT_GRANARY');

-- 尤里卡 (EUREKARUNE): 尤里卡额外 +5% 科技(非黄金时代时)，黄金时代时则加+10%
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType, Inverse)
    VALUES ('NW_REQUIRES_NOT_GOLDEN_AGE', 'REQUIREMENT_PLAYER_HAS_GOLDEN_AGE', 1);
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_NOT_GOLDEN_AGE_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_NOT_GOLDEN_AGE_REQUIREMENTS', 'NW_REQUIRES_NOT_GOLDEN_AGE');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_EUREKA_TECH_BOOST', 'MODIFIER_PLAYER_ADJUST_TECHNOLOGY_BOOST', 'NW_NOT_GOLDEN_AGE_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_EUREKA_TECH_BOOST', 'Amount', '5');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('EUREKARUNE', 'MODIFIER_NW_EUREKA_TECH_BOOST');

-- 黄金时代需求
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType, Inverse)
    VALUES ('NW_REQUIRES_GOLDEN_AGE', 'REQUIREMENT_PLAYER_HAS_GOLDEN_AGE', 0);

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_GOLDEN_AGE_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_GOLDEN_AGE_REQUIREMENTS', 'NW_REQUIRES_GOLDEN_AGE');

-- 黄金时代 +%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_EUREKA_TECH_BOOST_GOLDEN', 'MODIFIER_PLAYER_ADJUST_TECHNOLOGY_BOOST', 'NW_GOLDEN_AGE_REQUIREMENTS');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_EUREKA_TECH_BOOST_GOLDEN', 'Amount', '10');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('EUREKARUNE', 'MODIFIER_NW_EUREKA_TECH_BOOST_GOLDEN');

-- 歪打正着 (HAPPYACCIDENTRUNE): 启发额外 +10% 文化(非黄金时代时)
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_HAPPYACCIDENT_CIVIC_BOOST', 'MODIFIER_PLAYER_ADJUST_CIVIC_BOOST', 'NW_NOT_GOLDEN_AGE_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_HAPPYACCIDENT_CIVIC_BOOST', 'Amount', '5');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('HAPPYACCIDENTRUNE', 'MODIFIER_NW_HAPPYACCIDENT_CIVIC_BOOST');

-- 黄金时代 +5%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_HAPPYACCIDENT_CIVIC_BOOST_GOLDEN', 'MODIFIER_PLAYER_ADJUST_CIVIC_BOOST', 'NW_GOLDEN_AGE_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_HAPPYACCIDENT_CIVIC_BOOST_GOLDEN', 'Amount', '10');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('HAPPYACCIDENTRUNE', 'MODIFIER_NW_HAPPYACCIDENT_CIVIC_BOOST_GOLDEN');

-- 鬻贾 (SELLOFFRUNE): +4 贸易路线容量;商人购买+80%、训练-10% 生产力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_SELLOFF_TRADE_CAPACITY', 'MODIFIER_PLAYER_ADJUST_TRADE_ROUTE_CAPACITY');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SELLOFF_TRADE_CAPACITY', 'Amount', '4');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('SELLOFFRUNE', 'MODIFIER_NW_SELLOFF_TRADE_CAPACITY');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_SELLOFF_TRADER_PURCHASE_COST', 'MODIFIER_PLAYER_CITIES_ADJUST_UNIT_PURCHASE_COST');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SELLOFF_TRADER_PURCHASE_COST', 'Amount', '-80');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SELLOFF_TRADER_PURCHASE_COST', 'UnitType', 'UNIT_TRADER');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('SELLOFFRUNE', 'MODIFIER_NW_SELLOFF_TRADER_PURCHASE_COST');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_SELLOFF_TRADER_PRODUCTION', 'MODIFIER_PLAYER_CITIES_ADJUST_UNIT_PRODUCTION');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SELLOFF_TRADER_PRODUCTION', 'Amount', '-10');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SELLOFF_TRADER_PRODUCTION', 'UnitType', 'UNIT_TRADER');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('SELLOFFRUNE', 'MODIFIER_NW_SELLOFF_TRADER_PRODUCTION');

-- 科学怪人 (MADSCIENTISTRUNE): +2 大科学家点数/回合 + 招募大科学家时获得 1 项随机科技
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_MADSCIENTIST_GP', 'MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_MADSCIENTIST_GP', 'Amount', '2');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_MADSCIENTIST_GP', 'GreatPersonClassType', 'GREAT_PERSON_CLASS_SCIENTIST');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_MADSCIENTIST_IS_SCIENTIST_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_MADSCIENTIST_IS_SCIENTIST_REQUIREMENTS', 'NW_REQ_UNIT_IS_GP_SCIENTIST');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_MADSCIENTIST_BOOST', 'MODIFIER_PLAYER_UNITS_ATTACH_MODIFIER', 'NW_MADSCIENTIST_IS_SCIENTIST_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_MADSCIENTIST_BOOST', 'ModifierId', 'MODIFIER_NW_MADSCIENTIST_BOOST_M2');

INSERT INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent, NewOnly, OwnerRequirementSetId,
                       SubjectRequirementSetId)
VALUES ('MODIFIER_NW_MADSCIENTIST_BOOST_M2', 'MODIFIER_PLAYER_GRANT_RANDOM_TECHNOLOGY', 1, 1, 0, NULL, NULL);
INSERT INTO ModifierArguments (ModifierId, Name, Value)
VALUES ('MODIFIER_NW_MADSCIENTIST_BOOST_M2', 'Amount', '1');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('MADSCIENTISTRUNE', 'MODIFIER_NW_MADSCIENTIST_GP');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('MADSCIENTISTRUNE', 'MODIFIER_NW_MADSCIENTIST_BOOST');

-- 奇点AI (SINGULARITYAIRUNE): 获得当前争夺的大工程师 + 后续所有城市 -5% 生产力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_SINGULARITY_GRANT_ENGINEER_IN_CITY', 'MODIFIER_SINGLE_CITY_GRANT_GREAT_PERSON_CLASS_IN_CITY');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SINGULARITY_GRANT_ENGINEER_IN_CITY', 'Amount', '1');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SINGULARITY_GRANT_ENGINEER_IN_CITY', 'GreatPersonClassType', 'GREAT_PERSON_CLASS_ENGINEER');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SINGULARITY_GRANT_ENGINEER', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER', 'NW_CITY_HAS_BUILDING_PALACE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SINGULARITY_GRANT_ENGINEER', 'ModifierId', 'MODIFIER_NW_SINGULARITY_GRANT_ENGINEER_IN_CITY');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_SINGULARITY_GP', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SINGULARITY_GP', 'Amount', '-5');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SINGULARITY_GP', 'YieldType', 'YIELD_PRODUCTION');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('SINGULARITYAIRUNE', 'MODIFIER_NW_SINGULARITY_GRANT_ENGINEER');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('SINGULARITYAIRUNE', 'MODIFIER_NW_SINGULARITY_GP');

-- 大地苏醒 (EARTHAWAKENSRUNE): 矿山 +1 产能、+1 粮食
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_EARTHAWAKEN_MINE_PRODUCTION', 'MODIFIER_PLAYER_ADJUST_PLOT_YIELD', 'PLOT_HAS_MINE_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_EARTHAWAKEN_MINE_PRODUCTION', 'Amount', '1');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_EARTHAWAKEN_MINE_PRODUCTION', 'YieldType', 'YIELD_PRODUCTION');

-- 新增：矿山 +1 粮食
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_EARTHAWAKEN_MINE_FOOD', 'MODIFIER_PLAYER_ADJUST_PLOT_YIELD', 'PLOT_HAS_MINE_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_EARTHAWAKEN_MINE_FOOD', 'Amount', '1');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_EARTHAWAKEN_MINE_FOOD', 'YieldType', 'YIELD_FOOD');


INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('EARTHAWAKENSRUNE', 'MODIFIER_NW_EARTHAWAKEN_MINE_PRODUCTION');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('EARTHAWAKENSRUNE', 'MODIFIER_NW_EARTHAWAKEN_MINE_FOOD');

-- ===========================================================================
-- 灵魄炸弹 (LINGPOZHADANRUNE): 购买地块金币消耗 -20%（所有城市）
-- ===========================================================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_LINGPO_PLOT_COST', 'MODIFIER_PLAYER_CITIES_ADJUST_PLOT_PURCHASE_COST');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LINGPO_PLOT_COST', 'Amount', '-20');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('LINGPOZHADANRUNE', 'MODIFIER_NW_LINGPO_PLOT_COST');

-- ===========================================================================
-- 然神の使者 (RANSHENZHISHIZHERUNE):
--   效果1：立刻获得 3 个使者
--   效果2：每回合影响力点数 +5
-- ===========================================================================

-- ---------- 效果1：立刻获得 3 个使者 ----------
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent) VALUES
    ('MODIFIER_NW_RANSHEN_GRANT_ENVOYS', 'MODIFIER_PLAYER_GRANT_INFLUENCE_TOKEN', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_GRANT_ENVOYS', 'Amount', '3');

-- ---------- 效果2：每回合影响力点数 +5 ----------
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_RANSHEN_INFLUENCE_PER_TURN', 'MODIFIER_PLAYER_ADJUST_INFLUENCE_POINTS_PER_TURN');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_INFLUENCE_PER_TURN', 'Amount', '5');

-- ---------- 绑定到海克斯 ----------
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('RANSHENZHISHIZHERUNE', 'MODIFIER_NW_RANSHEN_GRANT_ENVOYS'),
    ('RANSHENZHISHIZHERUNE', 'MODIFIER_NW_RANSHEN_INFLUENCE_PER_TURN');

-- ===========================================================================
-- 甲鱼の亚特兰蒂斯 (JIAYUDEYATELANDISIRUNE): 所有城市 +3 住房（含后续新城）
-- ===========================================================================
-- 1. 单城住房 Modifier（用更常见的类型）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
VALUES ('MODIFIER_NW_ATLANTIS_HOUSING_CITY', 'MODIFIER_SINGLE_CITY_ADJUST_BUILDING_HOUSING');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
VALUES ('MODIFIER_NW_ATLANTIS_HOUSING_CITY', 'Amount', '3');

-- 2. 附着 Modifier
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
VALUES ('MODIFIER_NW_ATLANTIS_HOUSING', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
VALUES ('MODIFIER_NW_ATLANTIS_HOUSING', 'ModifierId', 'MODIFIER_NW_ATLANTIS_HOUSING_CITY');

-- 3. 绑定到海克斯
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
VALUES ('JIAYUDEYATELANDISIRUNE', 'MODIFIER_NW_ATLANTIS_HOUSING');

-- ===========================================================================
-- 急急小子 (JIJIXIAOZIRUNE):
--   效果1：立刻获得 600 金币
--   效果2：回合金 -10（永久）
-- ===========================================================================

-- ---------- 效果1：立刻获得 300 金币 ----------
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent) VALUES
    ('MODIFIER_NW_JIJI_GRANT_GOLD', 'MODIFIER_PLAYER_GRANT_YIELD', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_JIJI_GRANT_GOLD', 'YieldType', 'YIELD_GOLD'),
    ('MODIFIER_NW_JIJI_GRANT_GOLD', 'Amount', '300'),
    ('MODIFIER_NW_JIJI_GRANT_GOLD', 'Scale', '0');

-- ---------- 效果2：单城市回合金 -2（永久） ----------
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_JIJI_GOLD_PENALTY', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_JIJI_GOLD_PENALTY', 'YieldType', 'YIELD_GOLD'),
    ('MODIFIER_NW_JIJI_GOLD_PENALTY', 'Amount', '-2');

-- ---------- 绑定到海克斯 ----------
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('JIJIXIAOZIRUNE', 'MODIFIER_NW_JIJI_GRANT_GOLD'),
    ('JIJIXIAOZIRUNE', 'MODIFIER_NW_JIJI_GOLD_PENALTY');

-- 返朴 (PRIMITIVEMADNESSRUNE): 建有纪念碑的市中心 +1 全部产出
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_PRIMITIVE_MONUMENT_ALL_YIELDS', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_ALL_YIELDS_CHANGE', 'NW_CITY_HAS_BUILDING_MONUMENT');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_PRIMITIVE_MONUMENT_ALL_YIELDS', 'Amount', '1');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('PRIMITIVEMADNESSRUNE', 'MODIFIER_NW_PRIMITIVE_MONUMENT_ALL_YIELDS');

-- 潦草急就 (HASTYSCRIBBLERUNE): 立刻获得当前争夺的大将军 + 清空金币
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_HASTYSCRIBBLE_GRANT_GENERAL_IN_CITY', 'MODIFIER_SINGLE_CITY_GRANT_GREAT_PERSON_CLASS_IN_CITY');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_HASTYSCRIBBLE_GRANT_GENERAL_IN_CITY', 'Amount', '1');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_HASTYSCRIBBLE_GRANT_GENERAL_IN_CITY', 'GreatPersonClassType', 'GREAT_PERSON_CLASS_GENERAL');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_HASTYSCRIBBLE_GRANT_GENERAL', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER', 'NW_CITY_HAS_BUILDING_PALACE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_HASTYSCRIBBLE_GRANT_GENERAL', 'ModifierId', 'MODIFIER_NW_HASTYSCRIBBLE_GRANT_GENERAL_IN_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('HASTYSCRIBBLERUNE', 'MODIFIER_NW_HASTYSCRIBBLE_GRANT_GENERAL');

-- 慢炖 (SLOWCOOKRUNE): 农场 +1 食物;粮仓建造速度 +100%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_SLOWCOOK_FARM_FOOD', 'MODIFIER_PLAYER_ADJUST_PLOT_YIELD', 'PLOT_HAS_FARM_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_SLOWCOOK_FARM_FOOD', 'Amount', '1');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_SLOWCOOK_FARM_FOOD', 'YieldType', 'YIELD_FOOD');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_SLOWCOOK_GRANARY_SPEED', 'MODIFIER_PLAYER_CITIES_ADJUST_BUILDING_PRODUCTION');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_SLOWCOOK_GRANARY_SPEED', 'Amount', '100');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_SLOWCOOK_GRANARY_SPEED', 'BuildingType', 'BUILDING_GRANARY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('SLOWCOOKRUNE', 'MODIFIER_NW_SLOWCOOK_FARM_FOOD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('SLOWCOOKRUNE', 'MODIFIER_NW_SLOWCOOK_GRANARY_SPEED');

-- 移动房车 (MOBILEHOMERUNE): 所有城市第一个特色区域 +50% 生产力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_MOBILEHOME_FIRST_DISTRICT_CITY', 'MODIFIER_SINGLE_CITY_ADJUST_DISTRICT_PRODUCTION_MODIFIER', 'CITY_HAS_0_SPECIALTY_DISTRICTS_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MOBILEHOME_FIRST_DISTRICT_CITY', 'Amount', '50');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_MOBILEHOME_FIRST_DISTRICT', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MOBILEHOME_FIRST_DISTRICT', 'ModifierId', 'MODIFIER_NW_MOBILEHOME_FIRST_DISTRICT_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('MOBILEHOMERUNE', 'MODIFIER_NW_MOBILEHOME_FIRST_DISTRICT');

-- 心胜于物 (MINDOVERMATTERRUNE): 6 类伟人 +2 点数/回合(不含大将军、大海军、大预言家)
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_SCIENTIST', 'MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_SCIENTIST', 'Amount', '2');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_SCIENTIST', 'GreatPersonClassType', 'GREAT_PERSON_CLASS_SCIENTIST');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_MERCHANT', 'MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_MERCHANT', 'Amount', '2');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_MERCHANT', 'GreatPersonClassType', 'GREAT_PERSON_CLASS_MERCHANT');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_ENGINEER', 'MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_ENGINEER', 'Amount', '2');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_ENGINEER', 'GreatPersonClassType', 'GREAT_PERSON_CLASS_ENGINEER');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_WRITER', 'MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_WRITER', 'Amount', '2');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_WRITER', 'GreatPersonClassType', 'GREAT_PERSON_CLASS_WRITER');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_ARTIST', 'MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_ARTIST', 'Amount', '2');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_ARTIST', 'GreatPersonClassType', 'GREAT_PERSON_CLASS_ARTIST');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_MUSICIAN', 'MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_MUSICIAN', 'Amount', '2');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_MINDOVERMATTER_GP_MUSICIAN', 'GreatPersonClassType', 'GREAT_PERSON_CLASS_MUSICIAN');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('MINDOVERMATTERRUNE', 'MODIFIER_NW_MINDOVERMATTER_GP_SCIENTIST');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('MINDOVERMATTERRUNE', 'MODIFIER_NW_MINDOVERMATTER_GP_MERCHANT');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('MINDOVERMATTERRUNE', 'MODIFIER_NW_MINDOVERMATTER_GP_ENGINEER');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('MINDOVERMATTERRUNE', 'MODIFIER_NW_MINDOVERMATTER_GP_WRITER');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('MINDOVERMATTERRUNE', 'MODIFIER_NW_MINDOVERMATTER_GP_ARTIST');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('MINDOVERMATTERRUNE', 'MODIFIER_NW_MINDOVERMATTER_GP_MUSICIAN');

-- 尊我为王 (HAILTOTHEKINGRUNE): 立即获得 3 个总督头衔
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
    VALUES ('MODIFIER_NW_HAILTOTHEKING_GOVERNOR_TITLES', 'MODIFIER_PLAYER_ADJUST_GOVERNOR_POINTS', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_HAILTOTHEKING_GOVERNOR_TITLES', 'Delta', '3');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('HAILTOTHEKINGRUNE', 'MODIFIER_NW_HAILTOTHEKING_GOVERNOR_TITLES');

-- 无限循环往复 (INFINITELOOPRUNE): 所有城市每人口 +1 金币;10 人口以上翻倍(总 +2)
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_INFINITELOOP_GOLD_PER_POP_T1', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_PER_POPULATION');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_INFINITELOOP_GOLD_PER_POP_T1', 'Amount', '1');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_INFINITELOOP_GOLD_PER_POP_T1', 'YieldType', 'YIELD_GOLD');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_INFINITELOOP_GOLD_PER_POP_T2_CITY', 'MODIFIER_SINGLE_CITY_ADJUST_CITY_YIELD_PER_POPULATION');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_INFINITELOOP_GOLD_PER_POP_T2_CITY', 'Amount', '1');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_INFINITELOOP_GOLD_PER_POP_T2_CITY', 'YieldType', 'YIELD_GOLD');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
    VALUES ('NW_REQUIRES_CITY_POPULATION_10', 'REQUIREMENT_CITY_HAS_X_POPULATION');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
    VALUES ('NW_REQUIRES_CITY_POPULATION_10', 'Amount', '10');
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
    VALUES ('NW_CITY_POPULATION_10_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
    VALUES ('NW_CITY_POPULATION_10_REQUIREMENTS', 'NW_REQUIRES_CITY_POPULATION_10');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_INFINITELOOP_GOLD_PER_POP_T2', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER', 'NW_CITY_POPULATION_10_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_INFINITELOOP_GOLD_PER_POP_T2', 'ModifierId', 'MODIFIER_NW_INFINITELOOP_GOLD_PER_POP_T2_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('INFINITELOOPRUNE', 'MODIFIER_NW_INFINITELOOP_GOLD_PER_POP_T1');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('INFINITELOOPRUNE', 'MODIFIER_NW_INFINITELOOP_GOLD_PER_POP_T2');

-- 充能球相生 (ORBSYMBIOSISRUNE): 招募伟人时返还 35% 已花费的伟人点数
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_ORBSYMBIOSIS_GP_REFUND', 'MODIFIER_PLAYER_ADJUST_GREAT_PERSON_POINTS_REFUND_PERCENT');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_ORBSYMBIOSIS_GP_REFUND', 'Amount', '35');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('ORBSYMBIOSISRUNE', 'MODIFIER_NW_ORBSYMBIOSIS_GP_REFUND');

INSERT OR IGNORE INTO Types (Type, Kind) VALUES
    ('UNIT_NW_COSPLAY_MIMIC',            'KIND_UNIT'),
    ('ABILITY_NW_COSPLAY_MIMIC',         'KIND_ABILITY'),
    ('PROMOTION_CLASS_NW_COSPLAY_MIMIC', 'KIND_PROMOTION_CLASS'),
    ('PROMOTION_NW_COSPLAY_MIMIC_C1',    'KIND_PROMOTION'),
    ('PROMOTION_NW_COSPLAY_MIMIC_C2',    'KIND_PROMOTION');

INSERT OR IGNORE INTO Tags (Tag, Vocabulary) VALUES
    ('CLASS_NW_COSPLAY_MIMIC', 'ABILITY_CLASS');

INSERT OR IGNORE INTO TypeTags (Type, Tag) VALUES
    ('UNIT_NW_COSPLAY_MIMIC',    'CLASS_NW_COSPLAY_MIMIC'),
    ('UNIT_NW_COSPLAY_MIMIC',    'CLASS_ALL_ERAS'),
    ('ABILITY_NW_COSPLAY_MIMIC', 'CLASS_NW_COSPLAY_MIMIC');

INSERT OR IGNORE INTO Units (
    UnitType, Name, Description,
    BaseMoves, Cost, BuildCharges, AdvisorType,
    Combat, BaseSightRange, ZoneOfControl,
    Domain, FormationClass, PromotionClass,
    Maintenance, MustPurchase, UseMaxMeleeTrainedStrength
) VALUES (
    'UNIT_NW_COSPLAY_MIMIC',
    'LOC_UNIT_NW_COSPLAY_MIMIC_NAME',
    'LOC_UNIT_NW_COSPLAY_MIMIC_DESCRIPTION',
    3, 0, 0, 'ADVISOR_CONQUEST',
    10, 2, 1,
    'DOMAIN_LAND', 'FORMATION_CLASS_LAND_COMBAT', 'PROMOTION_CLASS_NW_COSPLAY_MIMIC',
    0, 1, 1
);

INSERT OR IGNORE INTO Units_XP2 (UnitType, CanFormMilitaryFormation) VALUES
    ('UNIT_NW_COSPLAY_MIMIC', 0);

INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive) VALUES
    ('ABILITY_NW_COSPLAY_MIMIC',
     'LOC_UNIT_NW_COSPLAY_MIMIC_NAME',
     'LOC_ABILITY_NW_COSPLAY_MIMIC_DESCRIPTION', 0);

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_COSPLAY_ATTACK_PENALTY', 'MODIFIER_UNIT_ADJUST_COMBAT_STRENGTH', 'NW_GLASSCANNON_ATTACK_REQUIREMENTS'),
    ('MODIFIER_NW_COSPLAY_DEFEND_PENALTY', 'MODIFIER_UNIT_ADJUST_COMBAT_STRENGTH', 'NW_GLASSCANNON_DEFEND_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_COSPLAY_ATTACK_PENALTY', 'Amount', '-5'),
    ('MODIFIER_NW_COSPLAY_DEFEND_PENALTY', 'Amount', '-10');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text) VALUES
    ('MODIFIER_NW_COSPLAY_ATTACK_PENALTY', 'Preview', '{1_Amount} 仿生战士攻击战斗力减益'),
    ('MODIFIER_NW_COSPLAY_DEFEND_PENALTY', 'Preview', '{1_Amount} 仿生战士防御战斗力减益');
INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId) VALUES
    ('ABILITY_NW_COSPLAY_MIMIC', 'MODIFIER_NW_COSPLAY_ATTACK_PENALTY'),
    ('ABILITY_NW_COSPLAY_MIMIC', 'MODIFIER_NW_COSPLAY_DEFEND_PENALTY');

INSERT OR IGNORE INTO UnitPromotionClasses (PromotionClassType, Name) VALUES
    ('PROMOTION_CLASS_NW_COSPLAY_MIMIC', 'LOC_UNIT_NW_COSPLAY_MIMIC_NAME');

INSERT OR IGNORE INTO UnitPromotions
    (UnitPromotionType, Name, Description, Level, Specialization, Column, PromotionClass) VALUES
    ('PROMOTION_NW_COSPLAY_MIMIC_C1',
     'LOC_PROMOTION_NW_COSPLAY_MIMIC_C1_NAME',
     'LOC_PROMOTION_NW_COSPLAY_MIMIC_C1_DESCRIPTION',
     1, null, 2, 'PROMOTION_CLASS_NW_COSPLAY_MIMIC'),
    ('PROMOTION_NW_COSPLAY_MIMIC_C2',
     'LOC_PROMOTION_NW_COSPLAY_MIMIC_C2_NAME',
     'LOC_PROMOTION_NW_COSPLAY_MIMIC_C2_DESCRIPTION',
     2, null, 2, 'PROMOTION_CLASS_NW_COSPLAY_MIMIC');

INSERT OR IGNORE INTO UnitPromotionPrereqs (UnitPromotion, PrereqUnitPromotion) VALUES
    ('PROMOTION_NW_COSPLAY_MIMIC_C2', 'PROMOTION_NW_COSPLAY_MIMIC_C1');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent, NewOnly) VALUES
    ('MODIFIER_NW_COSPLAY_C1_GRANT_GOLD', 'MODIFIER_PLAYER_GRANT_YIELD', 1, 1, 0);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_COSPLAY_C1_GRANT_GOLD', 'YieldType', 'YIELD_GOLD'),
    ('MODIFIER_NW_COSPLAY_C1_GRANT_GOLD', 'Amount',    '50'),
    ('MODIFIER_NW_COSPLAY_C1_GRANT_GOLD', 'Scale',     'true');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_COSPLAY_C1_DEFEND_STRENGTH', 'MODIFIER_UNIT_ADJUST_COMBAT_STRENGTH', 'NW_GLASSCANNON_DEFEND_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_COSPLAY_C1_DEFEND_STRENGTH', 'Amount', '5');

INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text) VALUES
    ('MODIFIER_NW_COSPLAY_C1_DEFEND_STRENGTH', 'Preview', '+{1_Amount} 形似防御战斗力增益');

INSERT OR IGNORE INTO UnitPromotionModifiers (UnitPromotionType, ModifierId) VALUES
    ('PROMOTION_NW_COSPLAY_MIMIC_C1', 'MODIFIER_NW_COSPLAY_C1_GRANT_GOLD'),
    ('PROMOTION_NW_COSPLAY_MIMIC_C1', 'MODIFIER_NW_COSPLAY_C1_DEFEND_STRENGTH');

INSERT OR IGNORE INTO Modifiers
    (ModifierId, ModifierType, RunOnce, Permanent, NewOnly, SubjectStackLimit) VALUES
    ('MODIFIER_NW_COSPLAY_C2_GRANT_REPLICA',
     'MODIFIER_SINGLE_CITY_GRANT_UNIT_IN_NEAREST_CITY', 1, 1, 0, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_COSPLAY_C2_GRANT_REPLICA', 'UnitType',            'UNIT_NW_COSPLAY_MIMIC'),
    ('MODIFIER_NW_COSPLAY_C2_GRANT_REPLICA', 'Amount',              '3'),
    ('MODIFIER_NW_COSPLAY_C2_GRANT_REPLICA', 'AllowUniqueOverride', 'false');

INSERT OR IGNORE INTO UnitPromotionModifiers (UnitPromotionType, ModifierId) VALUES
    ('PROMOTION_NW_COSPLAY_MIMIC_C2', 'MODIFIER_NW_COSPLAY_C2_GRANT_REPLICA');

-- COSPLAY (COSPLAYRUNE): 首都赠 1 仿生战士;最终升级时再赠 3 个
INSERT OR IGNORE INTO Modifiers
    (ModifierId, ModifierType, RunOnce, Permanent, NewOnly, SubjectStackLimit) VALUES
    ('MODIFIER_NW_COSPLAY_GRANT_INITIAL_UNIT_EFFECT',
     'MODIFIER_SINGLE_CITY_GRANT_UNIT_IN_CITY', 1, 1, 0, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_COSPLAY_GRANT_INITIAL_UNIT_EFFECT', 'UnitType',            'UNIT_NW_COSPLAY_MIMIC'),
    ('MODIFIER_NW_COSPLAY_GRANT_INITIAL_UNIT_EFFECT', 'Amount',              '1'),
    ('MODIFIER_NW_COSPLAY_GRANT_INITIAL_UNIT_EFFECT', 'AllowUniqueOverride', 'false');

INSERT OR IGNORE INTO Modifiers
    (ModifierId, ModifierType, SubjectRequirementSetId, SubjectStackLimit) VALUES
    ('MODIFIER_NW_COSPLAY_GRANT_INITIAL_UNIT',
     'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER', 'NW_CITY_HAS_BUILDING_PALACE', 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_COSPLAY_GRANT_INITIAL_UNIT', 'ModifierId', 'MODIFIER_NW_COSPLAY_GRANT_INITIAL_UNIT_EFFECT');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('COSPLAYRUNE', 'MODIFIER_NW_COSPLAY_GRANT_INITIAL_UNIT');

-- 仿生模仿 (MIMICRUNE): 空 Marker - 标记非占位 + set PROPERTY_NW_HAIKESI_MIMIC=1 标记已触发能力选择
-- 实际效果由 Haikesi_ApplyLuaEffect 的 MIMICRUNE 分支处理（Gameplay 层抽10项能力 + 弹独立选择UI）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_MIMIC_MARKER', 'MODIFIER_PLAYER_ADJUST_PROPERTY');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_MIMIC_MARKER', 'Key',    'PROPERTY_NW_HAIKESI_MIMIC'),
    ('MODIFIER_NW_MIMIC_MARKER', 'Amount', 1);
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('MIMICRUNE', 'MODIFIER_NW_MIMIC_MARKER');

-- 港口使节 (DUALWIELDRUNE): 每个 U型港 +1 使者
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_COTHON_ENVOY', 'MODIFIER_NW_PLAYER_GRANT_INFLUENCE_TOKEN', 'NW_DISTRICT_IS_DISTRICT_COTHON');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_COTHON_ENVOY', 'Amount', '1');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('DUALWIELDRUNE', 'MODIFIER_NW_COTHON_ENVOY');

-- 同业公会改组 (EXPLOSIONARTRUNE): 商业同业公会前置降至写作;相邻生产力加成额外提供等额金币
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_HANSA_UNLOCK_WRITING', 'MODIFIER_PLAYER_ADJUST_DISTRICT_UNLOCK');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_HANSA_UNLOCK_WRITING', 'DistrictType', 'DISTRICT_HANSA'),
    ('MODIFIER_NW_HANSA_UNLOCK_WRITING', 'TechType',     'TECH_WRITING');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_HANSA_ADJACENCY_GOLD', 'MODIFIER_PLAYER_DISTRICTS_ADJUST_YIELD_BASED_ON_ADJACENCY_BONUS', 'NW_DISTRICT_IS_DISTRICT_HANSA');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_HANSA_ADJACENCY_GOLD', 'YieldTypeToMirror', 'YIELD_PRODUCTION'),
    ('MODIFIER_NW_HANSA_ADJACENCY_GOLD', 'YieldTypeToGrant',  'YIELD_GOLD');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('EXPLOSIONARTRUNE', 'MODIFIER_NW_HANSA_UNLOCK_WRITING'),
    ('EXPLOSIONARTRUNE', 'MODIFIER_NW_HANSA_ADJACENCY_GOLD');

-- 书院联书 (FLYINGKICKRUNE): 书院为相邻 owner 区域所在城市赠图书馆/大学(大学需科学理论)
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQUIRES_DISTRICT_IS_SEOWON', 'REQUIREMENT_DISTRICT_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQUIRES_DISTRICT_IS_SEOWON', 'DistrictType', 'DISTRICT_SEOWON');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQUIRES_PLOT_ADJACENT_TO_OWNER', 'REQUIREMENT_PLOT_ADJACENT_TO_OWNER');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES
    ('NW_REQUIRES_PLOT_ADJACENT_TO_OWNER', 'MinDistance', '1'),
    ('NW_REQUIRES_PLOT_ADJACENT_TO_OWNER', 'MaxDistance', '1');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES ('NW_SEOWON_ADJACENT_TO_OWNER', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES
    ('NW_SEOWON_ADJACENT_TO_OWNER', 'NW_REQUIRES_DISTRICT_IS_SEOWON'),
    ('NW_SEOWON_ADJACENT_TO_OWNER', 'NW_REQUIRES_PLOT_ADJACENT_TO_OWNER');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_SEOWON_GRANT_LIBRARY', 'MODIFIER_SINGLE_CITY_GRANT_BUILDING_IN_CITY_IGNORE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SEOWON_GRANT_LIBRARY', 'BuildingType', 'BUILDING_LIBRARY');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_SEOWON_GRANT_UNIVERSITY', 'MODIFIER_SINGLE_CITY_GRANT_BUILDING_IN_CITY_IGNORE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SEOWON_GRANT_UNIVERSITY', 'BuildingType', 'BUILDING_UNIVERSITY');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_SEOWON_ATTACH_LIBRARY', 'MODIFIER_NW_PLAYER_DISTRICTS_ATTACH_MODIFIER', 'NW_SEOWON_ADJACENT_TO_OWNER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SEOWON_ATTACH_LIBRARY', 'ModifierId', 'MODIFIER_NW_SEOWON_GRANT_LIBRARY');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_SEOWON_ATTACH_UNIVERSITY', 'MODIFIER_NW_PLAYER_DISTRICTS_ATTACH_MODIFIER',     'NW_PLAYER_HAS_TECH_SCIENTIFIC_THEORY',     'NW_SEOWON_ADJACENT_TO_OWNER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SEOWON_ATTACH_UNIVERSITY', 'ModifierId', 'MODIFIER_NW_SEOWON_GRANT_UNIVERSITY');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_SEOWON_ATTACH_LIBRARY_ATTACH', 'MODIFIER_NW_PLAYER_DISTRICTS_ATTACH_MODIFIER', 'NW_DISTRICT_IS_DISTRICT_SEOWON');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SEOWON_ATTACH_LIBRARY_ATTACH', 'ModifierId', 'MODIFIER_NW_SEOWON_ATTACH_LIBRARY');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_SEOWON_ATTACH_UNIVERSITY_ATTACH', 'MODIFIER_NW_PLAYER_DISTRICTS_ATTACH_MODIFIER', 'NW_DISTRICT_IS_DISTRICT_SEOWON');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_SEOWON_ATTACH_UNIVERSITY_ATTACH', 'ModifierId', 'MODIFIER_NW_SEOWON_ATTACH_UNIVERSITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('FLYINGKICKRUNE', 'MODIFIER_NW_SEOWON_ATTACH_LIBRARY_ATTACH'),
    ('FLYINGKICKRUNE', 'MODIFIER_NW_SEOWON_ATTACH_UNIVERSITY_ATTACH');

-- 浴场 (CANTTOUCHTHISRUNE): 每个浴场 +2 金币;浴场格上单位回合开始完全恢复生命值
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_BATH_GOLD', 'MODIFIER_PLAYER_DISTRICTS_ADJUST_YIELD_CHANGE', 'NW_DISTRICT_IS_DISTRICT_BATH');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_BATH_GOLD', 'Amount', '2'),
    ('MODIFIER_NW_BATH_GOLD', 'YieldType', 'YIELD_GOLD');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES
    ('NW_REQUIRES_BATH_UNIT_ON_OWNER_PLOT', 'REQUIREMENT_PLOT_ADJACENT_TO_OWNER');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES
    ('NW_REQUIRES_BATH_UNIT_ON_OWNER_PLOT', 'MinDistance', '0'),
    ('NW_REQUIRES_BATH_UNIT_ON_OWNER_PLOT', 'MaxDistance', '0');
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES
    ('NW_BATH_UNIT_ON_OWNER_PLOT_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES
    ('NW_BATH_UNIT_ON_OWNER_PLOT_REQUIREMENTS', 'NW_REQUIRES_BATH_UNIT_ON_OWNER_PLOT');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId) VALUES
    ('MODIFIER_NW_BATH_HEAL_UNIT', 'MODIFIER_PLAYER_UNIT_ADJUST_HEAL', 'ON_TURN_STARTED');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_BATH_HEAL_UNIT', 'Amount', '100');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_BATH_ATTACH_HEAL_TO_UNITS', 'MODIFIER_PLAYER_UNITS_ATTACH_MODIFIER',
     'NW_BATH_UNIT_ON_OWNER_PLOT_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_BATH_ATTACH_HEAL_TO_UNITS', 'ModifierId', 'MODIFIER_NW_BATH_HEAL_UNIT');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_BATH_ATTACH_HEAL_FROM_DISTRICT', 'MODIFIER_NW_PLAYER_DISTRICTS_ATTACH_MODIFIER', 'NW_DISTRICT_IS_DISTRICT_BATH');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_BATH_ATTACH_HEAL_FROM_DISTRICT', 'ModifierId', 'MODIFIER_NW_BATH_ATTACH_HEAL_TO_UNITS');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('CANTTOUCHTHISRUNE', 'MODIFIER_NW_BATH_GOLD'),
    ('CANTTOUCHTHISRUNE', 'MODIFIER_NW_BATH_ATTACH_HEAL_FROM_DISTRICT');

-- 街头狂欢节 (GHOSTFORMRUNE): 拥有街头狂欢节的城市 -4 金币,但额外建造一个区域
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_STREET_CARNIVAL_GOLD_PENALTY_CITY', 'MODIFIER_SINGLE_CITY_ADJUST_YIELD_CHANGE'),
    ('MODIFIER_NW_STREET_CARNIVAL_EXTRA_DISTRICT_CITY', 'MODIFIER_SINGLE_CITY_EXTRA_DISTRICT');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_STREET_CARNIVAL_GOLD_PENALTY_CITY', 'Amount', '-4'),
    ('MODIFIER_NW_STREET_CARNIVAL_GOLD_PENALTY_CITY', 'YieldType', 'YIELD_GOLD'),
    ('MODIFIER_NW_STREET_CARNIVAL_EXTRA_DISTRICT_CITY', 'Amount', '1');
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_STREET_CARNIVAL_GOLD_PENALTY', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER', 'NW_CITY_HAS_DISTRICT_STREET_CARNIVAL'),
    ('MODIFIER_NW_STREET_CARNIVAL_EXTRA_DISTRICT', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER', 'NW_CITY_HAS_DISTRICT_STREET_CARNIVAL');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_STREET_CARNIVAL_GOLD_PENALTY', 'ModifierId', 'MODIFIER_NW_STREET_CARNIVAL_GOLD_PENALTY_CITY'),
    ('MODIFIER_NW_STREET_CARNIVAL_EXTRA_DISTRICT', 'ModifierId', 'MODIFIER_NW_STREET_CARNIVAL_EXTRA_DISTRICT_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('GHOSTFORMRUNE', 'MODIFIER_NW_STREET_CARNIVAL_GOLD_PENALTY'),
    ('GHOSTFORMRUNE', 'MODIFIER_NW_STREET_CARNIVAL_EXTRA_DISTRICT');

-- 伊坎达 (GIANTSLAYERRUNE): 拥有伊坎达的城市 +18% 生产力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_IKANDA_PRODUCTION_CITY', 'MODIFIER_SINGLE_CITY_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_IKANDA_PRODUCTION_CITY', 'Amount', '18'),
    ('MODIFIER_NW_IKANDA_PRODUCTION_CITY', 'YieldType', 'YIELD_PRODUCTION');
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_IKANDA_PRODUCTION', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER', 'NW_CITY_HAS_DISTRICT_IKANDA');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_IKANDA_PRODUCTION', 'ModifierId', 'MODIFIER_NW_IKANDA_PRODUCTION_CITY');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('GIANTSLAYERRUNE', 'MODIFIER_NW_IKANDA_PRODUCTION');

-- 最万用的瞄准镜 (MOSTUNIVERSALSCOPERUNE): 站于丘陵的远程单位 +1 射程
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQUIRES_SCOPE_UNIT_IS_RANGED', 'REQUIREMENT_UNIT_PROMOTION_CLASS_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES ('NW_REQUIRES_SCOPE_UNIT_IS_RANGED', 'UnitPromotionClass', 'PROMOTION_CLASS_RANGED');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQUIRES_SCOPE_UNIT_ON_HILLS', 'REQUIREMENT_PLOT_IS_HILLS');
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES ('NW_SCOPE_UNIT_IS_RANGED_ON_HILLS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_SCOPE_UNIT_IS_RANGED_ON_HILLS', 'NW_REQUIRES_SCOPE_UNIT_IS_RANGED');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_SCOPE_UNIT_IS_RANGED_ON_HILLS', 'NW_REQUIRES_SCOPE_UNIT_ON_HILLS');
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES ('MODIFIER_NW_SCOPE_RANGE', 'MODIFIER_PLAYER_UNITS_ADJUST_ATTACK_RANGE', 'NW_SCOPE_UNIT_IS_RANGED_ON_HILLS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_SCOPE_RANGE', 'Amount', '1');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('MOSTUNIVERSALSCOPERUNE', 'MODIFIER_NW_SCOPE_RANGE');

-- 升级：拉夫拉修道院 (LAVRAUPGRADERUNE): 拉夫拉的信仰相邻加成提供生产力
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES
    ('NW_REQUIRES_LAVRA_PLOT_IS_LAVRA', 'REQUIREMENT_PLOT_DISTRICT_TYPE_MATCHES');
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES
    ('NW_REQUIRES_LAVRA_PLOT_IS_LAVRA', 'DistrictType', 'DISTRICT_LAVRA');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES
    ('NW_LAVRA_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES
    ('NW_LAVRA_REQUIREMENTS', 'NW_REQUIRES_LAVRA_PLOT_IS_LAVRA');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_LAVRA_ADJACENCY_PRODUCTION',
     'MODIFIER_PLAYER_DISTRICTS_ADJUST_YIELD_BASED_ON_ADJACENCY_BONUS',
     'NW_LAVRA_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LAVRA_ADJACENCY_PRODUCTION', 'YieldTypeToMirror', 'YIELD_FAITH');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LAVRA_ADJACENCY_PRODUCTION', 'YieldTypeToGrant', 'YIELD_PRODUCTION');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('LAVRAUPGRADERUNE', 'MODIFIER_NW_LAVRA_ADJACENCY_PRODUCTION');
-- 坚壁清野 (GROUNDEDRUNE): 位于己方领土的非队友单位 -1 移动力、-1 射程
-- 机制: ALL_UNITS_GRANT_ABILITY 给符合 SubjectReqSet 的单位授 ABILITY_NW_SCORCHED_EARTH
--   Ability 挂两条 debuff modifier(MOVEMENT/RANGE -1)；过滤全在 GRANT_ABILITY 的 SubjectReqSet
--   ① UNIT_IN_OWNER_TERRITORY: 单位位于 modifier owner(玩家)领土
--   ② PLAYER_IS_TEAM_MEMBER Inverse=1: 非同队（排除自己与队友）
-- 参考: EVEREST_ADJACENT_UNITS_GRANT_ABILITY（ALL_UNITS_GRANT_ABILITY 范式）/ BIGKNIFE（Ability 挂 debuff）
-- 注: 射程 -1 原版无负值先例，待进游戏验证；移动力 -1 可靠
INSERT OR IGNORE INTO Types (Type, Kind) VALUES ('ABILITY_NW_SCORCHED_EARTH', 'KIND_ABILITY');
INSERT OR IGNORE INTO TypeTags (Type, Tag) VALUES ('ABILITY_NW_SCORCHED_EARTH', 'CLASS_ALL_COMBAT_UNITS');
INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive) VALUES ('ABILITY_NW_SCORCHED_EARTH', 'LOC_HAIKESI_RELIC_GROUNDEDRUNE_NAME', 'LOC_HAIKESI_RELIC_GROUNDEDRUNE_DESCRIPTION', 1);

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES ('MODIFIER_NW_SCORCHED_MOVEMENT', 'MODIFIER_PLAYER_UNIT_ADJUST_MOVEMENT');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_SCORCHED_MOVEMENT', 'Amount', '-1');
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES ('MODIFIER_NW_SCORCHED_RANGE', 'MODIFIER_UNIT_ADJUST_ATTACK_RANGE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_SCORCHED_RANGE', 'Amount', '-1');
INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId) VALUES ('ABILITY_NW_SCORCHED_EARTH', 'MODIFIER_NW_SCORCHED_MOVEMENT');
INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId) VALUES ('ABILITY_NW_SCORCHED_EARTH', 'MODIFIER_NW_SCORCHED_RANGE');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES ('NW_REQUIRES_SCORCHED_IN_OWNER_TERRITORY', 'REQUIREMENT_UNIT_IN_OWNER_TERRITORY');
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType, Inverse) VALUES ('NW_REQUIRES_SCORCHED_NOT_TEAM_MEMBER', 'REQUIREMENT_PLAYER_IS_TEAM_MEMBER', 1);
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES ('NW_SCORCHED_TARGET_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_SCORCHED_TARGET_REQUIREMENTS', 'NW_REQUIRES_SCORCHED_IN_OWNER_TERRITORY');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES ('NW_SCORCHED_TARGET_REQUIREMENTS', 'NW_REQUIRES_SCORCHED_NOT_TEAM_MEMBER');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES ('MODIFIER_NW_SCORCHED_GRANT', 'MODIFIER_ALL_UNITS_GRANT_ABILITY', 'NW_SCORCHED_TARGET_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES ('MODIFIER_NW_SCORCHED_GRANT', 'AbilityType', 'ABILITY_NW_SCORCHED_EARTH');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES ('GROUNDEDRUNE', 'MODIFIER_NW_SCORCHED_GRANT');

-- ===========================================================================
-- 全能龙魂 (OMNIDRAGONSOULRUNE): 所有单位恢复时额外回血+1、防御时+1战斗力、移速+1
-- ===========================================================================

-- 效果 1：所有单位恢复时额外回血 +1
-- 参考活力再生 (LIFESPRINGRUNE) 的写法：通过 Ability 授予，Ability 挂 heal modifier
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
    ('ABILITY_NW_OMNIDRAGON_HEAL', 'KIND_ABILITY');

INSERT OR IGNORE INTO TypeTags (Type, Tag) VALUES
    ('ABILITY_NW_OMNIDRAGON_HEAL', 'CLASS_ALL_COMBAT_UNITS');

INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive, ShowFloatTextWhenEarned) VALUES
    ('ABILITY_NW_OMNIDRAGON_HEAL',
     'LOC_ABILITY_NW_OMNIDRAGON_HEAL_NAME',
     'LOC_ABILITY_NW_OMNIDRAGON_HEAL_DESCRIPTION',
     1, 1);

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_OMNIDRAGON_HEAL_EVERYWHERE', 'MODIFIER_PLAYER_UNIT_ADJUST_HEAL_PER_TURN');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_OMNIDRAGON_HEAL_EVERYWHERE', 'Type', 'ALL'),
    ('MODIFIER_NW_OMNIDRAGON_HEAL_EVERYWHERE', 'Amount', '2');

INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId) VALUES
    ('ABILITY_NW_OMNIDRAGON_HEAL', 'MODIFIER_NW_OMNIDRAGON_HEAL_EVERYWHERE');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_OMNIDRAGON_HEAL_GRANT', 'MODIFIER_PLAYER_UNITS_GRANT_ABILITY');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_OMNIDRAGON_HEAL_GRANT', 'AbilityType', 'ABILITY_NW_OMNIDRAGON_HEAL');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('OMNIDRAGONSOULRUNE', 'MODIFIER_NW_OMNIDRAGON_HEAL_GRANT');

-- 效果 2：防御时 +1 战斗力
-- 复用玻璃大炮的防御需求集 NW_GLASSCANNON_DEFEND_REQUIREMENTS
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_OMNIDRAGON_DEFEND_COMBAT',
            'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH',
            'NW_GLASSCANNON_DEFEND_REQUIREMENTS');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_OMNIDRAGON_DEFEND_COMBAT', 'Amount', '1');

INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text)
    VALUES ('MODIFIER_NW_OMNIDRAGON_DEFEND_COMBAT', 'Preview', '+{1_Amount} 全能龙魂防御战斗力');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('OMNIDRAGONSOULRUNE', 'MODIFIER_NW_OMNIDRAGON_DEFEND_COMBAT');

-- 效果 3：所有单位 +1 移动力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_OMNIDRAGON_MOVEMENT', 'MODIFIER_PLAYER_UNITS_ADJUST_MOVEMENT');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_OMNIDRAGON_MOVEMENT', 'Amount', '1');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('OMNIDRAGONSOULRUNE', 'MODIFIER_NW_OMNIDRAGON_MOVEMENT');

-- 1. 单城住房 Modifier（使用更可靠的 BUILDING_HOUSING 类型）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_OMNIDRAGON_HOUSING_CITY', 'MODIFIER_SINGLE_CITY_ADJUST_BUILDING_HOUSING');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_OMNIDRAGON_HOUSING_CITY', 'Amount', '1');

-- 2. 附着 Modifier：把单城住房效果附着到玩家所有城市（含后续新城）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_OMNIDRAGON_HOUSING', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_OMNIDRAGON_HOUSING', 'ModifierId', 'MODIFIER_NW_OMNIDRAGON_HOUSING_CITY');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('OMNIDRAGONSOULRUNE', 'MODIFIER_NW_OMNIDRAGON_HOUSING');

-- 效果 5：所有城市 +1 宜居度
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_OMNIDRAGON_AMENITY', 'MODIFIER_PLAYER_CITIES_ADJUST_TRAIT_AMENITY');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_OMNIDRAGON_AMENITY', 'Amount', '1');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('OMNIDRAGONSOULRUNE', 'MODIFIER_NW_OMNIDRAGON_AMENITY');

-- 效果 6：全局 +1 金币（玩家层级，非每城）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_OMNIDRAGON_GLOBAL_GOLD', 'MODIFIER_PLAYER_ADJUST_YIELD_CHANGE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_OMNIDRAGON_GLOBAL_GOLD', 'YieldType', 'YIELD_GOLD'),
    ('MODIFIER_NW_OMNIDRAGON_GLOBAL_GOLD', 'Amount', '1');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('OMNIDRAGONSOULRUNE', 'MODIFIER_NW_OMNIDRAGON_GLOBAL_GOLD');

-- 效果 7：全局 +1 信仰
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_OMNIDRAGON_GLOBAL_FAITH', 'MODIFIER_PLAYER_ADJUST_YIELD_CHANGE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_OMNIDRAGON_GLOBAL_FAITH', 'YieldType', 'YIELD_FAITH'),
    ('MODIFIER_NW_OMNIDRAGON_GLOBAL_FAITH', 'Amount', '1');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('OMNIDRAGONSOULRUNE', 'MODIFIER_NW_OMNIDRAGON_GLOBAL_FAITH');

-- 效果 8：全局 +1 文化
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_OMNIDRAGON_GLOBAL_CULTURE', 'MODIFIER_PLAYER_ADJUST_YIELD_CHANGE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_OMNIDRAGON_GLOBAL_CULTURE', 'YieldType', 'YIELD_CULTURE'),
    ('MODIFIER_NW_OMNIDRAGON_GLOBAL_CULTURE', 'Amount', '1');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('OMNIDRAGONSOULRUNE', 'MODIFIER_NW_OMNIDRAGON_GLOBAL_CULTURE');

-- 效果 9：全局 +1 科技
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_OMNIDRAGON_GLOBAL_SCIENCE', 'MODIFIER_PLAYER_ADJUST_YIELD_CHANGE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_OMNIDRAGON_GLOBAL_SCIENCE', 'YieldType', 'YIELD_SCIENCE'),
    ('MODIFIER_NW_OMNIDRAGON_GLOBAL_SCIENCE', 'Amount', '1');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('OMNIDRAGONSOULRUNE', 'MODIFIER_NW_OMNIDRAGON_GLOBAL_SCIENCE');

-- ===========================================================================
-- 宿敌之舞：德与法 (SUNDICHORDRUNE)
--   效果1：所有城市额外 +1 区域位
--   效果2：建造奇观 +20% 生产力
-- ===========================================================================

-- ---------- 效果1：所有城市额外 +1 区域位 ----------
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
    VALUES ('MODIFIER_NW_SUNDICHORD_EXTRA_DISTRICT_CITY', 'MODIFIER_SINGLE_CITY_EXTRA_DISTRICT', 1, 1);
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUNDICHORD_EXTRA_DISTRICT_CITY', 'Amount', '1');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_SUNDICHORD_EXTRA_DISTRICT', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUNDICHORD_EXTRA_DISTRICT', 'ModifierId', 'MODIFIER_NW_SUNDICHORD_EXTRA_DISTRICT_CITY');

-- ---------- 效果2：建造奇观 +20% 生产力 ----------
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_SUNDICHORD_WONDER', 'MODIFIER_PLAYER_CITIES_ADJUST_WONDER_PRODUCTION');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_SUNDICHORD_WONDER', 'Amount', '20');

-- ---------- 绑定到海克斯 ----------
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('SUNDICHORDRUNE', 'MODIFIER_NW_SUNDICHORD_EXTRA_DISTRICT'),
    ('SUNDICHORDRUNE', 'MODIFIER_NW_SUNDICHORD_WONDER');

-- ===========================================================================
-- 穿针引线 (CHUANZHENYINXIANRUNE): 所有城市 +2 生产力（固定值）
-- ===========================================================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_CHUANZHEN_PRODUCTION', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_CHUANZHEN_PRODUCTION', 'Amount', '2'),
    ('MODIFIER_NW_CHUANZHEN_PRODUCTION', 'YieldType', 'YIELD_PRODUCTION');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('CHUANZHENYINXIANRUNE', 'MODIFIER_NW_CHUANZHEN_PRODUCTION');

-- ===========================================================================
-- 感受然神的文化吧！ (RANSHENWENHUARUNE): 所有城市 +3 文化（固定值）
-- ===========================================================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_RANSHEN_CULTURE', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_RANSHEN_CULTURE', 'Amount', '3'),
    ('MODIFIER_NW_RANSHEN_CULTURE', 'YieldType', 'YIELD_CULTURE');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('RANSHENWENHUARUNE', 'MODIFIER_NW_RANSHEN_CULTURE');

-- ===========================================================================
-- 纵横联合（ALLIANCEWEAVERRUNE）— 仅 Modifier 层
-- 效果一：不满产生量 -10%（单次固定倍率）
-- 效果二：所有 AI 对持卡人类玩家关系 +10（单次固定值）
-- ===========================================================================

-- 效果一：不满减少 10%
INSERT OR REPLACE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_ALLIANCEWEAVER_GRIEVANCES', 'MODIFIER_PLAYER_ADJUST_GRIEVANCE_MULTIPLIER');
INSERT OR REPLACE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ALLIANCEWEAVER_GRIEVANCES', 'Amount', '-10');

-- 效果二：所有 AI 对持卡人类 +10 关系（外层 Attach + 内层关系修正）
INSERT OR REPLACE INTO Modifiers
    (ModifierId, ModifierType, OwnerRequirementSetId, SubjectRequirementSetId)
VALUES
    ('MODIFIER_NW_ALLIANCEWEAVER_AI_RELATION_ATTACH',
     'MODIFIER_ALL_PLAYERS_ATTACH_MODIFIER', 'PLAYER_IS_HUMAN', 'PLAYER_IS_AI'),
    ('MODIFIER_NW_ALLIANCEWEAVER_AI_RELATION',
     'MODIFIER_PLAYER_DIPLOMACY_SIMPLE_MODIFIER', NULL, 'PLAYER_IS_HUMAN');

INSERT OR REPLACE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_ALLIANCEWEAVER_AI_RELATION_ATTACH', 'ModifierId', 'MODIFIER_NW_ALLIANCEWEAVER_AI_RELATION'),
    ('MODIFIER_NW_ALLIANCEWEAVER_AI_RELATION', 'InitialValue', '10'),
    ('MODIFIER_NW_ALLIANCEWEAVER_AI_RELATION', 'SimpleModifierDescription', 'LOC_HAIKESI_ALLIANCEWEAVER_RELATIONSHIP');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('ALLIANCEWEAVERRUNE', 'MODIFIER_NW_ALLIANCEWEAVER_GRIEVANCES'),
    ('ALLIANCEWEAVERRUNE', 'MODIFIER_NW_ALLIANCEWEAVER_AI_RELATION_ATTACH');

-- ===========================================================================
-- 信仰飞升系列：圣地的信仰相邻加成，额外提供等额的其他产出
-- 参考：米凯尔的祝福、然神の祝福
-- ===========================================================================

-- 1. 信仰飞升·职业道德 (XINYANGFEISHENG_ZHIEYEDAODE): 圣地信仰相邻 → 生产力
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_XINYANG_ZHIEYEDAODE_PRODUCTION',
            'MODIFIER_NW_PLAYER_DISTRICTS_ADJUST_YIELD_BASED_ON_ADJACENCY_BONUS',
            'DISTRICT_IS_HOLY_SITE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XINYANG_ZHIEYEDAODE_PRODUCTION', 'YieldTypeToMirror', 'YIELD_FAITH');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XINYANG_ZHIEYEDAODE_PRODUCTION', 'YieldTypeToGrant', 'YIELD_PRODUCTION');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('XINYANGFEISHENG_ZHIEYEDAODE', 'MODIFIER_NW_XINYANG_ZHIEYEDAODE_PRODUCTION');

-- 2. 信仰飞升·科研准则 (XINYANGFEISHENG_KEYANZHUNZE): 圣地信仰相邻 → 科技
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_XINYANG_KEYANZHUNZE_SCIENCE',
            'MODIFIER_NW_PLAYER_DISTRICTS_ADJUST_YIELD_BASED_ON_ADJACENCY_BONUS',
            'DISTRICT_IS_HOLY_SITE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XINYANG_KEYANZHUNZE_SCIENCE', 'YieldTypeToMirror', 'YIELD_FAITH');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XINYANG_KEYANZHUNZE_SCIENCE', 'YieldTypeToGrant', 'YIELD_SCIENCE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('XINYANGFEISHENG_KEYANZHUNZE', 'MODIFIER_NW_XINYANG_KEYANZHUNZE_SCIENCE');

-- 3. 信仰飞升·合唱圣歌 (XINYANGFEISHENG_HECHANGSHENGGE): 圣地信仰相邻 → 文化
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_XINYANG_HECHANGSHENGGE_CULTURE',
            'MODIFIER_NW_PLAYER_DISTRICTS_ADJUST_YIELD_BASED_ON_ADJACENCY_BONUS',
            'DISTRICT_IS_HOLY_SITE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XINYANG_HECHANGSHENGGE_CULTURE', 'YieldTypeToMirror', 'YIELD_FAITH');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XINYANG_HECHANGSHENGGE_CULTURE', 'YieldTypeToGrant', 'YIELD_CULTURE');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('XINYANGFEISHENG_HECHANGSHENGGE', 'MODIFIER_NW_XINYANG_HECHANGSHENGGE_CULTURE');

-- ============================================
-- 珍妮织布机 (ZHENNIWEAVER)
-- 效果 1：工业区相邻生产力 → 金币（1:1）
-- 效果 2：所有城市金币产出 +2%
-- ============================================

-- 效果 1：工业区相邻生产力按 1:1 转换为额外金币
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
    VALUES ('MODIFIER_NW_ZHENNI_IZ_GOLD',
            'MODIFIER_NW_PLAYER_DISTRICTS_ADJUST_YIELD_BASED_ON_ADJACENCY_BONUS',
            'DISTRICT_IS_INDUSTRIAL_ZONE');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ZHENNI_IZ_GOLD', 'YieldTypeToMirror', 'YIELD_PRODUCTION');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ZHENNI_IZ_GOLD', 'YieldTypeToGrant', 'YIELD_GOLD');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('ZHENNIWEAVER', 'MODIFIER_NW_ZHENNI_IZ_GOLD');

-- 效果 2：所有城市金币产出 +2%
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_ZHENNI_CITY_GOLD_PCT',
            'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ZHENNI_CITY_GOLD_PCT', 'Amount', '2');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_ZHENNI_CITY_GOLD_PCT', 'YieldType', 'YIELD_GOLD');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('ZHENNIWEAVER', 'MODIFIER_NW_ZHENNI_CITY_GOLD_PCT');
-- ===========================================================================
-- 利滚利 (COMPOUNDINTERESTRUNE): 每回合获得国库 4% 金币利息
-- 参考夜鹰（Owls of Minerva）4 级效果 MODIFIER_PLAYER_ADJUST_GOLD_INTEREST_PERCENT（Percent=3）
-- ===========================================================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_COMPOUNDINTEREST_GOLD', 'MODIFIER_PLAYER_ADJUST_GOLD_INTEREST_PERCENT');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_COMPOUNDINTEREST_GOLD', 'Percent', '4');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('COMPOUNDINTERESTRUNE', 'MODIFIER_NW_COMPOUNDINTEREST_GOLD');

-- ============================================
-- 吸血习性 (XIXUEXIXINGRUNE): 击杀单位时恢复生命值
-- 直接复用斯基泰 Ability（ABILITY_TOMYRIS_HEAL_AFTER_DEFEATING_UNIT）
-- ============================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_XIXUE_GRANT_TOMYRIS_HEAL', 'MODIFIER_PLAYER_UNITS_GRANT_ABILITY');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_XIXUE_GRANT_TOMYRIS_HEAL', 'AbilityType', 'ABILITY_TOMYRIS_HEAL_AFTER_DEFEATING_UNIT');
--  定义移动力惩罚
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) 
    VALUES ('MODIFIER_NW_XIXUE_MOVEMENT_PENALTY', 'MODIFIER_PLAYER_UNITS_ADJUST_MOVEMENT');
    
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) 
    VALUES ('MODIFIER_NW_XIXUE_MOVEMENT_PENALTY', 'Amount', '-1');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('XIXUEXIXINGRUNE', 'MODIFIER_NW_XIXUE_GRANT_TOMYRIS_HEAL');
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) 
    VALUES ('XIXUEXIXINGRUNE', 'MODIFIER_NW_XIXUE_MOVEMENT_PENALTY');

-- ===========================================================================
-- 项目加速 (PROJECTBOOSTRUNE): 所有城市进行项目时 +20% 生产力
-- 复用香港宗主国 ModifierType，新建无条件版本（去掉 PLAYER_IS_SUZERAIN）
-- ===========================================================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
    VALUES ('MODIFIER_NW_PROJECT_PRODUCTION', 'MODIFIER_PLAYER_CITIES_ADJUST_ALL_PROJECTS_PRODUCTION');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
    VALUES ('MODIFIER_NW_PROJECT_PRODUCTION', 'Amount', '20');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId)
    VALUES ('PROJECTBOOSTRUNE', 'MODIFIER_NW_PROJECT_PRODUCTION');

-- ===========================================================================
-- 轮回绝境 (LUNHUIJUEJINGRUNE): 彩蛋海克斯
-- 效果：
--   1. 所有城市科技/文化/金币/粮食/生产力 +100%
--   2. 所有城市 +20 科技/文化/金币/粮食/生产力（固定值）
--   3. 获得三个信仰飞升海克斯效果
--   4. 所有军事单位 +5 移动力、+20 进攻、+20 防御
--   5. 建造奇观 +200% 生产力
--   6. 所有城市自动获得集市/凯旋门/坎儿井/工官/纪念碑/水磨
-- ===========================================================================

-- --- 1. 所有城市产出 +100% ---
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_LUNHUI_SCIENCE_PCT',    'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER'),
    ('MODIFIER_NW_LUNHUI_CULTURE_PCT',    'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER'),
    ('MODIFIER_NW_LUNHUI_GOLD_PCT',       'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER'),
    ('MODIFIER_NW_LUNHUI_FOOD_PCT',       'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER'),
    ('MODIFIER_NW_LUNHUI_PRODUCTION_PCT', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LUNHUI_SCIENCE_PCT',    'Amount', '100'), ('MODIFIER_NW_LUNHUI_SCIENCE_PCT',    'YieldType', 'YIELD_SCIENCE'),
    ('MODIFIER_NW_LUNHUI_CULTURE_PCT',    'Amount', '100'), ('MODIFIER_NW_LUNHUI_CULTURE_PCT',    'YieldType', 'YIELD_CULTURE'),
    ('MODIFIER_NW_LUNHUI_GOLD_PCT',       'Amount', '100'), ('MODIFIER_NW_LUNHUI_GOLD_PCT',       'YieldType', 'YIELD_GOLD'),
    ('MODIFIER_NW_LUNHUI_FOOD_PCT',       'Amount', '100'), ('MODIFIER_NW_LUNHUI_FOOD_PCT',       'YieldType', 'YIELD_FOOD'),
    ('MODIFIER_NW_LUNHUI_PRODUCTION_PCT', 'Amount', '100'), ('MODIFIER_NW_LUNHUI_PRODUCTION_PCT', 'YieldType', 'YIELD_PRODUCTION');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_SCIENCE_PCT'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_CULTURE_PCT'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_GOLD_PCT'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_FOOD_PCT'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_PRODUCTION_PCT');

-- --- 2. 所有城市 +20 各产出（固定值） ---
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_LUNHUI_SCIENCE_FLAT',    'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE'),
    ('MODIFIER_NW_LUNHUI_CULTURE_FLAT',    'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE'),
    ('MODIFIER_NW_LUNHUI_GOLD_FLAT',       'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE'),
    ('MODIFIER_NW_LUNHUI_FOOD_FLAT',       'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE'),
    ('MODIFIER_NW_LUNHUI_PRODUCTION_FLAT', 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LUNHUI_SCIENCE_FLAT',    'Amount', '20'), ('MODIFIER_NW_LUNHUI_SCIENCE_FLAT',    'YieldType', 'YIELD_SCIENCE'),
    ('MODIFIER_NW_LUNHUI_CULTURE_FLAT',    'Amount', '20'), ('MODIFIER_NW_LUNHUI_CULTURE_FLAT',    'YieldType', 'YIELD_CULTURE'),
    ('MODIFIER_NW_LUNHUI_GOLD_FLAT',       'Amount', '20'), ('MODIFIER_NW_LUNHUI_GOLD_FLAT',       'YieldType', 'YIELD_GOLD'),
    ('MODIFIER_NW_LUNHUI_FOOD_FLAT',       'Amount', '20'), ('MODIFIER_NW_LUNHUI_FOOD_FLAT',       'YieldType', 'YIELD_FOOD'),
    ('MODIFIER_NW_LUNHUI_PRODUCTION_FLAT', 'Amount', '20'), ('MODIFIER_NW_LUNHUI_PRODUCTION_FLAT', 'YieldType', 'YIELD_PRODUCTION');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_SCIENCE_FLAT'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_CULTURE_FLAT'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_GOLD_FLAT'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_FOOD_FLAT'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_PRODUCTION_FLAT');

-- --- 3. 三个信仰飞升效果 ---
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_XINYANG_ZHIEYEDAODE_PRODUCTION'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_XINYANG_KEYANZHUNZE_SCIENCE'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_XINYANG_HECHANGSHENGGE_CULTURE');

-- --- 4. 所有军事单位 +5 移动力、+20 进攻、+20 防御 ---

-- 4a. 军事单位移动力 +5（需要条件集：军事单位）
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES
    ('NW_LUNHUI_REQ_UNIT_IS_COMBAT', 'REQUIREMENT_UNIT_IS_COMBAT');
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES
    ('NW_LUNHUI_UNIT_COMBAT_REQUIREMENTS', 'REQUIREMENTSET_TEST_ALL');
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES
    ('NW_LUNHUI_UNIT_COMBAT_REQUIREMENTS', 'NW_LUNHUI_REQ_UNIT_IS_COMBAT');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_LUNHUI_MOVEMENT', 'MODIFIER_PLAYER_UNITS_ADJUST_MOVEMENT', 'NW_LUNHUI_UNIT_COMBAT_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LUNHUI_MOVEMENT', 'Amount', '5');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_MOVEMENT');

-- 4b. 进攻 +20（复用玻璃大炮进攻需求集）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_LUNHUI_ATTACK', 'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH', 'NW_GLASSCANNON_ATTACK_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LUNHUI_ATTACK', 'Amount', '20');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text) VALUES
    ('MODIFIER_NW_LUNHUI_ATTACK', 'Preview', '+{1_Amount} 轮回绝境进攻战斗力');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_ATTACK');

-- 4c. 防御 +20（复用玻璃大炮防御需求集）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId) VALUES
    ('MODIFIER_NW_LUNHUI_DEFEND', 'MODIFIER_PLAYER_UNITS_ADJUST_COMBAT_STRENGTH', 'NW_GLASSCANNON_DEFEND_REQUIREMENTS');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LUNHUI_DEFEND', 'Amount', '20');
INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text) VALUES
    ('MODIFIER_NW_LUNHUI_DEFEND', 'Preview', '+{1_Amount} 轮回绝境防御战斗力');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_DEFEND');

-- --- 5. 建造奇观
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType) VALUES
    ('MODIFIER_NW_LUNHUI_WONDER', 'MODIFIER_PLAYER_CITIES_ADJUST_WONDER_PRODUCTION');
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
    ('MODIFIER_NW_LUNHUI_WONDER', 'Amount', '200');

INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_LUNHUI_WONDER');

-- --- 6. 获得市中心建筑 ---
INSERT INTO Haikesi_Relic_Modifiers (RelicType, ModifierId) VALUES
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_ECHO_FAIR'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_ECHO_TRIUMPHAL_ARCH'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_ECHO_KAREZ'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_ECHO_HANDCRAFT'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_ECHO_MONUMENT'),
    ('LUNHUIJUEJINGRUNE', 'MODIFIER_NW_ECHO_WATER_MILL');

-- ===========================================================================
-- 进贡 (TRIBUTERUNE): 泛型预生成全部城邦专属宗主国效果的 modifier 副本
-- 原版城邦 suzerain 效果挂在 MINOR_CIV_<NAME>_TRAIT（经 LeaderTraits），modifier 顶层带
--   PLAYER_IS_SUZERAIN requirement（非真宗主不生效），此处复制一份摘掉该 requirement，
--   Lua 端（Haikesi_SelectTribute）选中城邦后 Attach 副本即获得其宗主国效果。
-- 结构：顶层 MODIFIER_ALL_PLAYERS_ATTACH_MODIFIER(去 req) + ModifierId 参数指向子效果 modifier（原样复制）
-- 筛选：TraitType LIKE 'MINOR_CIV_%_TRAIT'（含 DLC/新增城邦，自动泛型）
--       排除 6 个城邦类型加成 trait（仅要专属宗主国效果）
-- ===========================================================================
-- 层1：专属 trait 直接关联的 modifier → 副本（SubjectRequirementSetId 置空 = 无条件生效）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
SELECT 'MODIFIER_NW_HAIKESI_TRIBUTE_' || m.ModifierId, m.ModifierType, NULL
FROM TraitModifiers tm
JOIN Modifiers m ON m.ModifierId = tm.ModifierId
WHERE tm.TraitType LIKE 'MINOR_CIV_%_TRAIT'
  AND tm.TraitType NOT IN ('MINOR_CIV_SCIENTIFIC_TRAIT','MINOR_CIV_RELIGIOUS_TRAIT','MINOR_CIV_TRADE_TRAIT','MINOR_CIV_CULTURAL_TRAIT','MINOR_CIV_MILITARISTIC_TRAIT','MINOR_CIV_INDUSTRIAL_TRAIT');

-- 层2：顶层 ATTACH 的 'ModifierId' 子 modifier → 原样复制（子效果一般无 requirement）
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
SELECT 'MODIFIER_NW_HAIKESI_TRIBUTE_' || ma.Value, sub.ModifierType, sub.SubjectRequirementSetId
FROM TraitModifiers tm
JOIN Modifiers m ON m.ModifierId = tm.ModifierId
JOIN ModifierArguments ma ON ma.ModifierId = m.ModifierId AND ma.Name = 'ModifierId'
JOIN Modifiers sub ON sub.ModifierId = ma.Value
WHERE tm.TraitType LIKE 'MINOR_CIV_%_TRAIT'
  AND tm.TraitType NOT IN ('MINOR_CIV_SCIENTIFIC_TRAIT','MINOR_CIV_RELIGIOUS_TRAIT','MINOR_CIV_TRADE_TRAIT','MINOR_CIV_CULTURAL_TRAIT','MINOR_CIV_MILITARISTIC_TRAIT','MINOR_CIV_INDUSTRIAL_TRAIT');

-- 层1 副本 arguments：非子引用参数原样复制
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_NW_HAIKESI_TRIBUTE_' || m.ModifierId, ma.Name, ma.Value
FROM TraitModifiers tm
JOIN Modifiers m ON m.ModifierId = tm.ModifierId
JOIN ModifierArguments ma ON ma.ModifierId = m.ModifierId AND ma.Name <> 'ModifierId'
WHERE tm.TraitType LIKE 'MINOR_CIV_%_TRAIT'
  AND tm.TraitType NOT IN ('MINOR_CIV_SCIENTIFIC_TRAIT','MINOR_CIV_RELIGIOUS_TRAIT','MINOR_CIV_TRADE_TRAIT','MINOR_CIV_CULTURAL_TRAIT','MINOR_CIV_MILITARISTIC_TRAIT','MINOR_CIV_INDUSTRIAL_TRAIT');

-- 层1 副本的 'ModifierId' 参数 → 指向层2 副本
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_NW_HAIKESI_TRIBUTE_' || m.ModifierId, 'ModifierId', 'MODIFIER_NW_HAIKESI_TRIBUTE_' || ma.Value
FROM TraitModifiers tm
JOIN Modifiers m ON m.ModifierId = tm.ModifierId
JOIN ModifierArguments ma ON ma.ModifierId = m.ModifierId AND ma.Name = 'ModifierId'
WHERE tm.TraitType LIKE 'MINOR_CIV_%_TRAIT'
  AND tm.TraitType NOT IN ('MINOR_CIV_SCIENTIFIC_TRAIT','MINOR_CIV_RELIGIOUS_TRAIT','MINOR_CIV_TRADE_TRAIT','MINOR_CIV_CULTURAL_TRAIT','MINOR_CIV_MILITARISTIC_TRAIT','MINOR_CIV_INDUSTRIAL_TRAIT');

-- 层2 副本 arguments：原样复制（若子效果再嵌套 ATTACH（3 层）指向原 id 不复制，罕见不处理）
INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_NW_HAIKESI_TRIBUTE_' || ma.Value, ma2.Name, ma2.Value
FROM TraitModifiers tm
JOIN Modifiers m ON m.ModifierId = tm.ModifierId
JOIN ModifierArguments ma ON ma.ModifierId = m.ModifierId AND ma.Name = 'ModifierId'
JOIN ModifierArguments ma2 ON ma2.ModifierId = ma.Value
WHERE tm.TraitType LIKE 'MINOR_CIV_%_TRAIT'
  AND tm.TraitType NOT IN ('MINOR_CIV_SCIENTIFIC_TRAIT','MINOR_CIV_RELIGIOUS_TRAIT','MINOR_CIV_TRADE_TRAIT','MINOR_CIV_CULTURAL_TRAIT','MINOR_CIV_MILITARISTIC_TRAIT','MINOR_CIV_INDUSTRIAL_TRAIT');

-- 映射表 NW_HAIKESI_TRIBUTE_EFFECTS：仅映射内层"真正效果"副本（绝不挂顶层 MODIFIER_ALL_PLAYERS_ATTACH_MODIFIER，避免泄露给全场玩家）
CREATE TABLE IF NOT EXISTS NW_HAIKESI_TRIBUTE_EFFECTS
(
    TraitType  TEXT NOT NULL,
    ModifierId TEXT NOT NULL,
    PRIMARY KEY (TraitType, ModifierId)
);

-- 情况 A：标准宗主国两层结构（外层 ATTACH -> 内层真正效果），映射到内层副本
INSERT OR IGNORE INTO NW_HAIKESI_TRIBUTE_EFFECTS (TraitType, ModifierId)
SELECT tm.TraitType, 'MODIFIER_NW_HAIKESI_TRIBUTE_' || ma.Value
FROM TraitModifiers tm
JOIN Modifiers m ON m.ModifierId = tm.ModifierId
JOIN ModifierArguments ma ON ma.ModifierId = m.ModifierId AND ma.Name = 'ModifierId'
JOIN Modifiers sub ON sub.ModifierId = ma.Value
WHERE tm.TraitType LIKE 'MINOR_CIV_%_TRAIT'
  AND tm.TraitType NOT IN ('MINOR_CIV_SCIENTIFIC_TRAIT','MINOR_CIV_RELIGIOUS_TRAIT','MINOR_CIV_TRADE_TRAIT','MINOR_CIV_CULTURAL_TRAIT','MINOR_CIV_MILITARISTIC_TRAIT','MINOR_CIV_INDUSTRIAL_TRAIT');

-- 情况 B：无内层 ModifierId 且非 ALL_PLAYERS_ATTACH 的单层效果，直接映射到层 1 副本
INSERT OR IGNORE INTO NW_HAIKESI_TRIBUTE_EFFECTS (TraitType, ModifierId)
SELECT tm.TraitType, 'MODIFIER_NW_HAIKESI_TRIBUTE_' || m.ModifierId
FROM TraitModifiers tm
JOIN Modifiers m ON m.ModifierId = tm.ModifierId
WHERE tm.TraitType LIKE 'MINOR_CIV_%_TRAIT'
  AND tm.TraitType NOT IN ('MINOR_CIV_SCIENTIFIC_TRAIT','MINOR_CIV_RELIGIOUS_TRAIT','MINOR_CIV_TRADE_TRAIT','MINOR_CIV_CULTURAL_TRAIT','MINOR_CIV_MILITARISTIC_TRAIT','MINOR_CIV_INDUSTRIAL_TRAIT')
  AND m.ModifierType <> 'MODIFIER_ALL_PLAYERS_ATTACH_MODIFIER'
  AND NOT EXISTS (
      SELECT 1 FROM ModifierArguments ma
      WHERE ma.ModifierId = m.ModifierId AND ma.Name = 'ModifierId'
  );
