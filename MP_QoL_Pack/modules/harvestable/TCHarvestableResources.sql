-- =======================================================================================================================
-- Removable Resources and Features (MP Optimized SQL)
-- Keeps exact original gameplay rules:
--   - All Bonus, Luxury, Strategic, and Artifact resources harvestable
--   - FEATURE_FLOODPLAINS and FEATURE_REEF removable at TECH_ENGINEERING
-- Improvements:
--   - Deterministic deduplication per ResourceType (safe against multi-improvement resources / DLCs)
--   - Safe COALESCE on RevealedEra
--   - Uses TEMP tables & standard SQLite syntax
--   - Preserves localized Technologies.Description (no hardcoded English overwrite)
-- =======================================================================================================================

CREATE TEMP TABLE Resources_TC_Harvestable_Raw AS
SELECT
    r.ResourceType,
    ivr.ImprovementType,
    r.ResourceClassType,
    COALESCE(r.RevealedEra, 1) AS RevealedEra,
    imp.PrereqTech
FROM Resources r
LEFT JOIN Improvement_ValidResources ivr
    ON ivr.ResourceType = r.ResourceType
LEFT JOIN Improvements imp
    ON imp.ImprovementType = ivr.ImprovementType
WHERE ivr.ImprovementType IN (
        'IMPROVEMENT_FARM',
        'IMPROVEMENT_CAMP',
        'IMPROVEMENT_FISHING_BOATS',
        'IMPROVEMENT_MINE',
        'IMPROVEMENT_PASTURE',
        'IMPROVEMENT_LUMBER_MILL',
        'IMPROVEMENT_OIL_WELL',
        'IMPROVEMENT_PLANTATION',
        'IMPROVEMENT_QUARRY'
    )
    OR r.ResourceClassType = 'RESOURCECLASS_ARTIFACT';

-- Deterministic single primary improvement row per ResourceType
CREATE TEMP TABLE Resources_TC_Harvestable AS
SELECT
    ResourceType,
    MIN(ImprovementType) AS ImprovementType,
    ResourceClassType,
    MAX(RevealedEra) AS RevealedEra,
    MIN(PrereqTech) AS PrereqTech
FROM Resources_TC_Harvestable_Raw
GROUP BY ResourceType, ResourceClassType;

-- Luxury resource harvest yield definitions
CREATE TEMP TABLE Resources_TC_Harvestable_Luxury_Data AS
SELECT
    ResourceType,
    ImprovementType,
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
FROM Resources_TC_Harvestable
WHERE ResourceClassType = 'RESOURCECLASS_LUXURY';

-- Rebuild Resource_Harvests cleanly and deterministically
DELETE FROM Resource_Harvests;

-- Bonus resources (Food)
INSERT OR REPLACE INTO Resource_Harvests (ResourceType, YieldType, Amount, PrereqTech)
SELECT ResourceType, 'YIELD_FOOD', 20, PrereqTech
FROM Resources_TC_Harvestable
WHERE ResourceClassType = 'RESOURCECLASS_BONUS'
  AND ImprovementType IN (
      'IMPROVEMENT_FARM',
      'IMPROVEMENT_PLANTATION',
      'IMPROVEMENT_PASTURE',
      'IMPROVEMENT_CAMP',
      'IMPROVEMENT_FISHING_BOATS'
  );

-- Bonus resources (Production)
INSERT OR REPLACE INTO Resource_Harvests (ResourceType, YieldType, Amount, PrereqTech)
SELECT ResourceType, 'YIELD_PRODUCTION', 20, PrereqTech
FROM Resources_TC_Harvestable
WHERE ResourceClassType = 'RESOURCECLASS_BONUS'
  AND ImprovementType IN (
      'IMPROVEMENT_MINE',
      'IMPROVEMENT_QUARRY',
      'IMPROVEMENT_LUMBER_MILL',
      'IMPROVEMENT_OIL_WELL'
  );

-- Strategic resources (Production scaled by RevealedEra)
INSERT OR REPLACE INTO Resource_Harvests (ResourceType, YieldType, Amount, PrereqTech)
SELECT ResourceType, 'YIELD_PRODUCTION', RevealedEra * 10 + 15, PrereqTech
FROM Resources_TC_Harvestable
WHERE ResourceClassType = 'RESOURCECLASS_STRATEGIC';

-- Luxury resources (primary yield)
INSERT OR REPLACE INTO Resource_Harvests (ResourceType, YieldType, Amount, PrereqTech)
SELECT ResourceType, YieldType1, Amount1, PrereqTech
FROM Resources_TC_Harvestable_Luxury_Data
WHERE YieldType1 IS NOT NULL;

-- Luxury resources (secondary yield)
INSERT OR REPLACE INTO Resource_Harvests (ResourceType, YieldType, Amount, PrereqTech)
SELECT ResourceType, YieldType2, Amount2, PrereqTech
FROM Resources_TC_Harvestable_Luxury_Data
WHERE YieldType2 IS NOT NULL AND Amount2 > 0;

-- Artifact resources
INSERT OR REPLACE INTO Resource_Harvests (ResourceType, YieldType, Amount, PrereqTech)
SELECT ResourceType, 'YIELD_CULTURE', 100, PrereqTech
FROM Resources_TC_Harvestable
WHERE ResourceClassType = 'RESOURCECLASS_ARTIFACT';

-- Allow removal of Floodplains and Reefs at Engineering (exact original scope)
UPDATE Features
SET RemoveTech = 'TECH_ENGINEERING', Removable = 1
WHERE FeatureType IN ('FEATURE_FLOODPLAINS', 'FEATURE_REEF');

-- Cleanup temp tables
DROP TABLE IF EXISTS Resources_TC_Harvestable_Raw;
DROP TABLE IF EXISTS Resources_TC_Harvestable;
DROP TABLE IF EXISTS Resources_TC_Harvestable_Luxury_Data;
