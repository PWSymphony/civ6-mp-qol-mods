-- =======================================================================================================================
-- MP_QoL_Pack: Harvestable Strategic & Artifact Resources (Optional Lobby Toggle: MPPACK_HARVEST_STRATEGIC)
-- Deterministic SQLite; preserves vanilla Bonus resource harvests without DELETE FROM Resource_Harvests.
-- =======================================================================================================================

CREATE TEMP TABLE MPPack_Harvest_Strategic_Raw AS
SELECT
    r.ResourceType,
    r.ResourceClassType,
    COALESCE(r.RevealedEra, 1) AS RevealedEra,
    imp.PrereqTech
FROM Resources r
LEFT JOIN Improvement_ValidResources ivr
    ON ivr.ResourceType = r.ResourceType
LEFT JOIN Improvements imp
    ON imp.ImprovementType = ivr.ImprovementType
WHERE (
        r.ResourceClassType = 'RESOURCECLASS_STRATEGIC'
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
        )
      )
   OR r.ResourceClassType = 'RESOURCECLASS_ARTIFACT';

-- Deterministic deduplication per ResourceType (handles multi-improvement resources like Oil)
CREATE TEMP TABLE MPPack_Harvest_Strategic_Base AS
SELECT
    ResourceType,
    ResourceClassType,
    MAX(RevealedEra) AS RevealedEra,
    MIN(PrereqTech) AS PrereqTech
FROM MPPack_Harvest_Strategic_Raw
GROUP BY ResourceType, ResourceClassType;

-- Strategic resources (Production scaled by RevealedEra)
INSERT OR REPLACE INTO Resource_Harvests (ResourceType, YieldType, Amount, PrereqTech)
SELECT ResourceType, 'YIELD_PRODUCTION', RevealedEra * 10 + 15, PrereqTech
FROM MPPack_Harvest_Strategic_Base
WHERE ResourceClassType = 'RESOURCECLASS_STRATEGIC';

-- Artifact resources (Antiquity Sites & Shipwrecks)
INSERT OR REPLACE INTO Resource_Harvests (ResourceType, YieldType, Amount, PrereqTech)
SELECT ResourceType, 'YIELD_CULTURE', 100, PrereqTech
FROM MPPack_Harvest_Strategic_Base
WHERE ResourceClassType = 'RESOURCECLASS_ARTIFACT';

DROP TABLE IF EXISTS MPPack_Harvest_Strategic_Raw;
DROP TABLE IF EXISTS MPPack_Harvest_Strategic_Base;

-- Ensure affected technologies & civics have non-NULL Description tags so Tech/Civic Tree displays harvest unlock notes
UPDATE Technologies SET Description = 'LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION'
WHERE TechnologyType = 'TECH_ANIMAL_HUSBANDRY' AND (Description IS NULL OR Description = '');
UPDATE Technologies SET Description = 'LOC_TECH_MINING_DESCRIPTION'
WHERE TechnologyType = 'TECH_MINING' AND (Description IS NULL OR Description = '');
UPDATE Technologies SET Description = 'LOC_TECH_REFINING_DESCRIPTION'
WHERE TechnologyType = 'TECH_REFINING' AND (Description IS NULL OR Description = '');
UPDATE Civics SET Description = 'LOC_CIVIC_NATURAL_HISTORY_DESCRIPTION'
WHERE CivicType = 'CIVIC_NATURAL_HISTORY' AND (Description IS NULL OR Description = '');
UPDATE Civics SET Description = 'LOC_CIVIC_CULTURAL_HERITAGE_DESCRIPTION'
WHERE CivicType = 'CIVIC_CULTURAL_HERITAGE' AND (Description IS NULL OR Description = '');
