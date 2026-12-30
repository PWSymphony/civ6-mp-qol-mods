-- ===========================================================================
-- MP_QoL_Pack — Vanilla Bug Fixes (Tokugawa DLC)
-- [P0-B5] Fix Tokugawa Tourism bonus to apply to specialty districts in cities
-- within 6 tiles of the capital (not arbitrary districts within 6 tiles, and
-- excluding non-specialty districts / World Wonders).
-- Self-contained Flight RequirementSet + atomic guard so TOKUGAWA_TOURISM_DISTRICTS
-- is never left half-migrated if any prerequisite row is absent.
-- ===========================================================================

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'MPPACK_REQUIRES_PLAYER_HAS_FLIGHT', 'REQUIREMENT_PLAYER_HAS_TECHNOLOGY'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'TOKUGAWA_TOURISM_DISTRICTS')
  AND EXISTS (SELECT 1 FROM Technologies WHERE TechnologyType = 'TECH_FLIGHT');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'MPPACK_REQUIRES_PLAYER_HAS_FLIGHT', 'TechnologyType', 'TECH_FLIGHT'
WHERE EXISTS (SELECT 1 FROM Requirements WHERE RequirementId = 'MPPACK_REQUIRES_PLAYER_HAS_FLIGHT');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'MPPACK_PLAYER_HAS_FLIGHT', 'REQUIREMENTSET_TEST_ALL'
WHERE EXISTS (SELECT 1 FROM Requirements WHERE RequirementId = 'MPPACK_REQUIRES_PLAYER_HAS_FLIGHT');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'MPPACK_PLAYER_HAS_FLIGHT', 'MPPACK_REQUIRES_PLAYER_HAS_FLIGHT'
WHERE EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'MPPACK_PLAYER_HAS_FLIGHT');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType, Inverse)
SELECT 'MPPACK_TOKUGAWA_NOT_' || DistrictType, 'REQUIREMENT_DISTRICT_TYPE_MATCHES', 1
FROM Districts
WHERE RequiresPopulation = 0
  AND EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'TOKUGAWA_TOURISM_DISTRICTS');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'MPPACK_TOKUGAWA_NOT_' || DistrictType, 'DistrictType', DistrictType
FROM Districts
WHERE RequiresPopulation = 0
  AND EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'TOKUGAWA_TOURISM_DISTRICTS');

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'MPPACK_TOKUGAWA_SPECIALTY_DISTRICTS', 'REQUIREMENTSET_TEST_ALL'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'TOKUGAWA_TOURISM_DISTRICTS');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'MPPACK_TOKUGAWA_SPECIALTY_DISTRICTS', 'MPPACK_TOKUGAWA_NOT_' || DistrictType
FROM Districts
WHERE RequiresPopulation = 0
  AND EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'MPPACK_TOKUGAWA_SPECIALTY_DISTRICTS');

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
SELECT 'MPPACK_BAKUHAN_TOURISM_DISTRICTS', 'MODIFIER_CITY_DISTRICTS_ADJUST_TOURISM_CHANGE', 'MPPACK_TOKUGAWA_SPECIALTY_DISTRICTS'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'TOKUGAWA_TOURISM_DISTRICTS')
  AND EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'MPPACK_PLAYER_HAS_FLIGHT')
  AND EXISTS (SELECT 1 FROM DynamicModifiers WHERE ModifierType = 'MODIFIER_CITY_DISTRICTS_ADJUST_TOURISM_CHANGE');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'MPPACK_BAKUHAN_TOURISM_DISTRICTS', 'Amount', '1'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'MPPACK_BAKUHAN_TOURISM_DISTRICTS');

UPDATE Modifiers
SET ModifierType = 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER',
    OwnerRequirementSetId = 'MPPACK_PLAYER_HAS_FLIGHT',
    SubjectRequirementSetId = 'PLAYER_HAS_BAKUHAN_REUIREMENTS'
WHERE ModifierId = 'TOKUGAWA_TOURISM_DISTRICTS'
  AND EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'MPPACK_PLAYER_HAS_FLIGHT')
  AND EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'PLAYER_HAS_BAKUHAN_REUIREMENTS')
  AND EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'MPPACK_BAKUHAN_TOURISM_DISTRICTS');

DELETE FROM ModifierArguments
WHERE ModifierId = 'TOKUGAWA_TOURISM_DISTRICTS'
  AND EXISTS (
      SELECT 1 FROM Modifiers
      WHERE ModifierId = 'TOKUGAWA_TOURISM_DISTRICTS'
        AND ModifierType = 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER'
  );

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'TOKUGAWA_TOURISM_DISTRICTS', 'ModifierId', 'MPPACK_BAKUHAN_TOURISM_DISTRICTS'
WHERE EXISTS (
    SELECT 1 FROM Modifiers
    WHERE ModifierId = 'TOKUGAWA_TOURISM_DISTRICTS'
      AND ModifierType = 'MODIFIER_PLAYER_CITIES_ATTACH_MODIFIER'
);
