-- ===========================================================================
-- MP_QoL_Pack: Vampire Castle & Vampire Unit Description Additions
-- Appends shared build charge recovery rules cleanly without overwriting
-- official Ethiopia DLC descriptions. Safe 0-row no-op if DLC is absent.
-- ===========================================================================

-- Vampire Castle Description (zh_Hans_CN)
UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN '劳动力恢复（全帝国共享）：每在己方或无主且未掠夺的吸血鬼城堡中累计驻守 10 回合（标准速度，随游戏速度缩放；每回合最多计 1 次），或由吸血鬼累计击败 5 个单位，所有当前劳动力低于 3 点的吸血鬼均恢复 1 点劳动力（单只上限 3 点，城堡总数量上限不变）。'
    ELSE Text || '[NEWLINE][NEWLINE]劳动力恢复（全帝国共享）：每在己方或无主且未掠夺的吸血鬼城堡中累计驻守 10 回合（标准速度，随游戏速度缩放；每回合最多计 1 次），或由吸血鬼累计击败 5 个单位，所有当前劳动力低于 3 点的吸血鬼均恢复 1 点劳动力（单只上限 3 点，城堡总数量上限不变）。'
END
WHERE Tag = 'LOC_IMPROVEMENT_VAMPIRE_CASTLE_DESCRIPTION'
  AND Language = 'zh_Hans_CN'
  AND COALESCE(Text, '') NOT LIKE '%劳动力恢复（全帝国共享）%';

-- Vampire Castle Description (en_US)
UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN 'Build Charge Recovery (Empire-Shared): Accumulating 10 turns (Standard speed, scaled by game speed; max +1 per turn) with a Vampire stationed on an unpillaged owned/neutral Vampire Castle, or defeating 5 units with Vampires, restores +1 Build Charge to all Vampires currently below 3 charges (max 3 charges per Vampire; castle limit unchanged).'
    ELSE Text || '[NEWLINE][NEWLINE]Build Charge Recovery (Empire-Shared): Accumulating 10 turns (Standard speed, scaled by game speed; max +1 per turn) with a Vampire stationed on an unpillaged owned/neutral Vampire Castle, or defeating 5 units with Vampires, restores +1 Build Charge to all Vampires currently below 3 charges (max 3 charges per Vampire; castle limit unchanged).'
END
WHERE Tag = 'LOC_IMPROVEMENT_VAMPIRE_CASTLE_DESCRIPTION'
  AND Language = 'en_US'
  AND COALESCE(Text, '') NOT LIKE '%Build Charge Recovery (Empire-Shared)%';

-- Vampire Unit Description (zh_Hans_CN)
UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN '劳动力恢复（全帝国共享）：解锁吸血鬼城堡后，在未掠夺的吸血鬼城堡累计驻守 10 回合（标准速度，随游戏速度缩放）或累计击败 5 个单位，所有未满 3 点劳动力的吸血鬼恢复 1 点劳动力（上限 3 点）。'
    ELSE Text || '[NEWLINE][NEWLINE]劳动力恢复（全帝国共享）：解锁吸血鬼城堡后，在未掠夺的吸血鬼城堡累计驻守 10 回合（标准速度，随游戏速度缩放）或累计击败 5 个单位，所有未满 3 点劳动力的吸血鬼恢复 1 点劳动力（上限 3 点）。'
END
WHERE Tag = 'LOC_UNIT_VAMPIRE_DESCRIPTION'
  AND Language = 'zh_Hans_CN'
  AND COALESCE(Text, '') NOT LIKE '%劳动力恢复（全帝国共享）%';

-- Vampire Unit Description (en_US)
UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN 'Build Charge Recovery (Empire-Shared): After unlocking Vampire Castles, accumulating 10 turns (Standard speed, scaled by game speed) stationed in an unpillaged Vampire Castle or defeating 5 units restores +1 Build Charge to all Vampires below 3 charges (max 3).'
    ELSE Text || '[NEWLINE][NEWLINE]Build Charge Recovery (Empire-Shared): After unlocking Vampire Castles, accumulating 10 turns (Standard speed, scaled by game speed) stationed in an unpillaged Vampire Castle or defeating 5 units restores +1 Build Charge to all Vampires below 3 charges (max 3).'
END
WHERE Tag = 'LOC_UNIT_VAMPIRE_DESCRIPTION'
  AND Language = 'en_US'
  AND COALESCE(Text, '') NOT LIKE '%Build Charge Recovery (Empire-Shared)%';
