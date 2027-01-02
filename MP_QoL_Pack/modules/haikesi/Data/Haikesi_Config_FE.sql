-- ===========================================================================
-- Haikesi_Config_FE.sql — 海克斯大乱斗 FrontEnd 游戏模式配置
-- ===========================================================================

INSERT OR IGNORE INTO Parameters(ParameterId, Name, Description, Domain, DefaultValue, ConfigurationGroup, ConfigurationId, GroupId, SortIndex) VALUES
('NW_HAIKESI_MODE', 'LOC_NW_HAIKESI_MODE_NAME', 'LOC_NW_HAIKESI_MODE_DESC', 'NwHaikesiMode', 0, 'Game', 'NW_HAIKESI_MODE', 'AdvancedOptions', 1700),
('NW_HAIKESI_AI_RELIC', 'LOC_NW_HAIKESI_AI_RELIC_NAME', 'LOC_NW_HAIKESI_AI_RELIC_DESC', 'bool', 0, 'Game', 'NW_HAIKESI_AI_RELIC', 'AdvancedOptions', 1701),
('NW_HAIKESI_COSPLAY_MODE', 'LOC_NW_HAIKESI_COSPLAY_MODE_NAME', 'LOC_NW_HAIKESI_COSPLAY_MODE_DESC', 'bool', 0, 'Game', 'NW_HAIKESI_COSPLAY_MODE', 'AdvancedOptions', 1702),
('NW_HAIKESI_MAX_RELICS', 'LOC_NW_HAIKESI_MAX_RELICS_NAME', 'LOC_NW_HAIKESI_MAX_RELICS_DESC', 'NwHaikesiMaxRelics', 10, 'Game', 'NW_HAIKESI_MAX_RELICS', 'AdvancedOptions', 1703);

INSERT OR IGNORE INTO DomainValues(Domain, Value, Name, Description, SortIndex) VALUES
('NwHaikesiMode', 0, 'LOC_NW_HAIKESI_MODE_CLASSIC_NAME', 'LOC_NW_HAIKESI_MODE_CLASSIC_DESC', 10),
('NwHaikesiMode', 1, 'LOC_NW_HAIKESI_MODE_HAIKESI_NAME', 'LOC_NW_HAIKESI_MODE_HAIKESI_DESC', 20),
('NwHaikesiMode', 2, 'LOC_NW_HAIKESI_MODE_PVE_NAME',     'LOC_NW_HAIKESI_MODE_PVE_DESC',     30),
('NwHaikesiMode', 3, 'LOC_NW_HAIKESI_MODE_DEV_NAME',      'LOC_NW_HAIKESI_MODE_DEV_DESC',     40),
('NwHaikesiMode', 4, 'LOC_NW_HAIKESI_MODE_MP_NAME',       'LOC_NW_HAIKESI_MODE_MP_DESC',      50);

INSERT OR IGNORE INTO DomainValues(Domain, Value, Name, Description, SortIndex) VALUES
('NwHaikesiMaxRelics',  0, 'LOC_NW_HAIKESI_MAX_RELICS_0_NAME',  'LOC_NW_HAIKESI_MAX_RELICS_0_DESC',  10),
('NwHaikesiMaxRelics',  3, 'LOC_NW_HAIKESI_MAX_RELICS_3_NAME',  'LOC_NW_HAIKESI_MAX_RELICS_3_DESC',  20),
('NwHaikesiMaxRelics',  5, 'LOC_NW_HAIKESI_MAX_RELICS_5_NAME',  'LOC_NW_HAIKESI_MAX_RELICS_5_DESC',  30),
('NwHaikesiMaxRelics',  6, 'LOC_NW_HAIKESI_MAX_RELICS_6_NAME',  'LOC_NW_HAIKESI_MAX_RELICS_6_DESC',  40),
('NwHaikesiMaxRelics',  8, 'LOC_NW_HAIKESI_MAX_RELICS_8_NAME',  'LOC_NW_HAIKESI_MAX_RELICS_8_DESC',  50),
('NwHaikesiMaxRelics', 10, 'LOC_NW_HAIKESI_MAX_RELICS_10_NAME', 'LOC_NW_HAIKESI_MAX_RELICS_10_DESC', 60),
('NwHaikesiMaxRelics', 12, 'LOC_NW_HAIKESI_MAX_RELICS_12_NAME', 'LOC_NW_HAIKESI_MAX_RELICS_12_DESC', 70),
('NwHaikesiMaxRelics', 15, 'LOC_NW_HAIKESI_MAX_RELICS_15_NAME', 'LOC_NW_HAIKESI_MAX_RELICS_15_DESC', 80),
('NwHaikesiMaxRelics', 20, 'LOC_NW_HAIKESI_MAX_RELICS_20_NAME', 'LOC_NW_HAIKESI_MAX_RELICS_20_DESC', 90);
