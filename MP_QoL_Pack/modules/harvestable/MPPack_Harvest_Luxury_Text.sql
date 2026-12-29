-- ===========================================================================
-- MP_QoL_Pack: Tech Tree Descriptions for Harvestable Luxury Resources
-- Gated by Lobby Toggle: EnableHarvestLuxury
-- Appends cleanly without overwriting vanilla Chinese/English descriptions.
-- ===========================================================================

-- TECH_IRRIGATION: Plantation Luxury resources
UPDATE LocalizedText
SET Text = Text || ' 允许收获种植园类奢侈品资源。'
WHERE Tag IN ('LOC_TECH_IRRIGATION_DESCRIPTION', 'LOC_TECH_IRRIGATION_EXPANSION2_DESCRIPTION', 'LOC_TECH_IRRIGATION_XP2_DESCRIPTION')
  AND Language = 'zh_Hans_CN'
  AND Text NOT LIKE '%允许收获种植园类奢侈品资源%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'zh_Hans_CN', 'LOC_TECH_IRRIGATION_DESCRIPTION', '允许收获种植园类奢侈品资源。'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_IRRIGATION_DESCRIPTION' AND Language = 'zh_Hans_CN'
);

UPDATE LocalizedText
SET Text = Text || ' Allows harvesting Plantation Luxury resources.'
WHERE Tag IN ('LOC_TECH_IRRIGATION_DESCRIPTION', 'LOC_TECH_IRRIGATION_EXPANSION2_DESCRIPTION', 'LOC_TECH_IRRIGATION_XP2_DESCRIPTION')
  AND Language = 'en_US'
  AND Text NOT LIKE '%Allows harvesting Plantation Luxury resources%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'en_US', 'LOC_TECH_IRRIGATION_DESCRIPTION', 'Allows harvesting Plantation Luxury resources.'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_IRRIGATION_DESCRIPTION' AND Language = 'en_US'
);

-- TECH_MINING: Mine Luxury resources
UPDATE LocalizedText
SET Text = Text || ' 允许收获矿山类奢侈品资源。'
WHERE Tag IN ('LOC_TECH_MINING_DESCRIPTION', 'LOC_TECH_MINING_EXPANSION2_DESCRIPTION', 'LOC_TECH_MINING_XP2_DESCRIPTION')
  AND Language = 'zh_Hans_CN'
  AND Text NOT LIKE '%允许收获矿山类奢侈品资源%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'zh_Hans_CN', 'LOC_TECH_MINING_DESCRIPTION', '允许收获矿山类奢侈品资源。'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_MINING_DESCRIPTION' AND Language = 'zh_Hans_CN'
);

UPDATE LocalizedText
SET Text = Text || ' Allows harvesting Mine Luxury resources.'
WHERE Tag IN ('LOC_TECH_MINING_DESCRIPTION', 'LOC_TECH_MINING_EXPANSION2_DESCRIPTION', 'LOC_TECH_MINING_XP2_DESCRIPTION')
  AND Language = 'en_US'
  AND Text NOT LIKE '%Allows harvesting Mine Luxury resources%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'en_US', 'LOC_TECH_MINING_DESCRIPTION', 'Allows harvesting Mine Luxury resources.'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_MINING_DESCRIPTION' AND Language = 'en_US'
);

-- TECH_MASONRY: Quarry Luxury resources
UPDATE LocalizedText
SET Text = Text || ' 允许收获采石场类奢侈品资源。'
WHERE Tag IN ('LOC_TECH_MASONRY_DESCRIPTION', 'LOC_TECH_MASONRY_EXPANSION2_DESCRIPTION', 'LOC_TECH_MASONRY_XP2_DESCRIPTION')
  AND Language = 'zh_Hans_CN'
  AND Text NOT LIKE '%允许收获采石场类奢侈品资源%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'zh_Hans_CN', 'LOC_TECH_MASONRY_DESCRIPTION', '允许收获采石场类奢侈品资源。'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_MASONRY_DESCRIPTION' AND Language = 'zh_Hans_CN'
);

UPDATE LocalizedText
SET Text = Text || ' Allows harvesting Quarry Luxury resources.'
WHERE Tag IN ('LOC_TECH_MASONRY_DESCRIPTION', 'LOC_TECH_MASONRY_EXPANSION2_DESCRIPTION', 'LOC_TECH_MASONRY_XP2_DESCRIPTION')
  AND Language = 'en_US'
  AND Text NOT LIKE '%Allows harvesting Quarry Luxury resources%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'en_US', 'LOC_TECH_MASONRY_DESCRIPTION', 'Allows harvesting Quarry Luxury resources.'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_MASONRY_DESCRIPTION' AND Language = 'en_US'
);

-- TECH_ANIMAL_HUSBANDRY: Camp Luxury resources
UPDATE LocalizedText
SET Text = Text || ' 允许收获营地类奢侈品资源。'
WHERE Tag IN ('LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION', 'LOC_TECH_ANIMAL_HUSBANDRY_EXPANSION2_DESCRIPTION', 'LOC_TECH_ANIMAL_HUSBANDRY_XP2_DESCRIPTION')
  AND Language = 'zh_Hans_CN'
  AND Text NOT LIKE '%允许收获营地类奢侈品资源%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'zh_Hans_CN', 'LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION', '允许收获营地类奢侈品资源。'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION' AND Language = 'zh_Hans_CN'
);

UPDATE LocalizedText
SET Text = Text || ' Allows harvesting Camp Luxury resources.'
WHERE Tag IN ('LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION', 'LOC_TECH_ANIMAL_HUSBANDRY_EXPANSION2_DESCRIPTION', 'LOC_TECH_ANIMAL_HUSBANDRY_XP2_DESCRIPTION')
  AND Language = 'en_US'
  AND Text NOT LIKE '%Allows harvesting Camp Luxury resources%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'en_US', 'LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION', 'Allows harvesting Camp Luxury resources.'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_ANIMAL_HUSBANDRY_DESCRIPTION' AND Language = 'en_US'
);

-- TECH_SAILING: Sea Luxury resources
UPDATE LocalizedText
SET Text = Text || ' 允许收获海上奢侈品资源。'
WHERE Tag IN ('LOC_TECH_SAILING_DESCRIPTION', 'LOC_TECH_SAILING_EXPANSION2_DESCRIPTION', 'LOC_TECH_SAILING_XP2_DESCRIPTION')
  AND Language = 'zh_Hans_CN'
  AND Text NOT LIKE '%允许收获海上奢侈品资源%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'zh_Hans_CN', 'LOC_TECH_SAILING_DESCRIPTION', '允许收获海上奢侈品资源。'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_SAILING_DESCRIPTION' AND Language = 'zh_Hans_CN'
);

UPDATE LocalizedText
SET Text = Text || ' Allows harvesting Sea Luxury resources.'
WHERE Tag IN ('LOC_TECH_SAILING_DESCRIPTION', 'LOC_TECH_SAILING_EXPANSION2_DESCRIPTION', 'LOC_TECH_SAILING_XP2_DESCRIPTION')
  AND Language = 'en_US'
  AND Text NOT LIKE '%Allows harvesting Sea Luxury resources%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'en_US', 'LOC_TECH_SAILING_DESCRIPTION', 'Allows harvesting Sea Luxury resources.'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_SAILING_DESCRIPTION' AND Language = 'en_US'
);
