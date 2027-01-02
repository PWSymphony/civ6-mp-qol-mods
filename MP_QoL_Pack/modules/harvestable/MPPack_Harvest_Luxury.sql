-- =======================================================================================================================
-- MP_QoL_Pack: Harvestable Luxury Resources (Optional Lobby Toggle: MPPACK_HARVEST_LUXURY)
-- Deterministic SQLite; preserves vanilla Bonus resource harvests without DELETE FROM Resource_Harvests.
-- Requires the corresponding improvement's PrereqTech (Irrigation / Mining / Animal Husbandry / Sailing).
-- =======================================================================================================================

CREATE TEMP TABLE MPPack_Harvest_Luxury_Raw AS
SELECT
    r.ResourceType,
    ivr.ImprovementType,
    imp.PrereqTech
FROM Resources r
INNER JOIN Improvement_ValidResources ivr
    ON ivr.ResourceType = r.ResourceType
INNER JOIN Improvements imp
    ON imp.ImprovementType = ivr.ImprovementType
WHERE r.ResourceClassType = 'RESOURCECLASS_LUXURY'
  AND ivr.ImprovementType IN (
      'IMPROVEMENT_FARM',
      'IMPROVEMENT_CAMP',
      'IMPROVEMENT_FISHING_BOATS',
      'IMPROVEMENT_MINE',
      'IMPROVEMENT_PASTURE',
      'IMPROVEMENT_LUMBER_MILL',
      'IMPROVEMENT_OIL_WELL',
      'IMPROVEMENT_PLANTATION',
      'IMPROVEMENT_QUARRY'
  );

-- Deterministic single primary improvement row per Luxury ResourceType (keeps ImprovementType & PrereqTech from the same row)
CREATE TEMP TABLE MPPack_Harvest_Luxury_Base AS
SELECT
    r1.ResourceType,
    r1.ImprovementType,
    r1.PrereqTech
FROM MPPack_Harvest_Luxury_Raw r1
WHERE NOT EXISTS (
    SELECT 1
    FROM MPPack_Harvest_Luxury_Raw r2
    WHERE r2.ResourceType = r1.ResourceType
      AND r2.ImprovementType < r1.ImprovementType
);

CREATE TEMP TABLE MPPack_Harvest_Luxury_Data AS
SELECT
    ResourceType,
    CASE ImprovementType
        WHEN 'IMPROVEMENT_FARM'          THEN 'YIELD_FOOD'
        WHEN 'IMPROVEMENT_MINE'          THEN 'YIELD_PRODUCTION'
        WHEN 'IMPROVEMENT_QUARRY'        THEN 'YIELD_PRODUCTION'
        WHEN 'IMPROVEMENT_LUMBER_MILL'   THEN 'YIELD_PRODUCTION'
        WHEN 'IMPROVEMENT_OIL_WELL'      THEN 'YIELD_PRODUCTION'
        WHEN 'IMPROVEMENT_FISHING_BOATS' THEN 'YIELD_FOOD'
        WHEN 'IMPROVEMENT_PLANTATION'    THEN 'YIELD_CULTURE'
        WHEN 'IMPROVEMENT_PASTURE'       THEN 'YIELD_FOOD'
        WHEN 'IMPROVEMENT_CAMP'          THEN 'YIELD_FOOD'
        ELSE 'YIELD_GOLD'
    END AS YieldType1,
    CASE ImprovementType
        WHEN 'IMPROVEMENT_FARM'          THEN 'YIELD_GOLD'
        WHEN 'IMPROVEMENT_MINE'          THEN 'YIELD_GOLD'
        WHEN 'IMPROVEMENT_QUARRY'        THEN 'YIELD_GOLD'
        WHEN 'IMPROVEMENT_LUMBER_MILL'   THEN 'YIELD_GOLD'
        WHEN 'IMPROVEMENT_OIL_WELL'      THEN 'YIELD_GOLD'
        WHEN 'IMPROVEMENT_FISHING_BOATS' THEN 'YIELD_GOLD'
        WHEN 'IMPROVEMENT_PLANTATION'    THEN 'YIELD_FOOD'
        WHEN 'IMPROVEMENT_PASTURE'       THEN 'YIELD_PRODUCTION'
        WHEN 'IMPROVEMENT_CAMP'          THEN 'YIELD_CULTURE'
        ELSE NULL
    END AS YieldType2,
    CASE ImprovementType
        WHEN 'IMPROVEMENT_FARM'          THEN 60
        WHEN 'IMPROVEMENT_MINE'          THEN 60
        WHEN 'IMPROVEMENT_QUARRY'        THEN 60
        WHEN 'IMPROVEMENT_LUMBER_MILL'   THEN 60
        WHEN 'IMPROVEMENT_OIL_WELL'      THEN 60
        WHEN 'IMPROVEMENT_FISHING_BOATS' THEN 40
        WHEN 'IMPROVEMENT_PLANTATION'    THEN 60
        WHEN 'IMPROVEMENT_PASTURE'       THEN 40
        WHEN 'IMPROVEMENT_CAMP'          THEN 40
        ELSE 60
    END AS Amount1,
    CASE ImprovementType
        WHEN 'IMPROVEMENT_FARM'          THEN 20
        WHEN 'IMPROVEMENT_MINE'          THEN 40
        WHEN 'IMPROVEMENT_QUARRY'        THEN 40
        WHEN 'IMPROVEMENT_LUMBER_MILL'   THEN 40
        WHEN 'IMPROVEMENT_OIL_WELL'      THEN 40
        WHEN 'IMPROVEMENT_FISHING_BOATS' THEN 40
        WHEN 'IMPROVEMENT_PLANTATION'    THEN 20
        WHEN 'IMPROVEMENT_PASTURE'       THEN 20
        WHEN 'IMPROVEMENT_CAMP'          THEN 30
        ELSE 0
    END AS Amount2,
    PrereqTech
FROM MPPack_Harvest_Luxury_Base;

-- Luxury resources (primary yield)
INSERT OR REPLACE INTO Resource_Harvests (ResourceType, YieldType, Amount, PrereqTech)
SELECT ResourceType, YieldType1, Amount1, PrereqTech
FROM MPPack_Harvest_Luxury_Data
WHERE YieldType1 IS NOT NULL;

-- Luxury resources (secondary yield)
INSERT OR REPLACE INTO Resource_Harvests (ResourceType, YieldType, Amount, PrereqTech)
SELECT ResourceType, YieldType2, Amount2, PrereqTech
FROM MPPack_Harvest_Luxury_Data
WHERE YieldType2 IS NOT NULL AND Amount2 > 0;

DROP TABLE IF EXISTS MPPack_Harvest_Luxury_Raw;
DROP TABLE IF EXISTS MPPack_Harvest_Luxury_Base;
DROP TABLE IF EXISTS MPPack_Harvest_Luxury_Data;

-- Ensure affected technologies have non-NULL Description tags so Tech Tree displays harvest unlock notes
UPDATE Technologies SET Description = 'LOC_TECH_IRRIGATION_DESCRIPTION'
WHERE TechnologyType = 'TECH_IRRIGATION' AND (Description IS NULL OR Description = '');
UPDATE Technologies SET Description = 'LOC_TECH_MINING_DESCRIPTION'
WHERE TechnologyType = 'TECH_MINING' AND (Description IS NULL OR Description = '');
UPDATE Technologies SET Description = 'LOC_TECH_MASONRY_DESCRIPTION'
WHERE TechnologyType = 'TECH_MASONRY' AND (Description IS NULL OR Description = '');
UPDATE Technologies SET Description = 'LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION'
WHERE TechnologyType = 'TECH_ANIMAL_HUSBANDRY' AND (Description IS NULL OR Description = '');
UPDATE Technologies SET Description = 'LOC_TECH_SAILING_DESCRIPTION'
WHERE TechnologyType = 'TECH_SAILING' AND (Description IS NULL OR Description = '');
