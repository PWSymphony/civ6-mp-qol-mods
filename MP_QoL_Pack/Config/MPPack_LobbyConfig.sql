-- ===========================================================================
-- MP_QoL_Pack FrontEnd Lobby Configuration
-- Independent host toggles in Advanced Options (all default ON):
--   1. Harvestable Luxury Resources
--   2. Harvestable Strategic & Artifact Resources
--   3. Removable Special Features (Floodplains & Reefs)
--   4. Vanilla Bug Fixes (P0-P1 non-controversial gameplay & UI fixes)
-- ===========================================================================
INSERT OR IGNORE INTO Parameters(ParameterId, Name, Description, Domain, DefaultValue, ConfigurationGroup, ConfigurationId, GroupId, SortIndex) VALUES
('MPPACK_HARVEST_LUXURY',    'LOC_MPPACK_HARVEST_LUXURY_NAME',    'LOC_MPPACK_HARVEST_LUXURY_DESC',    'bool', 1, 'Game', 'MPPACK_HARVEST_LUXURY',    'AdvancedOptions', 1800),
('MPPACK_HARVEST_STRATEGIC', 'LOC_MPPACK_HARVEST_STRATEGIC_NAME', 'LOC_MPPACK_HARVEST_STRATEGIC_DESC', 'bool', 1, 'Game', 'MPPACK_HARVEST_STRATEGIC', 'AdvancedOptions', 1801),
('MPPACK_REMOVE_FEATURES',   'LOC_MPPACK_REMOVE_FEATURES_NAME',   'LOC_MPPACK_REMOVE_FEATURES_DESC',   'bool', 1, 'Game', 'MPPACK_REMOVE_FEATURES',   'AdvancedOptions', 1802),
('MPPACK_VANILLA_BUGFIXES',  'LOC_MPPACK_VANILLA_BUGFIXES_NAME',  'LOC_MPPACK_VANILLA_BUGFIXES_DESC',  'bool', 1, 'Game', 'MPPACK_VANILLA_BUGFIXES',  'AdvancedOptions', 1803);
