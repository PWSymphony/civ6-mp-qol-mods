-- ===========================================================================
-- MP_QoL_Pack: Vampire Build Charge Recovery (Gameplay Database)
--
-- Architecture (MP-safe & reload-safe):
--   1) Registers a unit-scoped DynamicModifier (COLLECTION_OWNER +
--      EFFECT_ADJUST_UNIT_BUILD_CHARGES) so grants affect ONLY the target
--      Vampire and can NEVER leak across units or onto newly spawned Vampires.
--   2) Defines 96 indexed one-shot permanent UnitAbilities
--      (ABILITY_MPPACK_VAMP_CHARGE_01 .. _96), each backed by its own unique
--      ModifierId (RunOnce=1, Permanent=1, Amount=1), eliminating both
--      duplicate-ModifierId deduplication and cross-unit accumulation bugs.
--   3) Defines a reversible non-permanent UnitAbility
--      (ABILITY_MPPACK_VAMP_CASTLE_CAP_LOCK, Amount=-100) so once a player
--      reaches their Sanguine Pact Vampire Castle cap (2/3/4), Vampires are
--      hard-locked to 0 build charges and cannot exceed the vanilla castle
--      limit; removing a castle or unlocking a higher tier restores charges.
--   4) Dynamically tracks Sanguine Pact Vampire Castle unlock and exact tier
--      castle cap via Player Properties (PROP_MPPACK_VAMP_CASTLE_UNLOCKED &
--      PROP_MPPACK_VAMP_CASTLE_CAP).
--   5) Fully foreign-key safe when Secret Societies / Ethiopia DLC is disabled.
-- ===========================================================================

INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('MODIFIER_MPPACK_SINGLE_UNIT_ADJUST_BUILD_CHARGES', 'KIND_MODIFIER');

INSERT OR IGNORE INTO DynamicModifiers (ModifierType, CollectionType, EffectType) VALUES
('MODIFIER_MPPACK_SINGLE_UNIT_ADJUST_BUILD_CHARGES', 'COLLECTION_OWNER', 'EFFECT_ADJUST_UNIT_BUILD_CHARGES');

INSERT OR IGNORE INTO Tags (Tag, Vocabulary) VALUES
('CLASS_MPPACK_VAMPIRE_CHARGE', 'ABILITY_CLASS');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'UNIT_VAMPIRE', 'CLASS_MPPACK_VAMPIRE_CHARGE'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

-- 96 indexed one-shot permanent +1 BuildCharge abilities for UNIT_VAMPIRE
CREATE TEMP TABLE MPPack_VampChargeSlots (Slot TEXT PRIMARY KEY);
INSERT INTO MPPack_VampChargeSlots (Slot) VALUES
('01'),('02'),('03'),('04'),('05'),('06'),('07'),('08'),
('09'),('10'),('11'),('12'),('13'),('14'),('15'),('16'),
('17'),('18'),('19'),('20'),('21'),('22'),('23'),('24'),
('25'),('26'),('27'),('28'),('29'),('30'),('31'),('32'),
('33'),('34'),('35'),('36'),('37'),('38'),('39'),('40'),
('41'),('42'),('43'),('44'),('45'),('46'),('47'),('48'),
('49'),('50'),('51'),('52'),('53'),('54'),('55'),('56'),
('57'),('58'),('59'),('60'),('61'),('62'),('63'),('64'),
('65'),('66'),('67'),('68'),('69'),('70'),('71'),('72'),
('73'),('74'),('75'),('76'),('77'),('78'),('79'),('80'),
('81'),('82'),('83'),('84'),('85'),('86'),('87'),('88'),
('89'),('90'),('91'),('92'),('93'),('94'),('95'),('96');

INSERT OR IGNORE INTO Types (Type, Kind)
SELECT 'ABILITY_MPPACK_VAMP_CHARGE_' || Slot, 'KIND_ABILITY'
FROM MPPack_VampChargeSlots;

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'ABILITY_MPPACK_VAMP_CHARGE_' || Slot, 'CLASS_MPPACK_VAMPIRE_CHARGE'
FROM MPPack_VampChargeSlots;

INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive, ShowFloatTextWhenEarned)
SELECT 'ABILITY_MPPACK_VAMP_CHARGE_' || Slot, NULL, NULL, 1, 0
FROM MPPack_VampChargeSlots;

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
SELECT 'MODIFIER_MPPACK_VAMP_CHARGE_' || Slot, 'MODIFIER_MPPACK_SINGLE_UNIT_ADJUST_BUILD_CHARGES', 1, 1
FROM MPPack_VampChargeSlots;

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_MPPACK_VAMP_CHARGE_' || Slot, 'Amount', '1'
FROM MPPack_VampChargeSlots;

INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId)
SELECT 'ABILITY_MPPACK_VAMP_CHARGE_' || Slot, 'MODIFIER_MPPACK_VAMP_CHARGE_' || Slot
FROM MPPack_VampChargeSlots;

DROP TABLE IF EXISTS MPPack_VampChargeSlots;

-- Reversible non-permanent UnitAbility to hard-enforce the vanilla Vampire Castle cap (2/3/4)
INSERT OR IGNORE INTO Types (Type, Kind)
SELECT 'ABILITY_MPPACK_VAMP_CASTLE_CAP_LOCK', 'KIND_ABILITY'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO TypeTags (Type, Tag)
SELECT 'ABILITY_MPPACK_VAMP_CASTLE_CAP_LOCK', 'CLASS_MPPACK_VAMPIRE_CHARGE'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO UnitAbilities (UnitAbilityType, Name, Description, Inactive, ShowFloatTextWhenEarned)
SELECT 'ABILITY_MPPACK_VAMP_CASTLE_CAP_LOCK', NULL, NULL, 1, 0
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, RunOnce, Permanent)
SELECT 'MODIFIER_MPPACK_VAMP_CASTLE_CAP_LOCK', 'MODIFIER_MPPACK_SINGLE_UNIT_ADJUST_BUILD_CHARGES', 0, 0
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_MPPACK_VAMP_CASTLE_CAP_LOCK', 'Amount', '-100'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO UnitAbilityModifiers (UnitAbilityType, ModifierId)
SELECT 'ABILITY_MPPACK_VAMP_CASTLE_CAP_LOCK', 'MODIFIER_MPPACK_VAMP_CASTLE_CAP_LOCK'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

-- Track Sanguine Pact Tier 2+ (Vampire Castle unlock & exact tier cap) via Player Properties
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
SELECT 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP', 'MODIFIER_PLAYER_ADJUST_PROPERTY'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP', 'Key', 'PROP_MPPACK_VAMP_CASTLE_UNLOCKED'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP', 'Amount', '1'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

-- Dynamically collect every GovernorPromotion that grants positive build charges to UNIT_VAMPIRE
CREATE TEMP TABLE MPPack_VampBuildPromos AS
SELECT
    gpm.GovernorPromotionType,
    SUM(CAST(maAmt.Value AS INTEGER)) AS CapDelta
FROM GovernorPromotionModifiers gpm
INNER JOIN Modifiers m ON m.ModifierId = gpm.ModifierId
INNER JOIN ModifierArguments maUnit ON maUnit.ModifierId = m.ModifierId AND maUnit.Name = 'UnitType' AND maUnit.Value = 'UNIT_VAMPIRE'
INNER JOIN ModifierArguments maAmt ON maAmt.ModifierId = m.ModifierId AND maAmt.Name = 'Amount'
WHERE m.ModifierType = 'MODIFIER_PLAYER_UNITS_ADJUST_BUILDER_CHARGES'
  AND CAST(maAmt.Value AS INTEGER) > 0
  AND EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE')
GROUP BY gpm.GovernorPromotionType;

-- Attach unlock property to all promotions granting Vampire build charges
INSERT OR IGNORE INTO GovernorPromotionModifiers (GovernorPromotionType, ModifierId)
SELECT DISTINCT GovernorPromotionType, 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP'
FROM MPPack_VampBuildPromos;

-- Attach per-promotion unique ModifierId incrementing PROP_MPPACK_VAMP_CASTLE_CAP by exact CapDelta
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
SELECT 'MODIFIER_MPPACK_VAMP_CAP_' || GovernorPromotionType, 'MODIFIER_PLAYER_ADJUST_PROPERTY'
FROM MPPack_VampBuildPromos;

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_MPPACK_VAMP_CAP_' || GovernorPromotionType, 'Key', 'PROP_MPPACK_VAMP_CASTLE_CAP'
FROM MPPack_VampBuildPromos;

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_MPPACK_VAMP_CAP_' || GovernorPromotionType, 'Amount', CAST(CapDelta AS TEXT)
FROM MPPack_VampBuildPromos;

INSERT OR IGNORE INTO GovernorPromotionModifiers (GovernorPromotionType, ModifierId)
SELECT GovernorPromotionType, 'MODIFIER_MPPACK_VAMP_CAP_' || GovernorPromotionType
FROM MPPack_VampBuildPromos;

DROP TABLE IF EXISTS MPPack_VampBuildPromos;

-- Also cover any modded promotion directly or 1-hop referencing IMPROVEMENT_VAMPIRE_CASTLE
INSERT OR IGNORE INTO GovernorPromotionModifiers (GovernorPromotionType, ModifierId)
SELECT DISTINCT gpm.GovernorPromotionType, 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP'
FROM GovernorPromotionModifiers gpm
INNER JOIN ModifierArguments ma ON ma.ModifierId = gpm.ModifierId
WHERE ma.Value = 'IMPROVEMENT_VAMPIRE_CASTLE'
  AND EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO GovernorPromotionModifiers (GovernorPromotionType, ModifierId)
SELECT DISTINCT gpm.GovernorPromotionType, 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP'
FROM GovernorPromotionModifiers gpm
INNER JOIN ModifierArguments m1 ON m1.ModifierId = gpm.ModifierId AND m1.Name = 'ModifierId'
INNER JOIN ModifierArguments m2 ON m2.ModifierId = m1.Value
WHERE m2.Value = 'IMPROVEMENT_VAMPIRE_CASTLE'
  AND EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

-- Explicit fallbacks for official Sanguine Pact Tier 2/3/4 promotions (in case modified by other mods)
INSERT OR IGNORE INTO GovernorPromotionModifiers (GovernorPromotionType, ModifierId)
SELECT 'GOVERNOR_PROMOTION_SANGUINE_PACT_2', 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP'
WHERE EXISTS (SELECT 1 FROM GovernorPromotions WHERE GovernorPromotionType = 'GOVERNOR_PROMOTION_SANGUINE_PACT_2')
  AND EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');
