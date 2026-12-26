-- ===========================================================================
-- Haikesi_Cosplay_Mode.sql — Cosplay 模式（NW_HAIKESI_COSPLAY_MODE）开启时按需加载
--
-- 仅当 NW_HAIKESI_COSPLAY_MODE 配置参数 = 1 时，由 modinfo 的 ActionCriteria
-- (ConfigurationValueMatches) 加载本文件：
--   ① 大幅提高评荐(MIMICRUNE)随机权重：100 → 10000（显著高于池内其他海克斯）
--   ② 允许重复选择：IsRepeatable=1（覆盖 Haikesi_Relics.sql 末尾的全局不可重复）
--
-- 必须在 Haikesi_Relics.sql（含末尾全局 IsRepeatable=0）之后加载（LoadOrder 更高）。
-- ===========================================================================

UPDATE Haikesi_Relics SET Weight = 50000 WHERE RelicType = 'MIMICRUNE';
UPDATE Haikesi_Relics SET IsRepeatable = 1 WHERE RelicType = 'MIMICRUNE';
