-- ===========================================================================
-- MP_QoL_Pack Performance Module: Drop Temporary Load-Time Indexes
--
-- Runs at LoadOrder 100000000 (after all mod database updates) to remove the
-- 8 temporary indexes created by MPPack_Perf_CreateIndexes.sql so the runtime
-- database schema matches vanilla identically.
-- ===========================================================================

DROP INDEX IF EXISTS MPPACK_PERF_IX_Modifiers_OwnerRequirementSetId;
DROP INDEX IF EXISTS MPPACK_PERF_IX_Modifiers_SubjectRequirementSetId;
DROP INDEX IF EXISTS MPPACK_PERF_IX_RequirementSetRequirements_RequirementId;
DROP INDEX IF EXISTS MPPACK_PERF_IX_TraitModifiers_ModifierId;
DROP INDEX IF EXISTS MPPACK_PERF_IX_DynamicModifiers_CollectionType;
DROP INDEX IF EXISTS MPPACK_PERF_IX_DynamicModifiers_EffectType;
DROP INDEX IF EXISTS MPPACK_PERF_IX_UnitAbilityModifiers_ModifierId;
DROP INDEX IF EXISTS MPPACK_PERF_IX_DistrictModifiers_ModifierId;
