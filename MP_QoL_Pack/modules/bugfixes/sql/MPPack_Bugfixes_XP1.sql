-- ===========================================================================
-- MP_QoL_Pack — Vanilla Bug Fixes (Expansion1 / Shared XP1+XP2)
-- ===========================================================================

INSERT OR IGNORE INTO Types (Type, Kind) VALUES ('PSEUDOYIELD_GOLDENAGE_POINT', 'KIND_PSEUDOYIELD');

UPDATE OR IGNORE AiFavoredItems SET Item = 'TECH_SAILING'           WHERE Item = 'TECH_SALING';
DELETE FROM AiFavoredItems WHERE Item = 'TECH_SALING';
UPDATE OR IGNORE AiFavoredItems SET Item = 'TECH_REPLACEABLE_PARTS' WHERE Item = 'TECH_REPLACABLE_PARTS';
DELETE FROM AiFavoredItems WHERE Item = 'TECH_REPLACABLE_PARTS';
UPDATE OR IGNORE AiFavoredItems SET Item = 'TECH_GUNPOWDER'         WHERE Item = 'TECH_GUNPOWER';
DELETE FROM AiFavoredItems WHERE Item = 'TECH_GUNPOWER';

DELETE FROM AiFavoredItems WHERE ListType = 'WilhelminaEmergencyAllianceList' AND Item = 'DIPLOACTION_ALLIANCE_MILITARY_EMERGENCY(NOT_IN_YET)';
DELETE FROM AiFavoredItems WHERE ListType = 'IronConfederacyDiplomacy'        AND Item = 'DIPLOACTION_ALLIANCE_TEAMUP';
