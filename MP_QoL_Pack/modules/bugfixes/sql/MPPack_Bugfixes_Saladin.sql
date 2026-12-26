-- ===========================================================================
-- MP_QoL_Pack — Vanilla Bug Fixes (Saladin Agenda DLC Fix)
-- [P1-D5] Re-create missing AGENDA_AYYUBID_DYNASTY modifier lost in Leader Pass.
-- ===========================================================================

INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId, SubjectRequirementSetId)
SELECT 'AGENDA_AYYUBID_DYNASTY', 'MODIFIER_PLAYER_DIPLOMACY_AGENDA_AYYUBID_DYNASTY', 'ON_TURN_STARTED', 'PLAYER_IS_MAJOR_CIV_KNOWN_10_TURNS'
WHERE EXISTS (SELECT 1 FROM Traits WHERE TraitType = 'TRAIT_AGENDA_AYYUBID_DYNASTY')
  AND EXISTS (SELECT 1 FROM DynamicModifiers WHERE ModifierType = 'MODIFIER_PLAYER_DIPLOMACY_AGENDA_AYYUBID_DYNASTY');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'AGENDA_AYYUBID_DYNASTY', 'StatementKey', 'AGENDA_AYYUBID_DYNASTY_WARNING'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'AGENDA_AYYUBID_DYNASTY');

INSERT OR IGNORE INTO ModifierStrings (ModifierId, Context, Text)
SELECT 'AGENDA_AYYUBID_DYNASTY', 'Sample', 'LOC_TOOLTIP_SAMPLE_DIPLOMACY_ALL'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'AGENDA_AYYUBID_DYNASTY');

INSERT OR IGNORE INTO TraitModifiers (TraitType, ModifierId)
SELECT 'TRAIT_AGENDA_AYYUBID_DYNASTY', 'AGENDA_AYYUBID_DYNASTY'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'AGENDA_AYYUBID_DYNASTY')
  AND EXISTS (SELECT 1 FROM Traits WHERE TraitType = 'TRAIT_AGENDA_AYYUBID_DYNASTY');
