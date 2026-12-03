-- 营销域 S5（重建版，2026-12-02）Earn 只读核验，快照 20261201。官方社媒勘查见 mkt_social_survey_20261202.sql。

-- [e1_earn_overview] T-021 快照 20261130：按来源和投稿类型汇总投稿、合格、可计入曝光、奖励金额
SELECT source_system, post_type, COUNT(*) AS submissions, COUNT(DISTINCT post_key) AS distinct_links,
       SUM(is_qualified) AS qualified,
       SUM(CASE WHEN published_at IS NULL THEN 1 ELSE 0 END) AS no_published_at,
       SUM(CASE WHEN is_exposure_countable = 1 THEN 1 ELSE 0 END) AS countable_posts,
       SUM(CASE WHEN is_exposure_countable = 1 THEN view_count END) AS countable_views,
       SUM(view_count) AS all_views,
       ROUND(SUM(final_amount), 2) AS final_amount,
       ROUND(SUM(CASE WHEN is_qualified = 1 THEN final_amount END), 2) AS final_amount_qualified,
       ROUND(SUM(estimated_amount), 2) AS estimated_amount,
       MIN(CAST(published_at AS STRING)) AS min_pub, MAX(CAST(published_at AS STRING)) AS max_pub,
       COUNT(DISTINCT currency) AS currencies
FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date = '20261201'
GROUP BY source_system, post_type;

-- [e2_earn_windows] T-021：按指标窗口与是否计入曝光拆分
SELECT source_system, COALESCE(metrics_window, '<NULL>') AS metrics_window, is_exposure_countable, COUNT(*) AS n,
       SUM(view_count) AS views, SUM(CASE WHEN view_count IS NULL THEN 1 ELSE 0 END) AS view_null, SUM(is_qualified) AS qualified,
       ROUND(SUM(final_amount), 2) AS final_amount
FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date = '20261201'
GROUP BY source_system, COALESCE(metrics_window, '<NULL>'), is_exposure_countable;

-- [e3_earn_status] T-021：按状态、审核状态、是否合格拆分奖励金额
SELECT source_system, COALESCE(status, '<NULL>') AS status, COALESCE(content_review_status, '<NULL>') AS review_status, is_qualified,
       COUNT(*) AS n, SUM(CASE WHEN final_amount > 0 THEN 1 ELSE 0 END) AS paid_n, ROUND(SUM(final_amount), 2) AS final_amount,
       ROUND(SUM(estimated_amount), 2) AS estimated_amount
FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date = '20261201'
GROUP BY source_system, COALESCE(status, '<NULL>'), COALESCE(content_review_status, '<NULL>'), is_qualified;

-- [e4_earn_dups_lag] T-021：同链接重复提交组数；主站提交时间与发布时间的间隔
SELECT 'dup_post_key' AS item, COUNT(*) AS groups_or_rows, SUM(n) AS rows_in_dups FROM (
  SELECT post_key, COUNT(*) AS n FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date = '20261201' AND post_key IS NOT NULL GROUP BY post_key HAVING COUNT(*) > 1) t
UNION ALL
SELECT CONCAT('lag_', lag_bucket) AS item, COUNT(*) AS groups_or_rows, SUM(is_qualified) AS rows_in_dups FROM (
  SELECT is_qualified,
         CASE WHEN published_at IS NULL OR submitted_at IS NULL THEN 'na'
              WHEN DATEDIFF(submitted_at, published_at, 'dd') <= 0 THEN '0d'
              WHEN DATEDIFF(submitted_at, published_at, 'dd') <= 7 THEN '1-7d'
              WHEN DATEDIFF(submitted_at, published_at, 'dd') <= 30 THEN '8-30d'
              ELSE '31d+' END AS lag_bucket
  FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date = '20261201' AND source_system = 'earn_post') t
GROUP BY lag_bucket;

-- [e5_earn_monthly] T-021：按发布月份汇总
SELECT COALESCE(SUBSTR(CAST(published_at AS STRING), 1, 7), '<NULL>') AS pub_month, source_system, COUNT(*) AS submissions, SUM(is_qualified) AS qualified,
       SUM(CASE WHEN is_exposure_countable = 1 THEN view_count END) AS countable_views, ROUND(SUM(final_amount), 2) AS final_amount
FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date = '20261201'
GROUP BY COALESCE(SUBSTR(CAST(published_at AS STRING), 1, 7), '<NULL>'), source_system
ORDER BY pub_month, source_system LIMIT 100;
