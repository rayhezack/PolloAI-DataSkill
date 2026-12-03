-- 营销域 S2（重建版，2026-12-02）只读核验：四张营销表最新分区、合作内容表与账号库已合作账号差额、合作内容表各业务线规模与短视频负责人数。快照 20261201。
-- [s2_partitions]
SELECT 'post' AS tbl, MAX(p_date) AS latest_p, COUNT(DISTINCT p_date) AS n_parts FROM dwd_pollo_marketing_kol_post_dfp WHERE p_date >= '20261101'
UNION ALL
SELECT 'view_daily', MAX(p_date), COUNT(DISTINCT p_date) FROM dwd_pollo_marketing_kol_post_view_daily_dip WHERE p_date >= '20261101'
UNION ALL
SELECT 'account', MAX(p_date), COUNT(DISTINCT p_date) FROM dim_pollo_marketing_kol_account_dfp WHERE p_date >= '20261101'
UNION ALL
SELECT 'competitor', MAX(p_date), COUNT(DISTINCT p_date) FROM ads_pollo_marketing_competitor_kol_dfp WHERE p_date >= '20261101';

-- [s2_account_gap]
-- [q3_account_gap] T-013 有效内容账号与 T-015 已合作账号（cooperation_cnt>0）的差额，按业务线拆
WITH a AS (
  SELECT DISTINCT kol_account_key FROM dwd_pollo_marketing_kol_post_dfp
  WHERE p_date = '20261201' AND is_launched = 1 AND is_dup_entry = 0
    AND kol_account_key IS NOT NULL AND TRIM(kol_account_key) <> ''
),
b AS (
  SELECT kol_account_key, business_lines, status_sources, cooperation_cnt, total_cost_usd
  FROM dim_pollo_marketing_kol_account_dfp
  WHERE p_date = '20261201' AND cooperation_cnt > 0
),
j AS (
  SELECT CASE WHEN a.kol_account_key IS NOT NULL AND b.kol_account_key IS NOT NULL THEN 'both'
              WHEN a.kol_account_key IS NOT NULL THEN 'post_table_only'
              ELSE 'account_table_only' END AS grp,
         b.business_lines, b.cooperation_cnt, b.total_cost_usd
  FROM a FULL OUTER JOIN b ON a.kol_account_key = b.kol_account_key
)
SELECT grp, COUNT(*) AS accounts, SUM(cooperation_cnt) AS coop_cnt_sum, ROUND(SUM(total_cost_usd), 2) AS cost_sum,
       SUM(CASE WHEN business_lines RLIKE '(^|,)SHORT_VIDEO(,|$)' THEN 1 ELSE 0 END) AS line_short_video,
       SUM(CASE WHEN business_lines RLIKE '(^|,)X(,|$)' THEN 1 ELSE 0 END) AS line_x,
       SUM(CASE WHEN business_lines RLIKE '(^|,)JAPAN(,|$)' THEN 1 ELSE 0 END) AS line_japan,
       SUM(CASE WHEN business_lines RLIKE '(^|,)LONG_VIDEO(,|$)' THEN 1 ELSE 0 END) AS line_long_video,
       SUM(CASE WHEN business_lines RLIKE '(^|,)SOCIAL_OPS(,|$)' THEN 1 ELSE 0 END) AS line_social_ops,
       SUM(CASE WHEN business_lines RLIKE '(^|,)OPS_KOC(,|$)' THEN 1 ELSE 0 END) AS line_ops_koc,
       SUM(CASE WHEN business_lines RLIKE '(^|,)EARN_KOC(,|$)' THEN 1 ELSE 0 END) AS line_earn_koc,
       SUM(CASE WHEN business_lines RLIKE '(^|,)AD(,|$)' THEN 1 ELSE 0 END) AS line_ad
FROM j GROUP BY grp;

-- [s2_post_lines]
SELECT kol_line, COUNT(DISTINCT kol_post_id) AS posts, COUNT(DISTINCT kol_account_key) AS accounts,
       COUNT(DISTINCT CASE WHEN kol_line='SHORT_VIDEO' THEN owner END) AS sv_owners,
       MIN(published_date) AS first_pub, MAX(published_date) AS last_pub
FROM dwd_pollo_marketing_kol_post_dfp
WHERE p_date='20261201' AND is_launched=1 AND is_dup_entry=0
GROUP BY kol_line
UNION ALL
SELECT 'ALL', COUNT(DISTINCT kol_post_id), COUNT(DISTINCT kol_account_key), COUNT(DISTINCT CASE WHEN kol_line='SHORT_VIDEO' THEN owner END), MIN(published_date), MAX(published_date)
FROM dwd_pollo_marketing_kol_post_dfp
WHERE p_date='20261201' AND is_launched=1 AND is_dup_entry=0;
