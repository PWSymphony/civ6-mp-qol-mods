-- ===========================================================================
-- MP_QoL_Pack — Vanilla Bug Fixes (Base / Common, Non-Controversial P0-P1)
-- Controlled by lobby toggle MPPACK_VANILLA_BUGFIXES (default ON).
-- Auto-yields gameplay SQL when BBG is enabled.
-- All statements are idempotent and guarded by EXISTS for DLC safety.
-- ===========================================================================

-- ===========================================================================
-- [P0-A1] Acropolis pillage-repair infinite Envoy exploit
-- Move +1 Envoy grant from DistrictModifiers (which re-triggers on every
-- pillage+repair) to a City-level permanent RunOnce attachment on Greece's
-- Acropolis trait.
-- ===========================================================================
DELETE FROM DistrictModifiers
WHERE DistrictType = 'DISTRICT_ACROPOLIS'
  AND ModifierId = 'CIVIC_AWARD_ONE_INFLUENCE_TOKEN';

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'MPPACK_REQUIRES_CITY_HAS_ACROPOLIS', 'REQUIREMENT_CITY_HAS_DISTRICT'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_ACROPOLIS');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'MPPACK_REQUIRES_CITY_HAS_ACROPOLIS', 'DistrictType', 'DISTRICT_ACROPOLIS'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_ACROPOLIS');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'MPPACK_CITY_HAS_ACROPOLIS', 'REQUIREMENTSET_TEST_ALL'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_ACROPOLIS');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'MPPACK_CITY_HAS_ACROPOLIS', 'MPPACK_REQUIRES_CITY_HAS_ACROPOLIS'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_ACROPOLIS');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, Permanent, SubjectRequirementSetId)
SELECT 'MPPACK_ACROPOLIS_ENVOY_ATTACH', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER', 1, 'MPPACK_CITY_HAS_ACROPOLIS'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_ACROPOLIS');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
SELECT 'MPPACK_ACROPOLIS_GRANT_ENVOY', 'MODIFIER_PLAYER_GRANT_INFLUENCE_TOKEN', 1, 1
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_ACROPOLIS');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MPPACK_ACROPOLIS_ENVOY_ATTACH', 'ModifierId', 'MPPACK_ACROPOLIS_GRANT_ENVOY'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_ACROPOLIS');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MPPACK_ACROPOLIS_GRANT_ENVOY', 'Amount', '1'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_ACROPOLIS');

INSERT OR IGNORE INTO TraitModifiers (TraitType, ModifierId)
SELECT 'TRAIT_CIVILIZATION_DISTRICT_ACROPOLIS', 'MPPACK_ACROPOLIS_ENVOY_ATTACH'
WHERE EXISTS (SELECT 1 FROM Traits WHERE TraitType = 'TRAIT_CIVILIZATION_DISTRICT_ACROPOLIS');

-- ===========================================================================
-- [P0-A2] Diplomatic Quarter adjacent to City Center pillage-repair infinite Envoy
-- Replace DistrictModifiers trigger with a City-level permanent RunOnce check:
-- City has Diplomatic Quarter AND City Center plot is adjacent to Diplomatic Quarter.
-- ===========================================================================
DELETE FROM DistrictModifiers
WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER'
  AND ModifierId = 'DIPLOMATIC_QUARTER_AWARD_ONE_INFLUENCE_TOKEN';

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'MPPACK_REQUIRES_CITY_HAS_DIPLO_QUARTER', 'REQUIREMENT_CITY_HAS_DISTRICT'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'MPPACK_REQUIRES_PLOT_ADJ_DIPLO_QUARTER', 'REQUIREMENT_PLOT_ADJACENT_DISTRICT_TYPE_MATCHES'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'MPPACK_REQUIRES_CITY_HAS_DIPLO_QUARTER', 'DistrictType', 'DISTRICT_DIPLOMATIC_QUARTER'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'MPPACK_REQUIRES_PLOT_ADJ_DIPLO_QUARTER', 'DistrictType', 'DISTRICT_DIPLOMATIC_QUARTER'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'MPPACK_CITY_HAS_ADJ_DIPLO_QUARTER', 'REQUIREMENTSET_TEST_ALL'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'MPPACK_CITY_HAS_ADJ_DIPLO_QUARTER', 'MPPACK_REQUIRES_CITY_HAS_DIPLO_QUARTER'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'MPPACK_CITY_HAS_ADJ_DIPLO_QUARTER', 'MPPACK_REQUIRES_PLOT_ADJ_DIPLO_QUARTER'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
SELECT 'MPPACK_DIPLO_QUARTER_ENVOY_GAME', 'MODIFIER_ALL_PLAYERS_ATTACH_MODIFIER'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, Permanent, SubjectRequirementSetId)
SELECT 'MPPACK_DIPLO_QUARTER_ENVOY_CITY', 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER', 1, 'MPPACK_CITY_HAS_ADJ_DIPLO_QUARTER'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
SELECT 'MPPACK_DIPLO_QUARTER_GRANT_ENVOY', 'MODIFIER_PLAYER_GRANT_INFLUENCE_TOKEN', 1, 1
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MPPACK_DIPLO_QUARTER_ENVOY_GAME', 'ModifierId', 'MPPACK_DIPLO_QUARTER_ENVOY_CITY'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MPPACK_DIPLO_QUARTER_ENVOY_CITY', 'ModifierId', 'MPPACK_DIPLO_QUARTER_GRANT_ENVOY'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MPPACK_DIPLO_QUARTER_GRANT_ENVOY', 'Amount', '1'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

INSERT OR IGNORE INTO GameModifiers (ModifierId)
SELECT 'MPPACK_DIPLO_QUARTER_ENVOY_GAME'
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_DIPLOMATIC_QUARTER');

-- ===========================================================================
-- [P0-A3 & A4] Electronics Factory (+4 Culture) & Hangar/Airport (+1 Air Slot)
-- pillage-repair infinite stacking exploit.
-- All three use reversible EFFECT_ADJUST_* types, but vanilla sets Permanent=1,
-- causing pillage to retain the bonus and repair to re-apply it indefinitely.
-- ===========================================================================
UPDATE Modifiers
SET Permanent = 0
WHERE ModifierId IN (
    'ELECTRONICSFACTORY_CULTURE',
    'HANGAR_BONUS_AIR_SLOTS',
    'AIRPORT_BONUS_AIR_SLOTS'
);

-- ===========================================================================
-- [P0-A6] Nalanda City-State infinite technology re-suzerain exploit
-- Move RunOnce Mahavihara free-tech modifier from Nalanda's TraitModifiers
-- to GameModifiers (same battle-tested approach as BBG) so losing & regaining
-- suzerainty cannot reset RunOnce. (Note: PLAYER_HAS_MAHAVIHARA evaluates per
-- player once per match.)
-- ===========================================================================
DELETE FROM TraitModifiers
WHERE ModifierId = 'MINOR_CIV_NALANDA_FREE_TECHNOLOGY';

DELETE FROM ModifierArguments
WHERE ModifierId IN ('MINOR_CIV_NALANDA_FREE_TECHNOLOGY_MODIFIER', 'MINOR_CIV_NALANDA_FREE_TECHNOLOGY');

DELETE FROM Modifiers
WHERE ModifierId IN ('MINOR_CIV_NALANDA_FREE_TECHNOLOGY_MODIFIER', 'MINOR_CIV_NALANDA_FREE_TECHNOLOGY');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
SELECT 'MPPACK_NALANDA_MAHAVIHARA_GAME', 'MODIFIER_ALL_PLAYERS_ATTACH_MODIFIER'
WHERE EXISTS (SELECT 1 FROM Improvements WHERE ImprovementType = 'IMPROVEMENT_MAHAVIHARA')
  AND EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'PLAYER_HAS_MAHAVIHARA');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId, RunOnce, Permanent)
SELECT 'MPPACK_NALANDA_MAHAVIHARA_TECH_ONCE', 'MODIFIER_PLAYER_GRANT_RANDOM_TECHNOLOGY', 'PLAYER_HAS_MAHAVIHARA', 1, 1
WHERE EXISTS (SELECT 1 FROM Improvements WHERE ImprovementType = 'IMPROVEMENT_MAHAVIHARA')
  AND EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'PLAYER_HAS_MAHAVIHARA');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MPPACK_NALANDA_MAHAVIHARA_GAME', 'ModifierId', 'MPPACK_NALANDA_MAHAVIHARA_TECH_ONCE'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'MPPACK_NALANDA_MAHAVIHARA_GAME');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MPPACK_NALANDA_MAHAVIHARA_TECH_ONCE', 'Amount', '1'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'MPPACK_NALANDA_MAHAVIHARA_TECH_ONCE');

INSERT OR IGNORE INTO GameModifiers (ModifierId)
SELECT 'MPPACK_NALANDA_MAHAVIHARA_GAME'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'MPPACK_NALANDA_MAHAVIHARA_GAME');

-- ===========================================================================
-- [P0-A7] France Spy extra free promotion on changing cities
-- ===========================================================================
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
SELECT 'MPPACK_FRANCE_SPIES_START_PROMOTED_CITY', 'MODIFIER_CITY_TRAINED_UNITS_ADJUST_GRANT_EXPERIENCE', 'UNIT_IS_SPY'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'UNIQUE_LEADER_SPIES_START_PROMOTED')
  AND EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'UNIT_IS_SPY')
  AND EXISTS (SELECT 1 FROM DynamicModifiers WHERE ModifierType = 'MODIFIER_CITY_TRAINED_UNITS_ADJUST_GRANT_EXPERIENCE');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MPPACK_FRANCE_SPIES_START_PROMOTED_CITY', 'Amount', '-1'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'MPPACK_FRANCE_SPIES_START_PROMOTED_CITY');

UPDATE Modifiers
SET ModifierType = 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER',
    Permanent = 0,
    SubjectRequirementSetId = NULL
WHERE ModifierId = 'UNIQUE_LEADER_SPIES_START_PROMOTED'
  AND EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'MPPACK_FRANCE_SPIES_START_PROMOTED_CITY');

DELETE FROM ModifierArguments
WHERE ModifierId = 'UNIQUE_LEADER_SPIES_START_PROMOTED'
  AND EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'MPPACK_FRANCE_SPIES_START_PROMOTED_CITY');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'UNIQUE_LEADER_SPIES_START_PROMOTED', 'ModifierId', 'MPPACK_FRANCE_SPIES_START_PROMOTED_CITY'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'MPPACK_FRANCE_SPIES_START_PROMOTED_CITY');

-- ===========================================================================
-- [P1-A8] Indonesia (Gitarja) religious unit free embark leaking to other units
-- ===========================================================================
UPDATE Modifiers
SET ModifierType = 'MODIFIER_PLAYER_UNIT_ADJUST_IGNORE_SHORES',
    Permanent = 1
WHERE ModifierId = 'GITARJA_RELIGIOUS_NO_EMBARK_DISEMBARK_COST';

-- ===========================================================================
-- [P0-B2] Ibn Khaldun Amenity bonus halved (+2%/+4% -> +4%/+8%)
-- ===========================================================================
UPDATE ModifierArguments
SET Value = '4'
WHERE Name = 'Amount'
  AND ModifierId LIKE 'GREAT_PERSON_INDIVIDUAL_IBN_KHALDUN_EMPIRE_HAPPY_%';

UPDATE ModifierArguments
SET Value = '8'
WHERE Name = 'Amount'
  AND ModifierId LIKE 'GREAT_PERSON_INDIVIDUAL_IBN_KHALDUN_EMPIRE_ECSTATIC_%';

-- ===========================================================================
-- [P0-B3] Hagia Sophia granting extra charges to non-religious units
-- Restrict to Missionaries and Apostles as stated in the wonder description.
-- ===========================================================================
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES
('REQUIRES_UNIT_IS_MISSIONARY', 'REQUIREMENT_UNIT_TYPE_MATCHES'),
('REQUIRES_UNIT_IS_APOSTLE',    'REQUIREMENT_UNIT_TYPE_MATCHES');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES
('REQUIRES_UNIT_IS_MISSIONARY', 'UnitType', 'UNIT_MISSIONARY'),
('REQUIRES_UNIT_IS_APOSTLE',    'UnitType', 'UNIT_APOSTLE');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES
('MPPACK_HAGIA_SOPHIA_UNITS', 'REQUIREMENTSET_TEST_ANY');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES
('MPPACK_HAGIA_SOPHIA_UNITS', 'REQUIRES_UNIT_IS_MISSIONARY'),
('MPPACK_HAGIA_SOPHIA_UNITS', 'REQUIRES_UNIT_IS_APOSTLE');

UPDATE Modifiers
SET SubjectRequirementSetId = 'MPPACK_HAGIA_SOPHIA_UNITS'
WHERE ModifierId = 'HAGIA_SOPHIA_ADJUST_RELIGIOUS_CHARGES';

-- ===========================================================================
-- [P0-B4] Fascism Government & Backstab Emergency War Weariness sign bug
-- Vanilla uses +20 / +50 which INCREASES War Weariness (negative reduces it,
-- e.g. PROPAGANDA_OVERALLWARWEARINESS uses -25). Fascism text states -15%.
-- ===========================================================================
UPDATE ModifierArguments
SET Value = '-15'
WHERE ModifierId = 'FASCISM_WAR_WEARINESS'
  AND Name = 'Amount'
  AND CAST(Value AS INTEGER) > 0;

UPDATE ModifierArguments
SET Value = '-50'
WHERE ModifierId = 'BACKSTAB_EMERGENCY_TARGET_WAR_WEARINESS_REWARD'
  AND Name = 'Amount'
  AND CAST(Value AS INTEGER) > 0;

-- ===========================================================================
-- [P0-B7] Ranged promotion 'Emplacement' (+10 Defense vs City attacks) broken
-- OPPONENT_PLOT_IS_CITY_CENTER_REQUIREMENT uses REQUIREMENT_DISTRICT_TYPE_MATCHES,
-- which always evaluates FALSE on a Combat subject. Removing it leaves
-- PLAYER_IS_DEFENDER_REQUIREMENTS + OPPONENT_IS_DISTRICT so Emplacement works.
-- ===========================================================================
DELETE FROM RequirementSetRequirements
WHERE RequirementSetId = 'EMPLACEMENT_REQUIREMENTS'
  AND RequirementId = 'OPPONENT_PLOT_IS_CITY_CENTER_REQUIREMENT';

-- ===========================================================================
-- [P1-B8] Great Engineer Kenzo Tange:
-- 1) RunOnce=1 prevented newly built districts from gaining adjacency tourism.
-- 2) Faith adjacency tourism was set to 50 instead of 100.
-- ===========================================================================
UPDATE Modifiers
SET RunOnce = 0
WHERE ModifierId IN (
    'GREATPERSON_DISTRICT_SCIENCE_ADJACENCY_AS_TOURISM',
    'GREATPERSON_DISTRICT_CULTURE_ADJACENCY_AS_TOURISM',
    'GREATPERSON_DISTRICT_GOLD_ADJACENCY_AS_TOURISM',
    'GREATPERSON_DISTRICT_FAITH_ADJACENCY_AS_TOURISM',
    'GREATPERSON_DISTRICT_PRODUCTION_ADJACENCY_AS_TOURISM'
);

UPDATE ModifierArguments
SET Value = '100'
WHERE ModifierId = 'GREATPERSON_DISTRICT_FAITH_ADJACENCY_AS_TOURISM'
  AND Name = 'Amount'
  AND Value = '50';

-- ===========================================================================
-- [P1-B10] Air Units / GDR / Warrior Monk missing from Combat Abilities
-- ===========================================================================
INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'ABILITY_BYZANTIUM_COMBAT_UNITS', 'CLASS_AIRCRAFT'
WHERE EXISTS (SELECT 1 FROM Types WHERE Type = 'ABILITY_BYZANTIUM_COMBAT_UNITS');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'ABILITY_CYBER_WARFARE_COMBAT_BONUS', 'CLASS_AIRCRAFT'
WHERE EXISTS (SELECT 1 FROM Types WHERE Type = 'ABILITY_CYBER_WARFARE_COMBAT_BONUS');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'ABILITY_CYBER_WARFARE_COMBAT_BONUS', 'CLASS_GIANT_DEATH_ROBOT'
WHERE EXISTS (SELECT 1 FROM Types WHERE Type = 'ABILITY_CYBER_WARFARE_COMBAT_BONUS')
  AND EXISTS (SELECT 1 FROM Tags WHERE Tag = 'CLASS_GIANT_DEATH_ROBOT');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'ABILITY_FASCISM_ATTACK_BUFF', 'CLASS_GIANT_DEATH_ROBOT'
WHERE EXISTS (SELECT 1 FROM Types WHERE Type = 'ABILITY_FASCISM_ATTACK_BUFF')
  AND EXISTS (SELECT 1 FROM Tags WHERE Tag = 'CLASS_GIANT_DEATH_ROBOT');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'ABILITY_FASCISM_LEGACY_ATTACK_BUFF', 'CLASS_GIANT_DEATH_ROBOT'
WHERE EXISTS (SELECT 1 FROM Types WHERE Type = 'ABILITY_FASCISM_LEGACY_ATTACK_BUFF')
  AND EXISTS (SELECT 1 FROM Tags WHERE Tag = 'CLASS_GIANT_DEATH_ROBOT');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'ABILITY_FASCISM_ATTACK_BUFF', 'CLASS_WARRIOR_MONK'
WHERE EXISTS (SELECT 1 FROM Types WHERE Type = 'ABILITY_FASCISM_ATTACK_BUFF')
  AND EXISTS (SELECT 1 FROM Tags WHERE Tag = 'CLASS_WARRIOR_MONK');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'ABILITY_FASCISM_LEGACY_ATTACK_BUFF', 'CLASS_WARRIOR_MONK'
WHERE EXISTS (SELECT 1 FROM Types WHERE Type = 'ABILITY_FASCISM_LEGACY_ATTACK_BUFF')
  AND EXISTS (SELECT 1 FROM Tags WHERE Tag = 'CLASS_WARRIOR_MONK');

-- ===========================================================================
-- [P1-B11] Cossack & 'Finest Hour' border attack bug
-- Move territory check from SubjectRequirementSetId (defender/combat plot)
-- to OwnerRequirementSetId (unit's own plot).
-- ===========================================================================
UPDATE Modifiers
SET OwnerRequirementSetId = 'COSSACK_PLOT_IS_OWNER_OR_ADJACENT_REQUIREMENTS',
    SubjectRequirementSetId = NULL
WHERE ModifierId IN ('COSSACK_LOCAL_COMBAT', 'FINEST_HOUR_FRIENDLY_BUFF')
  AND SubjectRequirementSetId = 'COSSACK_PLOT_IS_OWNER_OR_ADJACENT_REQUIREMENTS';

-- ===========================================================================
-- [P1-B12] Hojo Tokimune coastal ranged attack & Garrison promotion plot bug
-- 1) Hojo coastal bonus should check the unit's own plot (Owner), not target.
-- 2) Garrison checked REQUIREMENT_ATTACKER_PLOT_IMPROVEMENT_DEFENSE_STRENGTH
--    (enemy attacker's fort instead of unit's own plot). Evaluate on Owner plot
--    for any district OR any defensive improvement (DefenseModifier > 0).
-- ===========================================================================
UPDATE Modifiers
SET OwnerRequirementSetId = 'REQUIREMENTS_UNIT_ON_COAST',
    SubjectRequirementSetId = NULL
WHERE ModifierId = 'HOJO_TOKIMUNE_COASTAL_COMBAT_BONUS'
  AND SubjectRequirementSetId = 'REQUIREMENTS_UNIT_ON_COAST';

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES
('MPPACK_GARRISON_OWNER_PLOT_REQUIREMENTS', 'REQUIREMENTSET_TEST_ANY');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES
('MPPACK_REQUIRES_PLOT_HAS_ANY_DISTRICT', 'REQUIREMENT_PLOT_HAS_ANY_DISTRICT');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES
('MPPACK_GARRISON_OWNER_PLOT_REQUIREMENTS', 'MPPACK_REQUIRES_PLOT_HAS_ANY_DISTRICT');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'MPPACK_REQUIRES_PLOT_HAS_' || ImprovementType, 'REQUIREMENT_PLOT_IMPROVEMENT_TYPE_MATCHES'
FROM Improvements
WHERE DefenseModifier > 0;

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'MPPACK_REQUIRES_PLOT_HAS_' || ImprovementType, 'ImprovementType', ImprovementType
FROM Improvements
WHERE DefenseModifier > 0;

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'MPPACK_GARRISON_OWNER_PLOT_REQUIREMENTS', 'MPPACK_REQUIRES_PLOT_HAS_' || ImprovementType
FROM Improvements
WHERE DefenseModifier > 0;

UPDATE Modifiers
SET OwnerRequirementSetId = 'MPPACK_GARRISON_OWNER_PLOT_REQUIREMENTS',
    SubjectRequirementSetId = NULL
WHERE ModifierId = 'GARRISON_BONUS_DISTRICTS'
  AND SubjectRequirementSetId = 'GARRISON_REQUIREMENTS';

-- ===========================================================================
-- [P1-B14] Gaul's Mines 200% Culture-to-Tourism double counting after Flight
-- ===========================================================================
UPDATE Improvement_Tourism
SET ScalingFactor = 100
WHERE ImprovementType = 'IMPROVEMENT_MINE'
  AND EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'GAUL_MINE_TOURISM');

DELETE FROM TraitModifiers
WHERE ModifierId = 'GAUL_MINE_TOURISM'
  AND EXISTS (SELECT 1 FROM Improvement_Tourism WHERE ImprovementType = 'IMPROVEMENT_MINE' AND ScalingFactor = 100);
DELETE FROM ModifierArguments
WHERE ModifierId = 'GAUL_MINE_TOURISM'
  AND EXISTS (SELECT 1 FROM Improvement_Tourism WHERE ImprovementType = 'IMPROVEMENT_MINE' AND ScalingFactor = 100);
DELETE FROM Modifiers
WHERE ModifierId = 'GAUL_MINE_TOURISM'
  AND EXISTS (SELECT 1 FROM Improvement_Tourism WHERE ImprovementType = 'IMPROVEMENT_MINE' AND ScalingFactor = 100);

-- ===========================================================================
-- [P1-B15] Great General / Great Admiral CLASS_ALL_ERAS support
-- Allows Warrior Monks, Nihangs, and Vampires to receive GG/GA bonuses.
-- ===========================================================================
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'MPPACK_AOE_REQUIRES_ALL_ERAS_UNIT', 'REQUIREMENT_UNIT_TAG_MATCHES'
WHERE EXISTS (SELECT 1 FROM Tags WHERE Tag = 'CLASS_ALL_ERAS');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'MPPACK_AOE_REQUIRES_ALL_ERAS_UNIT', 'Tag', 'CLASS_ALL_ERAS'
WHERE EXISTS (SELECT 1 FROM Tags WHERE Tag = 'CLASS_ALL_ERAS');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT RequirementSetId, 'MPPACK_AOE_REQUIRES_ALL_ERAS_UNIT'
FROM RequirementSets
WHERE RequirementSetId IN (
    'AOE_CLASSICAL_REQUIREMENTS',
    'AOE_MEDIEVAL_REQUIREMENTS',
    'AOE_RENAISSANCE_REQUIREMENTS',
    'AOE_INDUSTRIAL_REQUIREMENTS',
    'AOE_MODERN_REQUIREMENTS',
    'AOE_ATOMIC_REQUIREMENTS',
    'AOE_INFORMATION_REQUIREMENTS'
)
  AND EXISTS (SELECT 1 FROM Tags WHERE Tag = 'CLASS_ALL_ERAS');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'UNIT_WARRIOR_MONK', 'CLASS_ALL_ERAS'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_WARRIOR_MONK')
  AND EXISTS (SELECT 1 FROM Tags WHERE Tag = 'CLASS_ALL_ERAS');

-- ===========================================================================
-- [P1-B16] Preserve district missing CityStrengthModifier = 2
-- ===========================================================================
UPDATE Districts
SET CityStrengthModifier = 2
WHERE DistrictType = 'DISTRICT_PRESERVE'
  AND (CityStrengthModifier IS NULL OR CityStrengthModifier = 0);

-- ===========================================================================
-- [P1-B18] 'Arrow Storm' & 'Marauding' ('Urban Raider') erroneously working vs Districts
-- ===========================================================================
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType, Inverse) VALUES
('OPPONENT_IS_NOT_DISTRICT', 'REQUIREMENT_OPPONENT_IS_DISTRICT', 1);

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT RequirementSetId, 'OPPONENT_IS_NOT_DISTRICT'
FROM RequirementSets
WHERE RequirementSetId IN ('ARROW_STORM_REQUIREMENTS', 'URBAN_RAIDER_REQUIREMENTS');

-- ===========================================================================
-- [P1-B19] Anti-Cavalry 'Echelon' promotion missing Ranged Cavalry
-- ===========================================================================
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'MPPACK_ECHELON_OPPONENT_REQUIREMENT_RC', 'REQUIREMENT_OPPONENT_UNIT_PROMOTION_CLASS_MATCHES'
WHERE EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'ECHELON_REQUIREMENTS')
  AND EXISTS (SELECT 1 FROM UnitPromotionClasses WHERE PromotionClassType = 'PROMOTION_CLASS_RANGED_CAVALRY');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'MPPACK_ECHELON_OPPONENT_REQUIREMENT_RC', 'UnitPromotionClass', 'PROMOTION_CLASS_RANGED_CAVALRY'
WHERE EXISTS (SELECT 1 FROM Requirements WHERE RequirementId = 'MPPACK_ECHELON_OPPONENT_REQUIREMENT_RC');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ECHELON_REQUIREMENTS', 'MPPACK_ECHELON_OPPONENT_REQUIREMENT_RC'
WHERE EXISTS (SELECT 1 FROM Requirements WHERE RequirementId = 'MPPACK_ECHELON_OPPONENT_REQUIREMENT_RC');

-- ===========================================================================
-- [P1-B20] Ranged Cavalry missing Stable/Armory/Military Academy XP &
-- Basilikoi Paides erroneously granting XP to Siege units
-- ===========================================================================
INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT Type, 'CLASS_RANGED_CAVALRY'
FROM Types
WHERE Type IN (
    'ABILITY_STABLE_TRAINED_UNIT_XP',
    'ABILITY_ARMORY_TRAINED_UNIT_XP',
    'ABILITY_MILITARY_ACADEMY_TRAINED_UNIT_XP'
)
  AND EXISTS (SELECT 1 FROM Tags WHERE Tag = 'CLASS_RANGED_CAVALRY');

DELETE FROM TypeTags
WHERE Type = 'ABILITY_BASILIKOI_TRAINED_UNIT_XP'
  AND Tag = 'CLASS_SIEGE';

-- ===========================================================================
-- [P1-B21] Great Engineer & Great Prophet missing CLASS_LANDCIVILIAN tag
-- ===========================================================================
INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT UnitType, 'CLASS_LANDCIVILIAN'
FROM Units
WHERE UnitType IN ('UNIT_GREAT_ENGINEER', 'UNIT_GREAT_PROPHET')
  AND EXISTS (SELECT 1 FROM Tags WHERE Tag = 'CLASS_LANDCIVILIAN');

-- ===========================================================================
-- [P1-B22] War-Cart & Warrior Monk missing Matterhorn Alpine Training
-- ===========================================================================
INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'ABILITY_ALPINE_TRAINING', Tag
FROM Tags
WHERE Tag IN ('CLASS_HEAVY_CHARIOT', 'CLASS_WARRIOR_MONK')
  AND EXISTS (SELECT 1 FROM Types WHERE Type = 'ABILITY_ALPINE_TRAINING');

-- ===========================================================================
-- [P1-B24] Nan Madol excluding World Wonders & Nubian Pyramid Flight Tourism
-- ===========================================================================
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType, Inverse)
SELECT 'MPPACK_REQUIRES_DISTRICT_NOT_WONDER', 'REQUIREMENT_DISTRICT_TYPE_MATCHES', 1
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'MINOR_CIV_NAN_MADOL_DISTRICTS_CULTURE_BONUS');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'MPPACK_REQUIRES_DISTRICT_NOT_WONDER', 'DistrictType', 'DISTRICT_WONDER'
WHERE EXISTS (SELECT 1 FROM Requirements WHERE RequirementId = 'MPPACK_REQUIRES_DISTRICT_NOT_WONDER');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'MPPACK_REQUIRES_COAST_OR_ADJ_COAST', 'REQUIREMENT_REQUIREMENTSET_IS_MET'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'MINOR_CIV_NAN_MADOL_DISTRICTS_CULTURE_BONUS')
  AND EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'PLOT_IS_OR_ADJACENT_TO_COAST');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'MPPACK_REQUIRES_COAST_OR_ADJ_COAST', 'RequirementSetId', 'PLOT_IS_OR_ADJACENT_TO_COAST'
WHERE EXISTS (SELECT 1 FROM Requirements WHERE RequirementId = 'MPPACK_REQUIRES_COAST_OR_ADJ_COAST');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'MPPACK_NAN_MADOL_COASTAL_DISTRICT', 'REQUIREMENTSET_TEST_ALL'
WHERE EXISTS (SELECT 1 FROM Requirements WHERE RequirementId = 'MPPACK_REQUIRES_COAST_OR_ADJ_COAST');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'MPPACK_NAN_MADOL_COASTAL_DISTRICT', 'MPPACK_REQUIRES_COAST_OR_ADJ_COAST'
WHERE EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'MPPACK_NAN_MADOL_COASTAL_DISTRICT');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'MPPACK_NAN_MADOL_COASTAL_DISTRICT', 'MPPACK_REQUIRES_DISTRICT_NOT_WONDER'
WHERE EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'MPPACK_NAN_MADOL_COASTAL_DISTRICT');

UPDATE Modifiers
SET SubjectRequirementSetId = 'MPPACK_NAN_MADOL_COASTAL_DISTRICT'
WHERE ModifierId = 'MINOR_CIV_NAN_MADOL_DISTRICTS_CULTURE_BONUS'
  AND SubjectRequirementSetId = 'PLOT_IS_OR_ADJACENT_TO_COAST'
  AND EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'MPPACK_NAN_MADOL_COASTAL_DISTRICT');

INSERT OR IGNORE INTO Improvement_Tourism (ImprovementType, TourismSource, PrereqTech, ScalingFactor)
SELECT 'IMPROVEMENT_PYRAMID', 'TOURISMSOURCE_CULTURE', 'TECH_FLIGHT', 100
WHERE EXISTS (SELECT 1 FROM Improvements WHERE ImprovementType = 'IMPROVEMENT_PYRAMID');

-- ===========================================================================
-- [P1-B25] Babylon DLC Great Works of Art wrong Tourism yield (should be 2)
-- ===========================================================================
UPDATE GreatWorks
SET Tourism = 2
WHERE GreatWorkObjectType IN ('GREATWORKOBJECT_LANDSCAPE', 'GREATWORKOBJECT_PORTRAIT')
  AND Image LIKE 'ICON_GREATWORK_BABYLON%';

-- ===========================================================================
-- [P1-B29] Database typos, missing Types, and Consulate CityStatesOnly
-- ===========================================================================
UPDATE Traits SET Name = 'LOC_TRAIT_LEADER_UNIT_ENGLISH_REDCOAT_NAME'      WHERE Name = 'LOC_TRAIT_LEADER_TRAIT_LEADER_UNIT_ENGLISH_REDCOAT_NAME';
UPDATE Traits SET Name = 'LOC_TRAIT_LEADER_UNIT_NORWEGIAN_LONGSHIP_NAME'   WHERE Name = 'LOC_TRAIT_LEADER_TRAIT_LEADER_UNIT_NORWEGIAN_LONGSHIP_NAME';
UPDATE Traits SET Name = 'LOC_TRAIT_LEADER_UNIT_AMERICAN_ROUGH_RIDER_NAME' WHERE Name = 'LOC_TRAIT_LEADER_TRAIT_LEADER_UNIT_AMERICAN_ROUGH_RIDER_NAME';
UPDATE Traits SET Name = 'LOC_TRAIT_CIVILIZATION_UNIT_HETAIROI_NAME'       WHERE Name = 'LOC_TRAIT_LEADER_UNIT_HETAIROI_NAME';

UPDATE UnitAbilities SET Name = 'LOC_ABILITY_WOLIN_NAVAL_UNITS_NAME' WHERE UnitAbilityType = 'ABILITY_WOLIN_NAVAL_UNITS';

INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('VICTORY_STRATEGY_CULTURAL_VICTORY', 'KIND_VICTORY_STRATEGY'),
('VICTORY_STRATEGY_MILITARY_VICTORY', 'KIND_VICTORY_STRATEGY'),
('VICTORY_STRATEGY_SCIENCE_VICTORY',  'KIND_VICTORY_STRATEGY'),
('DEAL_ITEM_ALL',                     'KIND_DEAL_ITEM'),
('DEAL_ITEM_TECHNOLOGY',              'KIND_DEAL_ITEM');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MINOR_CIV_RELIGIOUS_YIELD_FOR_CONSULATE', 'CityStatesOnly', '1'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'MINOR_CIV_RELIGIOUS_YIELD_FOR_CONSULATE')
  AND NOT EXISTS (
      SELECT 1 FROM ModifierArguments
      WHERE ModifierId = 'MINOR_CIV_RELIGIOUS_YIELD_FOR_CONSULATE' AND Name = 'CityStatesOnly'
  );

DELETE FROM PolicyModifiers WHERE PolicyType = 'POLICY_CORVEE' AND ModifierId IN ('CORVEE_APADANAPRODUCTION', 'CORVEE_MAUSOLEUMPRODUCTION');
DELETE FROM BeliefModifiers WHERE BeliefType = 'BELIEF_MONUMENT_TO_THE_GODS' AND ModifierId IN ('MONUMENT_TO_THE_GODS_APADANA', 'MONUMENT_TO_THE_GODS_MAUSOLEUM');
DELETE FROM PolicyModifiers WHERE PolicyType = 'POLICY_GOTHIC_ARCHITECTURE' AND ModifierId = 'GOTHICARCHITECTURE_HUEYPRODUCTION';

UPDATE ModifierArguments
SET Value = 'ERA_INFORMATION'
WHERE ModifierId = 'SKYSCRAPERS_INDUSTRIALINFORMATION'
  AND Name = 'EndEra'
  AND NOT EXISTS (SELECT 1 FROM Eras WHERE EraType = 'ERA_FUTURE');

-- ===========================================================================
-- [P1-D1, D3, D5] Non-controversial AI typo & build-tag fixes (from Real Fixes)
-- ===========================================================================
UPDATE AiFavoredItems SET Item = 'CIVIC_NAVAL_TRADITION'     WHERE Item = 'CIVIC_NAVAL_TRADITIION';
UPDATE AiFavoredItems SET Item = 'ALLIANCE_RESEARCH'         WHERE ListType = 'MatthiasAlliances' AND Item = 'ALLIANCE_SCIENTIFIC';
UPDATE AiFavoredItems SET Item = 'CIVIC_CLASS_STRUGGLE'      WHERE ListType = 'TokugawaCivics'    AND Item = 'CIVIC_CLASS_STRUGLE';
UPDATE AiFavoredItems SET Item = 'BUILDING_VENETIAN_ARSENAL' WHERE Item = 'BUILDING_VENTIAN_ARSENAL';
UPDATE AiFavoredItems SET Item = 'CIVIC_DRAMA_POETRY'        WHERE Item = 'CIVIC_DRAMA_AND_POETRY';

DELETE FROM AiFavoredItems WHERE ListType = 'BaseListTest' AND Item = 'CIVIC_IMPERIALISM';
DELETE FROM AiLists        WHERE ListType = 'BaseListTest';
DELETE FROM AiListTypes    WHERE ListType = 'BaseListTest';

INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType)
SELECT 'STRATEGY_MEDIEVAL_CHANGES', 'MedievalSettlements'
WHERE EXISTS (SELECT 1 FROM Strategies WHERE StrategyType = 'STRATEGY_MEDIEVAL_CHANGES')
  AND EXISTS (SELECT 1 FROM AiListTypes WHERE ListType = 'MedievalSettlements');

UPDATE AllowedMoves SET IsHomeland = 0, IsTactical = 1 WHERE AllowedMoveType = 'Make Military Formation';
UPDATE Leaders SET OperationList = 'Default_List' WHERE LeaderType = 'LEADER_DEFAULT' AND OperationList IS NULL AND EXISTS (SELECT 1 FROM AiOperationLists WHERE ListType = 'Default_List');

UPDATE AiLists SET LeaderType = NULL, AgendaType = 'TRAIT_AGENDA_ETHIOPIAN_HIGHLANDS'
WHERE ListType = 'PreferHills' AND LeaderType = 'AGENDA_ETHIOPIAN_HIGHLANDS';

UPDATE StrategyConditions SET StringValue = NULL
WHERE StrategyType = 'STRATEGY_WONDER_OBSESSED' AND ConditionFunction = 'Is Industrial' AND StringValue = 'AGENDA_WONDER_OBSESSED';

INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System)
SELECT 'TheodoraCivics', 'TRAIT_LEADER_THEODORA', 'Civics'
FROM Types WHERE Type = 'TRAIT_LEADER_THEODORA'
  AND EXISTS (SELECT 1 FROM AiListTypes WHERE ListType = 'TheodoraCivics');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System)
SELECT 'TheodoraTechs', 'TRAIT_LEADER_THEODORA', 'Technologies'
FROM Types WHERE Type = 'TRAIT_LEADER_THEODORA'
  AND EXISTS (SELECT 1 FROM AiListTypes WHERE ListType = 'TheodoraTechs');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System)
SELECT 'TheodoraWonders', 'TRAIT_LEADER_THEODORA', 'Buildings'
FROM Types WHERE Type = 'TRAIT_LEADER_THEODORA'
  AND EXISTS (SELECT 1 FROM AiListTypes WHERE ListType = 'TheodoraWonders');

UPDATE AiLists SET LeaderType = 'CULTURE_KILLS_TRAIT' WHERE LeaderType = 'TRAIT_AGENDA_WITH_SHIELD';

UPDATE AiFavoredItems SET ListType = 'NzingaCivics'
WHERE ListType = 'NzingaWonders'
  AND Item IN ('CIVIC_DRAMA_POETRY', 'CIVIC_GUILDS')
  AND EXISTS (SELECT 1 FROM AiListTypes WHERE ListType = 'NzingaCivics');
UPDATE AiFavoredItems SET Value = -20 WHERE ListType = 'SettleOneContinent' AND Item = 'Foreign Continent';

UPDATE AiLists SET LeaderType = 'TRAIT_LEADER_RAMSES'        WHERE ListType = 'RamsesTechs';
UPDATE AiLists SET LeaderType = 'TRAIT_LEADER_CLEOPATRA_ALT' WHERE ListType = 'CleopatraAltTechs';

INSERT OR IGNORE INTO UnitAiInfos (UnitType, AiType)
SELECT UnitType, 'UNITAI_BUILD'
FROM Units
WHERE UnitType IN ('UNIT_NATURALIST', 'UNIT_PORTUGUESE_NAU');
