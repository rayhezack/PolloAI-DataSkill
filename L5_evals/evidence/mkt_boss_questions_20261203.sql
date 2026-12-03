-- 老板营销复盘 5 问的数据核查（2026-12-03，UTC+8，生产只读）
-- 口径：注册 = 画像表快照 20261202 已注册、排内部、按注册日；首订 = 订单表有效 NEW_SUB 去重用户；广告 = 投放日表花费与当天广告归因注册（reg_user_cnt_d0）；GSC = 全站表（PT 日期）
-- 非广告注册 ≈ 注册 − 广告归因注册（两者日期口径不同：注册日 vs 投放日，只作近似）

-- ===== gsc_week
SELECT TO_CHAR(DATETRUNC(TO_DATE(data_date,'yyyy-mm-dd'),'WEEK'),'yyyy-mm-dd') AS wk, MIN(data_date) AS d0, SUM(clicks) AS clicks, SUM(impressions) AS impr
FROM mc_prd.ods_pollo_gsc_site_metrics_dip WHERE p_date >= '20240101' GROUP BY TO_CHAR(DATETRUNC(TO_DATE(data_date,'yyyy-mm-dd'),'WEEK'),'yyyy-mm-dd') ORDER BY wk LIMIT 500
;

-- ===== reg_week
SELECT TO_CHAR(DATETRUNC(TO_DATE(SUBSTR(CAST(register_date AS STRING),1,10),'yyyy-mm-dd'),'WEEK'),'yyyy-mm-dd') AS wk,
 COUNT(DISTINCT CASE WHEN UPPER(reg_platform)='WEB' THEN user_id END) AS web_reg, COUNT(DISTINCT CASE WHEN UPPER(reg_platform) IN ('IOS','ANDROID') THEN user_id END) AS app_reg, COUNT(DISTINCT user_id) AS reg
FROM mc_prd.ads_pollo_user_profile_dfp WHERE p_date='20261202' AND is_registered=1 AND COALESCE(is_internal_user_da,0)<>1 AND SUBSTR(CAST(register_date AS STRING),1,10) >= '2025-01-01'
GROUP BY TO_CHAR(DATETRUNC(TO_DATE(SUBSTR(CAST(register_date AS STRING),1,10),'yyyy-mm-dd'),'WEEK'),'yyyy-mm-dd') ORDER BY wk LIMIT 500
;

-- ===== firstsub_week
SELECT TO_CHAR(DATETRUNC(TO_DATE(p_date,'yyyymmdd'),'WEEK'),'yyyy-mm-dd') AS wk,
 COUNT(DISTINCT user_id) AS first_sub_users, COUNT(DISTINCT CASE WHEN UPPER(pay_platform)='WEB' THEN user_id END) AS web_first_sub, SUM(CAST(amount_received_usd AS DOUBLE)) AS first_sub_gmv
FROM mc_prd.dwd_pollo_transaction_order_detail_view WHERE p_date >= '20250101' AND p_date <= '20261130' AND is_valid_order=1 AND UPPER(pay_type)='NEW_SUB'
GROUP BY TO_CHAR(DATETRUNC(TO_DATE(p_date,'yyyymmdd'),'WEEK'),'yyyy-mm-dd') ORDER BY wk LIMIT 500
;

-- ===== ad_week
SELECT TO_CHAR(DATETRUNC(stat_date,'WEEK'),'yyyy-mm-dd') AS wk, ROUND(SUM(CASE WHEN source_end='WEB' THEN cost_usd END),0) AS web_cost, ROUND(SUM(CASE WHEN source_end='APP' THEN cost_usd END),0) AS app_cost, SUM(reg_user_cnt_d0) AS ad_reg
FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip WHERE p_date >= '20250101' AND p_date <= '20261130'
GROUP BY TO_CHAR(DATETRUNC(stat_date,'WEEK'),'yyyy-mm-dd') ORDER BY wk LIMIT 500
;

-- ===== kol_month
SELECT SUBSTR(CAST(published_date AS STRING),1,7) AS mon, kol_line, COUNT(DISTINCT kol_post_id) AS posts, ROUND(SUM(cost_usd),0) AS cost, SUM(view_count) AS views
FROM mc_prd.dwd_pollo_marketing_kol_post_dfp WHERE p_date='20261202' AND is_launched=1 AND is_dup_entry=0
GROUP BY SUBSTR(CAST(published_date AS STRING),1,7), kol_line ORDER BY mon, kol_line LIMIT 500
;

-- ===== daily_feb
WITH reg AS (
  SELECT SUBSTR(CAST(register_date AS STRING),1,10) AS d, COUNT(DISTINCT user_id) AS reg
  FROM mc_prd.ads_pollo_user_profile_dfp WHERE p_date='20261202' AND is_registered=1 AND COALESCE(is_internal_user_da,0)<>1
   AND (SUBSTR(CAST(register_date AS STRING),1,10) BETWEEN '2025-02-01' AND '2025-03-02' OR SUBSTR(CAST(register_date AS STRING),1,10) BETWEEN '2026-02-01' AND '2026-03-02')
  GROUP BY SUBSTR(CAST(register_date AS STRING),1,10)),
fs AS (
  SELECT TO_CHAR(TO_DATE(p_date,'yyyymmdd'),'yyyy-mm-dd') AS d, COUNT(DISTINCT user_id) AS first_sub
  FROM mc_prd.dwd_pollo_transaction_order_detail_view WHERE ((p_date BETWEEN '20250201' AND '20250302') OR (p_date BETWEEN '20260201' AND '20260302')) AND is_valid_order=1 AND UPPER(pay_type)='NEW_SUB'
  GROUP BY TO_CHAR(TO_DATE(p_date,'yyyymmdd'),'yyyy-mm-dd')),
ad AS (
  SELECT TO_CHAR(stat_date,'yyyy-mm-dd') AS d, ROUND(SUM(cost_usd),0) AS cost, SUM(reg_user_cnt_d0) AS ad_reg
  FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip WHERE (p_date BETWEEN '20250201' AND '20250302') OR (p_date BETWEEN '20260201' AND '20260302')
  GROUP BY TO_CHAR(stat_date,'yyyy-mm-dd')),
gsc AS (
  SELECT data_date AS d, SUM(clicks) AS gsc_clicks, SUM(impressions) AS gsc_impr FROM mc_prd.ods_pollo_gsc_site_metrics_dip WHERE p_date BETWEEN '20260201' AND '20260302' GROUP BY data_date)
SELECT r.d, r.reg, f.first_sub, a.cost, a.ad_reg, g.gsc_clicks, g.gsc_impr
FROM reg r LEFT JOIN fs f ON f.d=r.d LEFT JOIN ad a ON a.d=r.d LEFT JOIN gsc g ON g.d=r.d ORDER BY r.d LIMIT 100
;

-- ===== daily_2025
WITH reg AS (
  SELECT SUBSTR(CAST(register_date AS STRING),1,10) AS d, COUNT(DISTINCT user_id) AS reg,
         COUNT(DISTINCT CASE WHEN UPPER(reg_platform)='WEB' THEN user_id END) AS web_reg
  FROM mc_prd.ads_pollo_user_profile_dfp WHERE p_date='20261202' AND is_registered=1 AND COALESCE(is_internal_user_da,0)<>1
   AND SUBSTR(CAST(register_date AS STRING),1,10) BETWEEN '2025-05-01' AND '2025-10-05'
  GROUP BY SUBSTR(CAST(register_date AS STRING),1,10)),
fs AS (
  SELECT TO_CHAR(TO_DATE(p_date,'yyyymmdd'),'yyyy-mm-dd') AS d, COUNT(DISTINCT user_id) AS first_sub
  FROM mc_prd.dwd_pollo_transaction_order_detail_view WHERE p_date BETWEEN '20250501' AND '20251005' AND is_valid_order=1 AND UPPER(pay_type)='NEW_SUB'
  GROUP BY TO_CHAR(TO_DATE(p_date,'yyyymmdd'),'yyyy-mm-dd')),
ad AS (
  SELECT TO_CHAR(stat_date,'yyyy-mm-dd') AS d, ROUND(SUM(cost_usd),0) AS cost, SUM(reg_user_cnt_d0) AS ad_reg
  FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip WHERE p_date BETWEEN '20250501' AND '20251005'
  GROUP BY TO_CHAR(stat_date,'yyyy-mm-dd'))
SELECT r.d, r.reg, r.web_reg, f.first_sub, a.cost, a.ad_reg FROM reg r LEFT JOIN fs f ON f.d=r.d LEFT JOIN ad a ON a.d=r.d ORDER BY r.d LIMIT 500
;

-- ===== ctry_cmp
-- 三段对比：各国日均注册、日均首订、日均广告花费与广告归因注册（A 段 vs B 段）
WITH periods AS (
  SELECT 'Q3' AS q, '2025-05-04' AS a0, '2025-05-10' AS a1, '2025-06-14' AS b0, '2025-06-20' AS b1
  UNION ALL SELECT 'Q4', '2025-06-14', '2025-06-20', '2025-07-26', '2025-08-01'
  UNION ALL SELECT 'Q5', '2025-08-18', '2025-08-24', '2025-09-14', '2025-09-20'),
reg AS (
  SELECT SUBSTR(CAST(register_date AS STRING),1,10) AS d, UPPER(COALESCE(reg_country_code,'NA')) AS ctry, COUNT(DISTINCT user_id) AS n
  FROM mc_prd.ads_pollo_user_profile_dfp WHERE p_date='20261202' AND is_registered=1 AND COALESCE(is_internal_user_da,0)<>1
   AND SUBSTR(CAST(register_date AS STRING),1,10) BETWEEN '2025-05-04' AND '2025-09-20'
  GROUP BY SUBSTR(CAST(register_date AS STRING),1,10), UPPER(COALESCE(reg_country_code,'NA'))),
fs AS (
  SELECT TO_CHAR(TO_DATE(o.p_date,'yyyymmdd'),'yyyy-mm-dd') AS d, UPPER(COALESCE(p.reg_country_code,'NA')) AS ctry, COUNT(DISTINCT o.user_id) AS n
  FROM mc_prd.dwd_pollo_transaction_order_detail_view o
  LEFT JOIN (SELECT CAST(user_id AS STRING) AS user_id, reg_country_code FROM mc_prd.ads_pollo_user_profile_dfp WHERE p_date='20261202') p ON p.user_id = CAST(o.user_id AS STRING)
  WHERE o.p_date BETWEEN '20250504' AND '20250920' AND o.is_valid_order=1 AND UPPER(o.pay_type)='NEW_SUB'
  GROUP BY TO_CHAR(TO_DATE(o.p_date,'yyyymmdd'),'yyyy-mm-dd'), UPPER(COALESCE(p.reg_country_code,'NA'))),
ad AS (
  SELECT TO_CHAR(stat_date,'yyyy-mm-dd') AS d, UPPER(COALESCE(country,'NA')) AS ctry, SUM(cost_usd) AS cost, SUM(reg_user_cnt_d0) AS ad_reg
  FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip WHERE p_date BETWEEN '20250504' AND '20250920'
  GROUP BY TO_CHAR(stat_date,'yyyy-mm-dd'), UPPER(COALESCE(country,'NA'))),
allc AS (SELECT d, ctry FROM reg UNION SELECT d, ctry FROM fs UNION SELECT d, ctry FROM ad),
daily AS (
  SELECT c.d, c.ctry, COALESCE(r.n,0) AS reg, COALESCE(f.n,0) AS fs, COALESCE(a.cost,0) AS cost, COALESCE(a.ad_reg,0) AS ad_reg
  FROM allc c LEFT JOIN reg r ON r.d=c.d AND r.ctry=c.ctry LEFT JOIN fs f ON f.d=c.d AND f.ctry=c.ctry LEFT JOIN ad a ON a.d=c.d AND a.ctry=c.ctry),
cmp AS (
  SELECT /*+ MAPJOIN(p) */ p.q, x.ctry,
    SUM(CASE WHEN x.d BETWEEN p.a0 AND p.a1 THEN x.reg END)/7 AS reg_a, SUM(CASE WHEN x.d BETWEEN p.b0 AND p.b1 THEN x.reg END)/7 AS reg_b,
    SUM(CASE WHEN x.d BETWEEN p.a0 AND p.a1 THEN x.ad_reg END)/7 AS adreg_a, SUM(CASE WHEN x.d BETWEEN p.b0 AND p.b1 THEN x.ad_reg END)/7 AS adreg_b,
    SUM(CASE WHEN x.d BETWEEN p.a0 AND p.a1 THEN x.cost END)/7 AS cost_a, SUM(CASE WHEN x.d BETWEEN p.b0 AND p.b1 THEN x.cost END)/7 AS cost_b,
    SUM(CASE WHEN x.d BETWEEN p.a0 AND p.a1 THEN x.fs END)/7 AS fs_a, SUM(CASE WHEN x.d BETWEEN p.b0 AND p.b1 THEN x.fs END)/7 AS fs_b
  FROM daily x CROSS JOIN periods p GROUP BY p.q, x.ctry)
SELECT * FROM (
  SELECT q, ctry, ROUND(reg_a,0) reg_a, ROUND(reg_b,0) reg_b, ROUND(COALESCE(reg_b,0)-COALESCE(reg_a,0),0) AS reg_delta,
         ROUND(adreg_a,0) adreg_a, ROUND(adreg_b,0) adreg_b, ROUND(cost_a,0) cost_a, ROUND(cost_b,0) cost_b, ROUND(fs_a,1) fs_a, ROUND(fs_b,1) fs_b,
         ROW_NUMBER() OVER (PARTITION BY q ORDER BY ABS(COALESCE(reg_b,0)-COALESCE(reg_a,0)) DESC) AS rk
  FROM cmp) t WHERE rk <= 12 OR ctry = 'US' ORDER BY q, rk LIMIT 100
;
