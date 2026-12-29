-- ===========================================================================
-- MP_QoL_Pack: Vampire Build Charge Recovery (Gameplay Database)
--
-- Defines a one-shot permanent +1 BuildCharges modifier targeted precisely
-- via a temporary invisible unit ability so:
--   1) Only Vampires currently below 3 charges receive +1;
--   2) Newly spawned Vampires never inherit past recovery grants;
--   3) Vanilla Vampire Castle player-instance limits remain untouched;
--   4) Zero foreign-key errors when Secret Societies mode / Ethiopia DLC is off.
-- ===========================================================================

INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('ABILITY_MPPACK_VAMPIRE_CHARGE_TARGET', 'KIND_ABILITY');

INSERT OR IGNORE INTO Tags (Tag, Vocabulary) VALUES
('CLASS_MPPACK_VAMPIRE_CHARGE', 'ABILITY_CLASS');

INSERT OR IGNORE INTO TypeTags (Type, Tag) VALUES
('ABILITY_MPPACK_VAMPIRE_CHARGE_TARGET', 'CLASS_MPPACK_VAMPIRE_CHARGE');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'UNIT_VAMPIRE', 'CLASS_MPPACK_VAMPIRE_CHARGE'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive, ShowFloatTextWhenEarned) VALUES
('ABILITY_MPPACK_VAMPIRE_CHARGE_TARGET', NULL, NULL, 1, 0);

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType) VALUES
('REQ_MPPACK_IS_VAMPIRE_UNIT', 'REQUIREMENT_UNIT_TYPE_MATCHES'),
('REQ_MPPACK_HAS_VAMPIRE_CHARGE_TARGET', 'REQUIREMENT_UNIT_HAS_ABILITY');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value) VALUES
('REQ_MPPACK_IS_VAMPIRE_UNIT', 'UnitType', 'UNIT_VAMPIRE'),
('REQ_MPPACK_HAS_VAMPIRE_CHARGE_TARGET', 'UnitAbilityType', 'ABILITY_MPPACK_VAMPIRE_CHARGE_TARGET');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES
('REQSET_MPPACK_VAMPIRE_CHARGE_TARGET', 'REQUIREMENTSET_TEST_ALL');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES
('REQSET_MPPACK_VAMPIRE_CHARGE_TARGET', 'REQ_MPPACK_IS_VAMPIRE_UNIT'),
('REQSET_MPPACK_VAMPIRE_CHARGE_TARGET', 'REQ_MPPACK_HAS_VAMPIRE_CHARGE_TARGET');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent, SubjectRequirementSetId) VALUES
('MODIFIER_MPPACK_VAMPIRE_GRANT_CHARGE', 'MODIFIER_PLAYER_UNITS_ADJUST_BUILDER_CHARGES', 1, 1, 'REQSET_MPPACK_VAMPIRE_CHARGE_TARGET');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value) VALUES
('MODIFIER_MPPACK_VAMPIRE_GRANT_CHARGE', 'Amount', '1');
