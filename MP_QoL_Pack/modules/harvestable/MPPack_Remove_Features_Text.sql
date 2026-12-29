-- ===========================================================================
-- MP_QoL_Pack: Tech Tree Descriptions for Removable Special Features
-- Gated by Lobby Toggle: EnableRemoveFeatures
-- Appends cleanly without overwriting vanilla Chinese/English descriptions.
-- ===========================================================================

-- TECH_IRRIGATION: Floodplains (including under non-Dam districts)
UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN '允许清除泛滥平原（含非堤坝区域下的泛滥平原）。'
    ELSE Text || ' 允许清除泛滥平原（含非堤坝区域下的泛滥平原）。'
END
WHERE Tag IN ('LOC_TECH_IRRIGATION_DESCRIPTION', 'LOC_TECH_IRRIGATION_EXPANSION1_DESCRIPTION', 'LOC_TECH_IRRIGATION_EXPANSION2_DESCRIPTION', 'LOC_TECH_IRRIGATION_XP2_DESCRIPTION')
  AND Language = 'zh_Hans_CN'
  AND COALESCE(Text, '') NOT LIKE '%允许清除泛滥平原%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'zh_Hans_CN', 'LOC_TECH_IRRIGATION_DESCRIPTION', '允许清除泛滥平原（含非堤坝区域下的泛滥平原）。'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_IRRIGATION_DESCRIPTION' AND Language = 'zh_Hans_CN'
);

UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN 'Allows clearing Floodplains (including under non-Dam districts).'
    ELSE Text || ' Allows clearing Floodplains (including under non-Dam districts).'
END
WHERE Tag IN ('LOC_TECH_IRRIGATION_DESCRIPTION', 'LOC_TECH_IRRIGATION_EXPANSION1_DESCRIPTION', 'LOC_TECH_IRRIGATION_EXPANSION2_DESCRIPTION', 'LOC_TECH_IRRIGATION_XP2_DESCRIPTION')
  AND Language = 'en_US'
  AND COALESCE(Text, '') NOT LIKE '%Allows clearing Floodplains%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'en_US', 'LOC_TECH_IRRIGATION_DESCRIPTION', 'Allows clearing Floodplains (including under non-Dam districts).'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_IRRIGATION_DESCRIPTION' AND Language = 'en_US'
);

-- TECH_ENGINEERING: Reefs
UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN '允许清除礁石。'
    ELSE Text || ' 允许清除礁石。'
END
WHERE Tag IN ('LOC_TECH_ENGINEERING_DESCRIPTION', 'LOC_TECH_ENGINEERING_EXPANSION1_DESCRIPTION', 'LOC_TECH_ENGINEERING_EXPANSION2_DESCRIPTION', 'LOC_TECH_ENGINEERING_XP2_DESCRIPTION')
  AND Language = 'zh_Hans_CN'
  AND COALESCE(Text, '') NOT LIKE '%允许清除礁石%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'zh_Hans_CN', 'LOC_TECH_ENGINEERING_DESCRIPTION', '允许清除礁石。'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_ENGINEERING_DESCRIPTION' AND Language = 'zh_Hans_CN'
);

UPDATE LocalizedText
SET Text = CASE
    WHEN TRIM(COALESCE(Text, '')) = '' THEN 'Allows clearing Reefs.'
    ELSE Text || ' Allows clearing Reefs.'
END
WHERE Tag IN ('LOC_TECH_ENGINEERING_DESCRIPTION', 'LOC_TECH_ENGINEERING_EXPANSION1_DESCRIPTION', 'LOC_TECH_ENGINEERING_EXPANSION2_DESCRIPTION', 'LOC_TECH_ENGINEERING_XP2_DESCRIPTION')
  AND Language = 'en_US'
  AND COALESCE(Text, '') NOT LIKE '%Allows clearing Reefs%';

INSERT INTO LocalizedText (Language, Tag, Text)
SELECT 'en_US', 'LOC_TECH_ENGINEERING_DESCRIPTION', 'Allows clearing Reefs.'
WHERE NOT EXISTS (
    SELECT 1 FROM LocalizedText WHERE Tag = 'LOC_TECH_ENGINEERING_DESCRIPTION' AND Language = 'en_US'
);
