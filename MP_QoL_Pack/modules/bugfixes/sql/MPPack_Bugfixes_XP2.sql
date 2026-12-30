-- ===========================================================================
-- MP_QoL_Pack — Vanilla Bug Fixes (Expansion2 / Gathering Storm)
-- ===========================================================================

-- [P0-B1] Strategic Air Force policy not boosting Modern & Atomic aircraft
DELETE FROM PolicyModifiers   WHERE PolicyType = 'POLICY_STRATEGIC_AIR_FORCE' AND ModifierId = 'STRATEGICAIRFORCE_ATOMIC_NAVALCARRIER_PRODUCTION';
DELETE FROM ModifierArguments WHERE ModifierId = 'STRATEGICAIRFORCE_ATOMIC_NAVALCARRIER_PRODUCTION'
  AND NOT EXISTS (SELECT 1 FROM PolicyModifiers WHERE ModifierId = 'STRATEGICAIRFORCE_ATOMIC_NAVALCARRIER_PRODUCTION');
DELETE FROM Modifiers         WHERE ModifierId = 'STRATEGICAIRFORCE_ATOMIC_NAVALCARRIER_PRODUCTION'
  AND NOT EXISTS (SELECT 1 FROM PolicyModifiers WHERE ModifierId = 'STRATEGICAIRFORCE_ATOMIC_NAVALCARRIER_PRODUCTION');

UPDATE ModifierArguments
SET Value = 'NO_ERA'
WHERE Name = 'EraType'
  AND ModifierId IN (
      SELECT ModifierId FROM PolicyModifiers WHERE PolicyType = 'POLICY_STRATEGIC_AIR_FORCE'
  );

-- [P1-B9] World Congress Trade Policy A option reversed direction
UPDATE Modifiers
SET ModifierType = 'MODIFIER_PLAYER_CITIES_ADJUST_TRADE_ROUTE_YIELD_TO_OTHERS'
WHERE ModifierId = 'INCREASES_TRADE_TO_GOLD'
  AND ModifierType = 'MODIFIER_PLAYER_CITIES_ADJUST_TRADE_ROUTE_YIELD_FROM_OTHERS';

-- [P1-B17] Pamukkale not granting Amenity to unique Entertainment Complexes
-- (Street Carnival & Hippodrome)
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'MPPACK_PLOT_ADJ_ANY_EC', 'REQUIREMENTSET_TEST_ANY'
WHERE EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'DISTRICT_IS_ADJACENT_TO_ENTERTAINMENT_COMPLEX');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'MPPACK_PLOT_ADJ_ANY_EC', 'REQUIRES_PLOT_ADJACENT_TO_ENTERTAINMENT_COMPLEX'
WHERE EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'MPPACK_PLOT_ADJ_ANY_EC')
  AND EXISTS (SELECT 1 FROM Requirements WHERE RequirementId = 'REQUIRES_PLOT_ADJACENT_TO_ENTERTAINMENT_COMPLEX');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'MPPACK_REQUIRES_PLOT_ADJ_' || DistrictType, 'REQUIREMENT_PLOT_ADJACENT_DISTRICT_TYPE_MATCHES'
FROM Districts
WHERE DistrictType IN ('DISTRICT_STREET_CARNIVAL', 'DISTRICT_HIPPODROME')
  AND EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'MPPACK_PLOT_ADJ_ANY_EC');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'MPPACK_REQUIRES_PLOT_ADJ_' || DistrictType, 'DistrictType', DistrictType
FROM Districts
WHERE DistrictType IN ('DISTRICT_STREET_CARNIVAL', 'DISTRICT_HIPPODROME')
  AND EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'MPPACK_PLOT_ADJ_ANY_EC');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'MPPACK_PLOT_ADJ_ANY_EC', 'MPPACK_REQUIRES_PLOT_ADJ_' || DistrictType
FROM Districts
WHERE DistrictType IN ('DISTRICT_STREET_CARNIVAL', 'DISTRICT_HIPPODROME')
  AND EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'MPPACK_PLOT_ADJ_ANY_EC');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'MPPACK_REQUIRES_PLOT_ADJ_ANY_EC', 'REQUIREMENT_REQUIREMENTSET_IS_MET'
WHERE EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'MPPACK_PLOT_ADJ_ANY_EC');

INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'MPPACK_REQUIRES_PLOT_ADJ_ANY_EC', 'RequirementSetId', 'MPPACK_PLOT_ADJ_ANY_EC'
WHERE EXISTS (SELECT 1 FROM Requirements WHERE RequirementId = 'MPPACK_REQUIRES_PLOT_ADJ_ANY_EC');

DELETE FROM RequirementSetRequirements
WHERE RequirementSetId = 'DISTRICT_IS_ADJACENT_TO_ENTERTAINMENT_COMPLEX'
  AND RequirementId = 'REQUIRES_PLOT_ADJACENT_TO_ENTERTAINMENT_COMPLEX'
  AND EXISTS (SELECT 1 FROM Requirements WHERE RequirementId = 'MPPACK_REQUIRES_PLOT_ADJ_ANY_EC');

INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'DISTRICT_IS_ADJACENT_TO_ENTERTAINMENT_COMPLEX', 'MPPACK_REQUIRES_PLOT_ADJ_ANY_EC'
WHERE EXISTS (SELECT 1 FROM Requirements WHERE RequirementId = 'MPPACK_REQUIRES_PLOT_ADJ_ANY_EC');

-- [P1-B23] Pillaging Dam does not heal & Public Transport leftover R&F modifier
UPDATE Districts
SET PlunderAmount = 50
WHERE DistrictType = 'DISTRICT_DAM'
  AND (PlunderAmount IS NULL OR PlunderAmount = 0);

DELETE FROM PolicyModifiers
WHERE PolicyType = 'POLICY_PUBLIC_TRANSPORT'
  AND ModifierId = 'PUBLICTRANSPORT_FARMREPLACEGOLD';

-- [P1-B25] Babylon DLC Great Works of Writing wrong yields in GS (2 Culture, 2 Tourism)
-- Matches the 4 Babylon Pack Great Writers (Valmiki, Rumi, Beatrix Potter, Gabriela Mistral).
UPDATE GreatWorks
SET Tourism = 2
WHERE GreatWorkObjectType = 'GREATWORKOBJECT_WRITING'
  AND Tourism != 2
  AND (
      GreatPersonIndividualType IN (
          'GREAT_PERSON_INDIVIDUAL_VALMIKI',
          'GREAT_PERSON_INDIVIDUAL_RUMI',
          'GREAT_PERSON_INDIVIDUAL_BEATRIX_POTTER',
          'GREAT_PERSON_INDIVIDUAL_GABRIELA_MISTRAL'
      )
      OR GreatWorkType LIKE 'GREATWORK_VALMIKI_%'
      OR GreatWorkType LIKE 'GREATWORK_RUMI_%'
      OR GreatWorkType LIKE 'GREATWORK_BEATRIX_POTTER_%'
      OR GreatWorkType LIKE 'GREATWORK_POTTER_%'
      OR GreatWorkType LIKE 'GREATWORK_GABRIELA_MISTRAL_%'
      OR GreatWorkType LIKE 'GREATWORK_MISTRAL_%'
  );

UPDATE GreatWork_YieldChanges
SET YieldChange = 2
WHERE YieldType = 'YIELD_CULTURE'
  AND YieldChange != 2
  AND GreatWorkType IN (
      SELECT GreatWorkType FROM GreatWorks
      WHERE GreatWorkObjectType = 'GREATWORKOBJECT_WRITING'
        AND (
            GreatPersonIndividualType IN (
                'GREAT_PERSON_INDIVIDUAL_VALMIKI',
                'GREAT_PERSON_INDIVIDUAL_RUMI',
                'GREAT_PERSON_INDIVIDUAL_BEATRIX_POTTER',
                'GREAT_PERSON_INDIVIDUAL_GABRIELA_MISTRAL'
            )
            OR GreatWorkType LIKE 'GREATWORK_VALMIKI_%'
            OR GreatWorkType LIKE 'GREATWORK_RUMI_%'
            OR GreatWorkType LIKE 'GREATWORK_BEATRIX_POTTER_%'
            OR GreatWorkType LIKE 'GREATWORK_POTTER_%'
            OR GreatWorkType LIKE 'GREATWORK_GABRIELA_MISTRAL_%'
            OR GreatWorkType LIKE 'GREATWORK_MISTRAL_%'
        )
  );

-- [P1-B29] Missing DEAL_ITEM_FAVOR & Skyscrapers EndEra in GS
INSERT OR IGNORE INTO Types (Type, Kind) VALUES ('DEAL_ITEM_FAVOR', 'KIND_DEAL_ITEM');

UPDATE ModifierArguments
SET Value = 'ERA_FUTURE'
WHERE ModifierId = 'SKYSCRAPERS_INDUSTRIALINFORMATION'
  AND Name = 'EndEra'
  AND EXISTS (SELECT 1 FROM Eras WHERE EraType = 'ERA_FUTURE');

-- [P1-D3, D4, D5] GS AI build tags, Science Victory list & Leader AI list typos
DELETE FROM Strategy_Priorities WHERE ListType = 'PatronOfArtsDiscussions';
DELETE FROM AiFavoredItems      WHERE ListType = 'PatronOfArtsDiscussions';
DELETE FROM AiLists             WHERE ListType = 'PatronOfArtsDiscussions';
DELETE FROM AiListTypes         WHERE ListType = 'PatronOfArtsDiscussions';

UPDATE AiLists SET LeaderType = 'TRAIT_LEADER_SUNDIATA_KEITA'
WHERE ListType IN ('KeitaGreatWorks', 'KeitaCivics', 'KeitaTechs', 'KeitaWonders');

UPDATE OR IGNORE AiFavoredItems SET ListType = 'SuliemanCivics'
WHERE ListType = 'SuliemanTechs'
  AND Item = 'CIVIC_GAMES_RECREATION'
  AND EXISTS (SELECT 1 FROM AiListTypes WHERE ListType = 'SuliemanCivics');
DELETE FROM AiFavoredItems
WHERE ListType = 'SuliemanTechs'
  AND Item = 'CIVIC_GAMES_RECREATION'
  AND EXISTS (SELECT 1 FROM AiListTypes WHERE ListType = 'SuliemanCivics');

UPDATE AiLists SET System = 'PseudoYields'
WHERE ListType = 'SuliemanGovernor' AND System = 'Buildings';

INSERT OR IGNORE INTO UnitAiInfos (UnitType, AiType)
SELECT UnitType, 'UNITAI_BUILD'
FROM Units
WHERE UnitType IN ('UNIT_MAORI_TOA', 'UNIT_CANADA_MOUNTIE');

DELETE FROM AiFavoredItems
WHERE ListType = 'ScienceVictoryTechs'
  AND Item IN ('TECH_NUCLEAR_FUSION', 'TECH_ROBOTICS');

INSERT OR IGNORE INTO AiFavoredItems (ListType, Item)
SELECT 'ScienceVictoryProjects', ProjectType
FROM Projects
WHERE ProjectType IN ('PROJECT_ORBITAL_LASER', 'PROJECT_TERRESTRIAL_LASER')
  AND EXISTS (SELECT 1 FROM AiListTypes WHERE ListType = 'ScienceVictoryProjects');

INSERT OR IGNORE INTO AiFavoredItems (ListType, Item)
SELECT 'ScienceVictoryTechs', TechnologyType
FROM Technologies
WHERE TechnologyType IN ('TECH_SMART_MATERIALS', 'TECH_OFFWORLD_MISSION')
  AND EXISTS (SELECT 1 FROM AiListTypes WHERE ListType = 'ScienceVictoryTechs');
