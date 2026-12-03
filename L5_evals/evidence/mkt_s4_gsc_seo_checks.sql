-- 营销域 S4（重建版，2026-12-02）只读核验。GSC 太平洋时间 2026-10-30~11-29 终值；SEO 统计日 2026-11，观测分区 20261201。

-- [g1_partitions] 五张表的分区范围与行数
SELECT 'T-016' AS tbl, MIN(p_date) AS earliest_p, MAX(p_date) AS latest_p, COUNT(DISTINCT p_date) AS n_parts, COUNT(*) AS n_rows FROM ods_pollo_gsc_site_metrics_dip WHERE p_date >= '20200101'
UNION ALL SELECT 'T-017' AS tbl, MIN(p_date), MAX(p_date), COUNT(DISTINCT p_date), COUNT(*) FROM ods_pollo_gsc_country_device_metrics_dip WHERE p_date >= '20200101'
UNION ALL SELECT 'T-018' AS tbl, MIN(p_date), MAX(p_date), COUNT(DISTINCT p_date), COUNT(*) FROM ods_pollo_gsc_page_metrics_dip WHERE p_date >= '20200101'
UNION ALL SELECT 'T-019' AS tbl, MIN(p_date), MAX(p_date), COUNT(DISTINCT p_date), COUNT(*) FROM ods_pollo_gsc_query_page_metrics_dip WHERE p_date >= '20200101'
UNION ALL SELECT 'T-020' AS tbl, MIN(p_date), MAX(p_date), COUNT(DISTINCT p_date), COUNT(*) FROM ads_pollo_seo_page_daily_dip WHERE p_date >= '20200101';

-- [g2_recent_site] T-016 最近 11 天：is_final、资源与搜索类型
SELECT p_date, data_date, is_final, site_url, search_type, clicks, impressions, ROUND(ctr, 4) AS ctr, ROUND(position, 2) AS position
FROM ods_pollo_gsc_site_metrics_dip WHERE p_date >= '20261122' ORDER BY p_date LIMIT 50;

-- [g3_consistency] PT 2026-10-27~11-26 终值：T-016 全站与 T-017/T-018/T-019 加总对比
WITH s AS (SELECT data_date, SUM(clicks) AS c, SUM(impressions) AS i FROM ods_pollo_gsc_site_metrics_dip WHERE p_date BETWEEN '20261030' AND '20261129' AND is_final = 1 GROUP BY data_date),
cd AS (SELECT data_date, SUM(clicks) AS c, SUM(impressions) AS i FROM ods_pollo_gsc_country_device_metrics_dip WHERE p_date BETWEEN '20261030' AND '20261129' AND is_final = 1 GROUP BY data_date),
pg AS (SELECT data_date, SUM(clicks) AS c, SUM(impressions) AS i FROM ods_pollo_gsc_page_metrics_dip WHERE p_date BETWEEN '20261030' AND '20261129' AND is_final = 1 GROUP BY data_date),
qp AS (SELECT data_date, SUM(clicks) AS c, SUM(impressions) AS i, COUNT(*) AS n FROM ods_pollo_gsc_query_page_metrics_dip WHERE p_date BETWEEN '20261030' AND '20261129' AND is_final = 1 GROUP BY data_date)
SELECT COUNT(*) AS days, SUM(s.c) AS site_clicks, SUM(s.i) AS site_impr,
       SUM(cd.c) AS cd_clicks, SUM(cd.i) AS cd_impr, MAX(ABS(cd.c - s.c)) AS cd_max_day_click_diff, MAX(ABS(cd.i - s.i)) AS cd_max_day_impr_diff,
       SUM(pg.c) AS page_clicks, SUM(pg.i) AS page_impr,
       SUM(qp.c) AS qp_clicks, SUM(qp.i) AS qp_impr, MAX(qp.n) AS qp_max_rows_per_day,
       ROUND(MIN(qp.c / s.c), 4) AS qp_click_share_min, ROUND(MAX(qp.c / s.c), 4) AS qp_click_share_max,
       ROUND(MIN(qp.i / s.i), 4) AS qp_impr_share_min, ROUND(MAX(qp.i / s.i), 4) AS qp_impr_share_max
FROM s LEFT JOIN cd ON s.data_date = cd.data_date LEFT JOIN pg ON s.data_date = pg.data_date LEFT JOIN qp ON s.data_date = qp.data_date;

-- [g6_brand_split] 同期搜索词分桶：含 pollo、非品牌 pollo（食品/其他站点）、polo ai 类变体、非品牌
WITH q AS (
  SELECT LOWER(TRIM(query)) AS q, clicks, impressions
  FROM ods_pollo_gsc_query_page_metrics_dip
  WHERE p_date BETWEEN '20261030' AND '20261129' AND is_final = 1
)
SELECT CASE
         WHEN q LIKE '%pollo%' AND q RLIKE '(receta|asado|frito|horno|pechuga|brasa|arroz|caldo|guisado|empanizado|rostizado|ricetta|petto|forno|chicken|campero|hermanos|loco|tropical|pollos)' THEN 'pollo_food_or_other_brand'
         WHEN q LIKE '%pollo%' THEN 'pollo_brand'
         WHEN q RLIKE '(^|[^a-z])(polo ?ai|poloai|polo\\.ai|poll ?ai|pollai|pol+o ?ia)([^a-z]|$)' THEN 'variant_polo_ai'
         ELSE 'non_brand'
       END AS bucket,
       COUNT(DISTINCT q) AS queries, SUM(clicks) AS clicks, SUM(impressions) AS impressions
FROM q
GROUP BY CASE
         WHEN q LIKE '%pollo%' AND q RLIKE '(receta|asado|frito|horno|pechuga|brasa|arroz|caldo|guisado|empanizado|rostizado|ricetta|petto|forno|chicken|campero|hermanos|loco|tropical|pollos)' THEN 'pollo_food_or_other_brand'
         WHEN q LIKE '%pollo%' THEN 'pollo_brand'
         WHEN q RLIKE '(^|[^a-z])(polo ?ai|poloai|polo\\.ai|poll ?ai|pollai|pol+o ?ia)([^a-z]|$)' THEN 'variant_polo_ai'
         ELSE 'non_brand'
       END;

-- [g8_brand_rule_compare] 品牌词规则对比：r0=含 pollo；r1=含 pollo+拼写/音译变体−非品牌；按 usa/jpn/其他/全部
WITH q AS (
  SELECT CASE WHEN country IN ('usa', 'jpn') THEN country ELSE 'other' END AS cty,
         LOWER(TRIM(query)) AS q, clicks, impressions
  FROM ods_pollo_gsc_query_page_metrics_dip
  WHERE p_date BETWEEN '20261030' AND '20261129' AND is_final = 1
),
f AS (
  SELECT cty, clicks, impressions,
         CASE WHEN q LIKE '%pollo%' THEN 1 ELSE 0 END AS r0,
         CASE WHEN (q LIKE '%pollo%'
                    OR q RLIKE '(^|[^a-z])(polo|poloo|polllo|poll)[ .]{0,2}(ai|ia|aı)([^a-z]|$)'
                    OR q RLIKE '(poloai|polooai|poloia|pollai|aipollo|aipolo)'
                    OR q RLIKE 'ポロ[ ー]?(ai|エーアイ)|폴로 ?ai|пол+о ?(аи|ии|ai)')
                   AND NOT q RLIKE '(pollos|receta|chicken|frito|asado|horno|brasa|tropical|pollo loco|campero|enchilada|pechuga)'
              THEN 1 ELSE 0 END AS r1
  FROM q
)
SELECT cty,
       SUM(clicks) AS all_clicks, SUM(impressions) AS all_impr,
       SUM(CASE WHEN r0 = 1 THEN clicks ELSE 0 END) AS r0_clicks, SUM(CASE WHEN r0 = 1 THEN impressions ELSE 0 END) AS r0_impr,
       SUM(CASE WHEN r1 = 1 THEN clicks ELSE 0 END) AS r1_clicks, SUM(CASE WHEN r1 = 1 THEN impressions ELSE 0 END) AS r1_impr,
       SUM(CASE WHEN r1 = 1 AND r0 = 0 THEN clicks ELSE 0 END) AS added_variant_clicks,
       SUM(CASE WHEN r0 = 1 AND r1 = 0 THEN clicks ELSE 0 END) AS removed_nonbrand_clicks
FROM f GROUP BY cty
UNION ALL
SELECT 'ALL' AS cty,
       SUM(clicks), SUM(impressions),
       SUM(CASE WHEN r0 = 1 THEN clicks ELSE 0 END), SUM(CASE WHEN r0 = 1 THEN impressions ELSE 0 END),
       SUM(CASE WHEN r1 = 1 THEN clicks ELSE 0 END), SUM(CASE WHEN r1 = 1 THEN impressions ELSE 0 END),
       SUM(CASE WHEN r1 = 1 AND r0 = 0 THEN clicks ELSE 0 END),
       SUM(CASE WHEN r0 = 1 AND r1 = 0 THEN clicks ELSE 0 END)
FROM f;

-- [s1_seo_overview] T-020 统计日 2026-10-31~11-29 按语言汇总
SELECT locale_code, COUNT(DISTINCT normalized_path) AS pages, SUM(pv) AS pv, SUM(reg_user_cnt) AS reg_users,
       SUM(pay_user_cnt_d0) AS pay_d0, ROUND(SUM(gmv_usd_d0), 2) AS gmv_d0, ROUND(SUM(gmv_usd_d30), 2) AS gmv_d30, ROUND(SUM(gmv_usd_all), 2) AS gmv_all
FROM ads_pollo_seo_page_daily_dip
WHERE p_date BETWEEN '20261101' AND '20261130' AND TO_CHAR(stat_date, 'yyyymmdd') BETWEEN '20261101' AND '20261130'
GROUP BY locale_code
UNION ALL
SELECT 'ALL' AS locale_code, COUNT(DISTINCT normalized_path), SUM(pv), SUM(reg_user_cnt), SUM(pay_user_cnt_d0), ROUND(SUM(gmv_usd_d0), 2), ROUND(SUM(gmv_usd_d30), 2), ROUND(SUM(gmv_usd_all), 2)
FROM ads_pollo_seo_page_daily_dip
WHERE p_date BETWEEN '20261101' AND '20261130' AND TO_CHAR(stat_date, 'yyyymmdd') BETWEEN '20261101' AND '20261130';

-- [s2_seo_maturity] T-020 按首访月：D0/D30/累计 GMV 对比（观测日 2026-11-30 分区）
SELECT SUBSTR(p_date, 1, 6) AS first_visit_month, COUNT(DISTINCT p_date) AS days, SUM(reg_user_cnt) AS reg_users,
       SUM(pay_user_cnt_d0) AS pay_d0, SUM(pay_user_cnt_d30) AS pay_d30, SUM(pay_user_cnt_all) AS pay_all,
       ROUND(SUM(gmv_usd_d0), 2) AS gmv_d0, ROUND(SUM(gmv_usd_d30), 2) AS gmv_d30, ROUND(SUM(gmv_usd_all), 2) AS gmv_all,
       MIN(TO_CHAR(stat_date, 'yyyymmdd')) AS min_stat, MAX(TO_CHAR(stat_date, 'yyyymmdd')) AS max_stat
FROM ads_pollo_seo_page_daily_dip
WHERE p_date BETWEEN '20260901' AND '20261201'
GROUP BY SUBSTR(p_date, 1, 6);
