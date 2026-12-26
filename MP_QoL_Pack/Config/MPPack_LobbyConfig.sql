-- ===========================================================================
-- MP_QoL_Pack FrontEnd Lobby Configuration
-- Allows hosts to optionally toggle Removable Resources & Features (default ON)
-- ===========================================================================
INSERT OR IGNORE INTO Parameters(ParameterId, Name, Description, Domain, DefaultValue, ConfigurationGroup, ConfigurationId, GroupId, SortIndex) VALUES
('MPPACK_ENABLE_HARVESTABLE_RESOURCES', 'LOC_MPPACK_HARVESTABLE_NAME', 'LOC_MPPACK_HARVESTABLE_DESC', 'bool', 1, 'Game', 'MPPACK_ENABLE_HARVESTABLE_RESOURCES', 'AdvancedOptions', 1800);
