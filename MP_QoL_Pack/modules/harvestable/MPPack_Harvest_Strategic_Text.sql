-- ===========================================================================
-- MP_QoL_Pack: Tech & Civic Tree Descriptions for Harvestable Strategic & Artifacts
-- Gated by Lobby Toggle: EnableHarvestStrategic
-- Appends cleanly without overwriting vanilla Chinese/English descriptions.
-- ===========================================================================

-- TECH_ANIMAL_HUSBANDRY: Pasture Strategic resources (Horses)
UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN '允许收获已显示的牧场类战略资源（马）。'
    ELSE Text || ' 允许收获已显示的牧场类战略资源（马）。'
END
WHERE Tag IN ('LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION', 'LOC_TECH_ANIMAL_HUSBANDRY_EXPANSION1_DESCRIPTION', 'LOC_TECH_ANIMAL_HUSBANDRY_EXPANSION2_DESCRIPTION', 'LOC_TECH_ANIMAL_HUSBANDRY_XP2_DESCRIPTION')
  AND Language = 'zh_Hans_CN'
  AND COALESCE(Text, '') NOT LIKE '%允许收获已显示的牧场类战略资源%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'zh_Hans_CN', 'LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION', '允许收获已显示的牧场类战略资源（马）。'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION' AND Language = 'zh_Hans_CN'
);

UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN 'Allows harvesting revealed Pasture Strategic resources (Horses).'
    ELSE Text || ' Allows harvesting revealed Pasture Strategic resources (Horses).'
END
WHERE Tag IN ('LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION', 'LOC_TECH_ANIMAL_HUSBANDRY_EXPANSION1_DESCRIPTION', 'LOC_TECH_ANIMAL_HUSBANDRY_EXPANSION2_DESCRIPTION', 'LOC_TECH_ANIMAL_HUSBANDRY_XP2_DESCRIPTION')
  AND Language = 'en_US'
  AND COALESCE(Text, '') NOT LIKE '%Allows harvesting revealed Pasture Strategic resources%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'en_US', 'LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION', 'Allows harvesting revealed Pasture Strategic resources (Horses).'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION' AND Language = 'en_US'
);

-- TECH_MINING: Mine Strategic resources (Iron, Niter, Coal, Aluminum, Uranium)
UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN '允许收获已显示的矿山类战略资源（铁、硝石、煤、铝、铀）。'
    ELSE Text || ' 允许收获已显示的矿山类战略资源（铁、硝石、煤、铝、铀）。'
END
WHERE Tag IN ('LOC_TECH_MINING_DESCRIPTION', 'LOC_TECH_MINING_EXPANSION1_DESCRIPTION', 'LOC_TECH_MINING_EXPANSION2_DESCRIPTION', 'LOC_TECH_MINING_XP2_DESCRIPTION')
  AND Language = 'zh_Hans_CN'
  AND COALESCE(Text, '') NOT LIKE '%允许收获已显示的矿山类战略资源%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'zh_Hans_CN', 'LOC_TECH_MINING_DESCRIPTION', '允许收获已显示的矿山类战略资源（铁、硝石、煤、铝、铀）。'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_MINING_DESCRIPTION' AND Language = 'zh_Hans_CN'
);

UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN 'Allows harvesting revealed Mine Strategic resources (Iron, Niter, Coal, Aluminum, Uranium).'
    ELSE Text || ' Allows harvesting revealed Mine Strategic resources (Iron, Niter, Coal, Aluminum, Uranium).'
END
WHERE Tag IN ('LOC_TECH_MINING_DESCRIPTION', 'LOC_TECH_MINING_EXPANSION1_DESCRIPTION', 'LOC_TECH_MINING_EXPANSION2_DESCRIPTION', 'LOC_TECH_MINING_XP2_DESCRIPTION')
  AND Language = 'en_US'
  AND COALESCE(Text, '') NOT LIKE '%Allows harvesting revealed Mine Strategic resources%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'en_US', 'LOC_TECH_MINING_DESCRIPTION', 'Allows harvesting revealed Mine Strategic resources (Iron, Niter, Coal, Aluminum, Uranium).'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_MINING_DESCRIPTION' AND Language = 'en_US'
);

-- TECH_REFINING: Oil Strategic resources
UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN '允许收获已显示的石油资源。'
    ELSE Text || ' 允许收获已显示的石油资源。'
END
WHERE Tag IN ('LOC_TECH_REFINING_DESCRIPTION', 'LOC_TECH_REFINING_EXPANSION1_DESCRIPTION', 'LOC_TECH_REFINING_EXPANSION2_DESCRIPTION', 'LOC_TECH_REFINING_XP2_DESCRIPTION')
  AND Language = 'zh_Hans_CN'
  AND COALESCE(Text, '') NOT LIKE '%允许收获已显示的石油资源%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'zh_Hans_CN', 'LOC_TECH_REFINING_DESCRIPTION', '允许收获已显示的石油资源。'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_REFINING_DESCRIPTION' AND Language = 'zh_Hans_CN'
);

UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN 'Allows harvesting revealed Oil resources.'
    ELSE Text || ' Allows harvesting revealed Oil resources.'
END
WHERE Tag IN ('LOC_TECH_REFINING_DESCRIPTION', 'LOC_TECH_REFINING_EXPANSION1_DESCRIPTION', 'LOC_TECH_REFINING_EXPANSION2_DESCRIPTION', 'LOC_TECH_REFINING_XP2_DESCRIPTION')
  AND Language = 'en_US'
  AND COALESCE(Text, '') NOT LIKE '%Allows harvesting revealed Oil resources%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'en_US', 'LOC_TECH_REFINING_DESCRIPTION', 'Allows harvesting revealed Oil resources.'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_REFINING_DESCRIPTION' AND Language = 'en_US'
);

-- CIVIC_NATURAL_HISTORY: Antiquity Sites
UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN '允许建造者收获古迹文物。'
    ELSE Text || ' 允许建造者收获古迹文物。'
END
WHERE Tag IN ('LOC_CIVIC_NATURAL_HISTORY_DESCRIPTION', 'LOC_CIVIC_NATURAL_HISTORY_EXPANSION1_DESCRIPTION', 'LOC_CIVIC_NATURAL_HISTORY_EXPANSION2_DESCRIPTION', 'LOC_CIVIC_NATURAL_HISTORY_XP2_DESCRIPTION')
  AND Language = 'zh_Hans_CN'
  AND COALESCE(Text, '') NOT LIKE '%允许建造者收获古迹文物%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'zh_Hans_CN', 'LOC_CIVIC_NATURAL_HISTORY_DESCRIPTION', '允许建造者收获古迹文物。'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_CIVIC_NATURAL_HISTORY_DESCRIPTION' AND Language = 'zh_Hans_CN'
);

UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN 'Allows Builders to harvest Antiquity Sites.'
    ELSE Text || ' Allows Builders to harvest Antiquity Sites.'
END
WHERE Tag IN ('LOC_CIVIC_NATURAL_HISTORY_DESCRIPTION', 'LOC_CIVIC_NATURAL_HISTORY_EXPANSION1_DESCRIPTION', 'LOC_CIVIC_NATURAL_HISTORY_EXPANSION2_DESCRIPTION', 'LOC_CIVIC_NATURAL_HISTORY_XP2_DESCRIPTION')
  AND Language = 'en_US'
  AND COALESCE(Text, '') NOT LIKE '%Allows Builders to harvest Antiquity Sites%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'en_US', 'LOC_CIVIC_NATURAL_HISTORY_DESCRIPTION', 'Allows Builders to harvest Antiquity Sites.'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_CIVIC_NATURAL_HISTORY_DESCRIPTION' AND Language = 'en_US'
);

-- CIVIC_CULTURAL_HERITAGE: Shipwrecks
UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN '允许建造者收获沉船文物。'
    ELSE Text || ' 允许建造者收获沉船文物。'
END
WHERE Tag IN ('LOC_CIVIC_CULTURAL_HERITAGE_DESCRIPTION', 'LOC_CIVIC_CULTURAL_HERITAGE_EXPANSION1_DESCRIPTION', 'LOC_CIVIC_CULTURAL_HERITAGE_EXPANSION2_DESCRIPTION', 'LOC_CIVIC_CULTURAL_HERITAGE_XP2_DESCRIPTION')
  AND Language = 'zh_Hans_CN'
  AND COALESCE(Text, '') NOT LIKE '%允许建造者收获沉船文物%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'zh_Hans_CN', 'LOC_CIVIC_CULTURAL_HERITAGE_DESCRIPTION', '允许建造者收获沉船文物。'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_CIVIC_CULTURAL_HERITAGE_DESCRIPTION' AND Language = 'zh_Hans_CN'
);

UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN 'Allows Builders to harvest Shipwrecks.'
    ELSE Text || ' Allows Builders to harvest Shipwrecks.'
END
WHERE Tag IN ('LOC_CIVIC_CULTURAL_HERITAGE_DESCRIPTION', 'LOC_CIVIC_CULTURAL_HERITAGE_EXPANSION1_DESCRIPTION', 'LOC_CIVIC_CULTURAL_HERITAGE_EXPANSION2_DESCRIPTION', 'LOC_CIVIC_CULTURAL_HERITAGE_XP2_DESCRIPTION')
  AND Language = 'en_US'
  AND COALESCE(Text, '') NOT LIKE '%Allows Builders to harvest Shipwrecks%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'en_US', 'LOC_CIVIC_CULTURAL_HERITAGE_DESCRIPTION', 'Allows Builders to harvest Shipwrecks.'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_CIVIC_CULTURAL_HERITAGE_DESCRIPTION' AND Language = 'en_US'
);
