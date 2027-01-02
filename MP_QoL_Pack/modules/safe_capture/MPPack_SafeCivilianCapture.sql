-- ===========================================================================
-- MP_QoL_Pack: Safe Civilian Capture — Builder Charge Calibration (Database)
--
-- Architecture (MP-safe & deterministic):
--   1) Registers a unit-scoped DynamicModifier (COLLECTION_OWNER +
--      EFFECT_ADJUST_UNIT_BUILD_CHARGES) so charge adjustments affect ONLY
--      the newly rescued Builder unit and never leak across units.
--   2) Defines 10 binary-weighted one-shot permanent UnitAbilities:
--        Positive: +1, +2, +4, +8, +16
--        Negative: -1, -2, -4, -8, -16
--      Covering any exact charge calibration delta in [-31, +31] in at most
--      5 ability grants on a fresh Builder unit instance.
--   3) Applies to UNIT_BUILDER and any UnitReplaces replacement of UNIT_BUILDER.
-- ===========================================================================

INSERT OR IGNORE INTO Types (Type, Kind) VALUES
    ('MODIFIER_MPPACK_SAFECAP_UNIT_ADJUST_BUILD_CHARGES', 'KIND_MODIFIER');

INSERT OR IGNORE INTO DynamicModifiers (ModifierType, CollectionType, EffectType) VALUES
    ('MODIFIER_MPPACK_SAFECAP_UNIT_ADJUST_BUILD_CHARGES', 'COLLECTION_OWNER', 'EFFECT_ADJUST_UNIT_BUILD_CHARGES');

INSERT OR IGNORE INTO Tags (Tag, Vocabulary) VALUES
    ('CLASS_MPPACK_SAFECAP_BUILDER', 'ABILITY_CLASS');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'UNIT_BUILDER', 'CLASS_MPPACK_SAFECAP_BUILDER'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_BUILDER');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT DISTINCT ur.CivUniqueUnitType, 'CLASS_MPPACK_SAFECAP_BUILDER'
FROM UnitReplaces ur
WHERE ur.ReplacesUnitType = 'UNIT_BUILDER'
  AND EXISTS (SELECT 1 FROM Units u WHERE u.UnitType = ur.CivUniqueUnitType);

CREATE TEMP TABLE MPPack_SafeCapChargeWeights (
    Code   TEXT PRIMARY KEY,
    Amount INTEGER NOT NULL
);

INSERT INTO MPPack_SafeCapChargeWeights (Code, Amount) VALUES
    ('P1',   1),
    ('P2',   2),
    ('P4',   4),
    ('P8',   8),
    ('P16', 16),
    ('M1',  -1),
    ('M2',  -2),
    ('M4',  -4),
    ('M8',  -8),
    ('M16',-16);

INSERT OR IGNORE INTO Types (Type, Kind)
SELECT 'ABILITY_MPPACK_SAFECAP_CHG_' || Code, 'KIND_ABILITY'
FROM MPPack_SafeCapChargeWeights;

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'ABILITY_MPPACK_SAFECAP_CHG_' || Code, 'CLASS_MPPACK_SAFECAP_BUILDER'
FROM MPPack_SafeCapChargeWeights;

INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive, ShowFloatTextWhenEarned)
SELECT 'ABILITY_MPPACK_SAFECAP_CHG_' || Code, NULL, NULL, 1, 0
FROM MPPack_SafeCapChargeWeights;

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
SELECT 'MODIFIER_MPPACK_SAFECAP_CHG_' || Code, 'MODIFIER_MPPACK_SAFECAP_UNIT_ADJUST_BUILD_CHARGES', 1, 1
FROM MPPack_SafeCapChargeWeights;

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_MPPACK_SAFECAP_CHG_' || Code, 'Amount', CAST(Amount AS TEXT)
FROM MPPack_SafeCapChargeWeights;

INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId)
SELECT 'ABILITY_MPPACK_SAFECAP_CHG_' || Code, 'MODIFIER_MPPACK_SAFECAP_CHG_' || Code
FROM MPPack_SafeCapChargeWeights;

DROP TABLE IF EXISTS MPPack_SafeCapChargeWeights;
