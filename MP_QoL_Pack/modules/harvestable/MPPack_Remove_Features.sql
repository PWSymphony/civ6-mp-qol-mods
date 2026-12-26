-- =======================================================================================================================
-- MP_QoL_Pack: Removable Special Features (Optional Lobby Toggle: MPPACK_REMOVE_FEATURES)
-- Allows Builders to remove Floodplains (Desert / Grassland / Plains) and Reefs upon researching Engineering.
-- =======================================================================================================================

UPDATE Features
SET RemoveTech = 'TECH_ENGINEERING', Removable = 1
WHERE FeatureType IN (
    'FEATURE_FLOODPLAINS',
    'FEATURE_FLOODPLAINS_GRASSLAND',
    'FEATURE_FLOODPLAINS_PLAINS',
    'FEATURE_REEF'
);
