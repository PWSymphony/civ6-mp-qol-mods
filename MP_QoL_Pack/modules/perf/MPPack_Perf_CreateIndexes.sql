-- ===========================================================================
-- MP_QoL_Pack Performance Module: Temporary Load-Time Foreign-Key Indexes
--
-- Adapted from Civ6 Performance (MIT License, Copyright (c) 2026 bingyang1132)
-- https://github.com/bingyang1132/civ6-performance
--
-- Why: Civ 6 applies all mod SQL/XML updates inside one transaction with
-- PRAGMA foreign_keys=ON and defer_foreign_keys=ON. While deferred foreign-key
-- checks are outstanding, inserts/deletes on parent tables (Modifiers,
-- RequirementSets, Requirements, Types) cause SQLite to full-scan unindexed
-- child tables per row.
--
-- These 8 non-unique indexes cover base-game tables only and were verified not
-- to alter rowid / GameInfo Index ordering. MPPack_Perf_DropIndexes.sql drops
-- all 8 at LoadOrder 100000000 so the runtime database schema and row order
-- remain 100% identical to vanilla (zero multiplayer sync impact).
-- ===========================================================================

CREATE INDEX IF NOT EXISTS MPPACK_PERF_IX_Modifiers_OwnerRequirementSetId ON Modifiers(OwnerRequirementSetId);
CREATE INDEX IF NOT EXISTS MPPACK_PERF_IX_Modifiers_SubjectRequirementSetId ON Modifiers(SubjectRequirementSetId);
CREATE INDEX IF NOT EXISTS MPPACK_PERF_IX_RequirementSetRequirements_RequirementId ON RequirementSetRequirements(RequirementId);
CREATE INDEX IF NOT EXISTS MPPACK_PERF_IX_TraitModifiers_ModifierId ON TraitModifiers(ModifierId);
CREATE INDEX IF NOT EXISTS MPPACK_PERF_IX_DynamicModifiers_CollectionType ON DynamicModifiers(CollectionType);
CREATE INDEX IF NOT EXISTS MPPACK_PERF_IX_DynamicModifiers_EffectType ON DynamicModifiers(EffectType);
CREATE INDEX IF NOT EXISTS MPPACK_PERF_IX_UnitAbilityModifiers_ModifierId ON UnitAbilityModifiers(ModifierId);
CREATE INDEX IF NOT EXISTS MPPACK_PERF_IX_DistrictModifiers_ModifierId ON DistrictModifiers(ModifierId);
