-- 营销域 S6（重建版，2026-12-02）竞品红人表快照对比
SELECT p_date, COUNT(*) AS accounts,
       SUM(CASE WHEN is_competitor_coop = 1 THEN 1 ELSE 0 END) AS coop,
       SUM(CASE WHEN is_competitor_coop = 1 AND is_contacted = 0 THEN 1 ELSE 0 END) AS gap,
       SUM(CASE WHEN is_competitor_coop = 1 AND is_contacted = 1 AND (contact_status IS NULL OR contact_status <> 'COOPERATED') THEN 1 ELSE 0 END) AS contacted_not_coop,
       SUM(CASE WHEN is_competitor_coop = 1 AND contact_status = 'COOPERATED' THEN 1 ELSE 0 END) AS coop_with_us,
       SUM(CASE WHEN is_competitor_coop = 0 THEN 1 ELSE 0 END) AS mention_only,
       SUM(CASE WHEN creator_platform = 'INSTAGRAM' THEN 1 ELSE 0 END) AS ig, SUM(CASE WHEN creator_platform = 'X' THEN 1 ELSE 0 END) AS x
FROM ads_pollo_marketing_competitor_kol_dfp WHERE p_date >= '20261130' GROUP BY p_date ORDER BY p_date;
