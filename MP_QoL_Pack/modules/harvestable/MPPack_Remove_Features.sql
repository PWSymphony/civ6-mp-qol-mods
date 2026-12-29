-- =======================================================================================================================
-- MP_QoL_Pack: Removable Special Features (Optional Lobby Toggle: MPPACK_REMOVE_FEATURES)
--   - Floodplains (Desert / Grassland / Plains): Removable upon researching Irrigation (TECH_IRRIGATION)
--   - Reefs: Removable upon researching Engineering (TECH_ENGINEERING)
--   - Preserves Features_XP2.ValidDistrictPlacement = 1 (placing a district does NOT auto-remove Floodplains;
--     after researching Irrigation, Builders can manually spend 1 charge to clear Floodplains under non-Dam districts).
--   - Ensures Irrigation & Engineering have non-NULL Description tags so Tech Tree displays the unlock tooltip.
-- =======================================================================================================================

UPDATE Features
SET RemoveTech = 'TECH_IRRIGATION', Removable = 1
WHERE FeatureType IN (
    'FEATURE_FLOODPLAINS',
    'FEATURE_FLOODPLAINS_GRASSLAND',
    'FEATURE_FLOODPLAINS_PLAINS'
);

UPDATE Features
SET RemoveTech = 'TECH_ENGINEERING', Removable = 1
WHERE FeatureType = 'FEATURE_REEF';

UPDATE Technologies
SET Description = 'LOC_TECH_IRRIGATION_DESCRIPTION'
WHERE TechnologyType = 'TECH_IRRIGATION'
  AND (Description IS NULL OR Description = '');

UPDATE Technologies
SET Description = 'LOC_TECH_ENGINEERING_DESCRIPTION'
WHERE TechnologyType = 'TECH_ENGINEERING'
  AND (Description IS NULL OR Description = '');
