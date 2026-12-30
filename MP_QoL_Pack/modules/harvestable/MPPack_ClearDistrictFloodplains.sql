-- ===========================================================================
-- MP_QoL_Pack: Builder Spend-1-Charge Abilities for Clearing Floodplains
-- Under Districts (Gated by Lobby Toggle: EnableRemoveFeatures)
--
-- Architecture (MP-safe & reload-safe):
--   - Uses unit-scoped COLLECTION_OWNER + EFFECT_ADJUST_UNIT_BUILD_CHARGES
--     via 16 indexed one-shot permanent UnitAbilities
--     (ABILITY_MPPACK_BUILDER_SPEND_01 .. _16, Amount=-1, RunOnce=1, Permanent=1).
--   - Zero player-level AttachModifierByID, eliminating cross-Builder leakage
--     and duplicate ModifierId deduplication risks.
-- ===========================================================================

INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('MODIFIER_MPPACK_SINGLE_UNIT_ADJUST_BUILD_CHARGES', 'KIND_MODIFIER');

INSERT OR IGNORE INTO DynamicModifiers (ModifierType, CollectionType, EffectType) VALUES
('MODIFIER_MPPACK_SINGLE_UNIT_ADJUST_BUILD_CHARGES', 'COLLECTION_OWNER', 'EFFECT_ADJUST_UNIT_BUILD_CHARGES');

INSERT OR IGNORE INTO Tags (Tag, Vocabulary) VALUES
('CLASS_MPPACK_BUILDER_SPEND_CHARGE', 'ABILITY_CLASS');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'UNIT_BUILDER', 'CLASS_MPPACK_BUILDER_SPEND_CHARGE'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_BUILDER');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT CivUniqueUnitType, 'CLASS_MPPACK_BUILDER_SPEND_CHARGE'
FROM UnitReplaces
WHERE ReplacesUnitType = 'UNIT_BUILDER';

CREATE TEMP TABLE MPPack_BuilderSpendSlots (Slot TEXT PRIMARY KEY);
INSERT INTO MPPack_BuilderSpendSlots (Slot) VALUES
('01'),('02'),('03'),('04'),('05'),('06'),('07'),('08'),
('09'),('10'),('11'),('12'),('13'),('14'),('15'),('16'),
('17'),('18'),('19'),('20'),('21'),('22'),('23'),('24'),
('25'),('26'),('27'),('28'),('29'),('30'),('31'),('32');

INSERT OR IGNORE INTO Types (Type, Kind)
SELECT 'ABILITY_MPPACK_BUILDER_SPEND_' || Slot, 'KIND_ABILITY'
FROM MPPack_BuilderSpendSlots;

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'ABILITY_MPPACK_BUILDER_SPEND_' || Slot, 'CLASS_MPPACK_BUILDER_SPEND_CHARGE'
FROM MPPack_BuilderSpendSlots;

INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive, ShowFloatTextWhenEarned)
SELECT 'ABILITY_MPPACK_BUILDER_SPEND_' || Slot, NULL, NULL, 1, 0
FROM MPPack_BuilderSpendSlots;

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
SELECT 'MODIFIER_MPPACK_BUILDER_SPEND_' || Slot, 'MODIFIER_MPPACK_SINGLE_UNIT_ADJUST_BUILD_CHARGES', 1, 1
FROM MPPack_BuilderSpendSlots;

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_MPPACK_BUILDER_SPEND_' || Slot, 'Amount', '-1'
FROM MPPack_BuilderSpendSlots;

INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId)
SELECT 'ABILITY_MPPACK_BUILDER_SPEND_' || Slot, 'MODIFIER_MPPACK_BUILDER_SPEND_' || Slot
FROM MPPack_BuilderSpendSlots;

DROP TABLE IF EXISTS MPPack_BuilderSpendSlots;
