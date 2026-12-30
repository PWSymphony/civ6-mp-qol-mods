-- ===========================================================================
-- MP_QoL_Pack: Vampire Build Charge Recovery (Gameplay Database)
--
-- Architecture (MP-safe & reload-safe):
--   1) Registers a unit-scoped DynamicModifier (COLLECTION_OWNER +
--      EFFECT_ADJUST_UNIT_BUILD_CHARGES) so grants affect ONLY the target
--      Vampire and can NEVER leak across units or onto newly spawned Vampires.
--   2) Defines 32 indexed one-shot permanent UnitAbilities
--      (ABILITY_MPPACK_VAMP_CHARGE_01 .. _32), each backed by its own unique
--      ModifierId (RunOnce=1, Permanent=1, Amount=1), eliminating both
--      duplicate-ModifierId deduplication and cross-unit accumulation bugs.
--   3) Dynamically attaches MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP to
--      whichever GovernorPromotion unlocks IMPROVEMENT_VAMPIRE_CASTLE (Sanguine
--      Pact Tier 2 Ritual), preventing Tier 1 Ancient-Era kills from granting
--      charges before Vampire Castles are unlocked.
--   4) Fully foreign-key safe when Secret Societies / Ethiopia DLC is disabled.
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

-- Track Sanguine Pact Tier 2 (Vampire Castle unlock) via Player Property
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType)
SELECT 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP', 'MODIFIER_PLAYER_ADJUST_PROPERTY'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP', 'Key', 'PROP_MPPACK_VAMP_CASTLE_UNLOCKED'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP', 'Amount', '1'
WHERE EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

INSERT OR IGNORE INTO GovernorPromotionModifiers (GovernorPromotionType, ModifierId)
SELECT DISTINCT gpm.GovernorPromotionType, 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP'
FROM GovernorPromotionModifiers gpm
INNER JOIN ModifierArguments ma ON ma.ModifierId = gpm.ModifierId
WHERE ma.Value = 'IMPROVEMENT_VAMPIRE_CASTLE'
  AND EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

-- Also cover 1-hop nested attachment modifiers unlocking IMPROVEMENT_VAMPIRE_CASTLE
INSERT OR IGNORE INTO GovernorPromotionModifiers (GovernorPromotionType, ModifierId)
SELECT DISTINCT gpm.GovernorPromotionType, 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP'
FROM GovernorPromotionModifiers gpm
INNER JOIN ModifierArguments m1 ON m1.ModifierId = gpm.ModifierId AND m1.Name = 'ModifierId'
INNER JOIN ModifierArguments m2 ON m2.ModifierId = m1.Value
WHERE m2.Value = 'IMPROVEMENT_VAMPIRE_CASTLE'
  AND EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');

-- Explicit fallback for official Sanguine Pact Tier 2 promotion
INSERT OR IGNORE INTO GovernorPromotionModifiers (GovernorPromotionType, ModifierId)
SELECT 'GOVERNOR_PROMOTION_SANGUINE_PACT_2', 'MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP'
WHERE EXISTS (SELECT 1 FROM GovernorPromotions WHERE GovernorPromotionType = 'GOVERNOR_PROMOTION_SANGUINE_PACT_2')
  AND EXISTS (SELECT 1 FROM Units WHERE UnitType = 'UNIT_VAMPIRE');
