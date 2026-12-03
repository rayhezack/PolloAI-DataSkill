-- 营销域重建：官方社媒两张表勘查（2026-12-02）。帖子表快照 20261130（最新分区是前天），账号表快照 20261201。
-- [s1_social_resolved] T-022 快照 20261129：继承父记录后按链接域名推平台的覆盖情况
WITH s AS (SELECT * FROM ods_pollo_feishu_social_promo_post_dfp WHERE p_date = '20261130'),
r AS (
  SELECT c.bitable_record_id, c.post_url, c.play_count,
         CASE WHEN c.parent_bitable_record_id IS NULL OR TRIM(c.parent_bitable_record_id) = '' THEN 1 ELSE 0 END AS is_parent,
         COALESCE(NULLIF(TRIM(c.account_name), ''), NULLIF(TRIM(p.account_name), ''), NULLIF(TRIM(g.account_name), '')) AS acct,
         COALESCE(NULLIF(TRIM(c.launch_time), ''), NULLIF(TRIM(p.launch_time), ''), NULLIF(TRIM(g.launch_time), '')) AS lt,
         CASE WHEN c.post_url RLIKE 'instagram\\.com' THEN 'INSTAGRAM'
              WHEN c.post_url RLIKE 'tiktok\\.com' THEN 'TIKTOK'
              WHEN c.post_url RLIKE 'youtube\\.com|youtu\\.be' THEN 'YOUTUBE'
              WHEN c.post_url RLIKE '(^|//|\\.)(x|twitter)\\.com' THEN 'X'
              WHEN c.post_url RLIKE 'facebook\\.com|fb\\.watch' THEN 'FACEBOOK'
              WHEN c.post_url RLIKE 'linkedin\\.com' THEN 'LINKEDIN'
              WHEN c.post_url RLIKE 'threads\\.(net|com)' THEN 'THREADS'
              ELSE 'OTHER' END AS platform
  FROM s c
  LEFT JOIN s p ON c.parent_bitable_record_id = p.bitable_record_id
  LEFT JOIN s g ON p.parent_bitable_record_id = g.bitable_record_id
)
SELECT platform,
       COUNT(*) AS rows_all,
       SUM(CASE WHEN post_url LIKE 'http%' THEN 1 ELSE 0 END) AS rows_valid_url,
       COUNT(DISTINCT CASE WHEN post_url LIKE 'http%' THEN post_url END) AS distinct_urls,
       SUM(CASE WHEN post_url LIKE 'http%' AND is_parent = 1 THEN 1 ELSE 0 END) AS parent_rows,
       SUM(CASE WHEN post_url LIKE 'http%' AND lt IS NULL THEN 1 ELSE 0 END) AS launch_null_after_inherit,
       SUM(CASE WHEN post_url LIKE 'http%' AND SUBSTR(lt, 1, 10) > '2026-11-30' THEN 1 ELSE 0 END) AS launch_after_snapshot,
       SUM(CASE WHEN post_url LIKE 'http%' AND acct IS NULL THEN 1 ELSE 0 END) AS acct_null_after_inherit,
       SUM(CASE WHEN post_url LIKE 'http%' AND play_count = 0 THEN 1 ELSE 0 END) AS play_zero,
       SUM(CASE WHEN post_url LIKE 'http%' AND play_count IS NULL THEN 1 ELSE 0 END) AS play_null,
       SUM(CASE WHEN post_url LIKE 'http%' AND play_count > 0 THEN play_count END) AS play_sum_rows,
       MIN(CASE WHEN post_url LIKE 'http%' THEN SUBSTR(lt, 1, 10) END) AS min_launch, MAX(CASE WHEN post_url LIKE 'http%' THEN SUBSTR(lt, 1, 10) END) AS max_launch
FROM r GROUP BY platform
UNION ALL
SELECT 'ALL' AS platform,
       COUNT(*), SUM(CASE WHEN post_url LIKE 'http%' THEN 1 ELSE 0 END), COUNT(DISTINCT CASE WHEN post_url LIKE 'http%' THEN post_url END),
       SUM(CASE WHEN post_url LIKE 'http%' AND is_parent = 1 THEN 1 ELSE 0 END),
       SUM(CASE WHEN post_url LIKE 'http%' AND lt IS NULL THEN 1 ELSE 0 END),
       SUM(CASE WHEN post_url LIKE 'http%' AND SUBSTR(lt, 1, 10) > '2026-11-30' THEN 1 ELSE 0 END),
       SUM(CASE WHEN post_url LIKE 'http%' AND acct IS NULL THEN 1 ELSE 0 END),
       SUM(CASE WHEN post_url LIKE 'http%' AND play_count = 0 THEN 1 ELSE 0 END),
       SUM(CASE WHEN post_url LIKE 'http%' AND play_count IS NULL THEN 1 ELSE 0 END),
       SUM(CASE WHEN post_url LIKE 'http%' AND play_count > 0 THEN play_count END),
       MIN(CASE WHEN post_url LIKE 'http%' THEN SUBSTR(lt, 1, 10) END), MAX(CASE WHEN post_url LIKE 'http%' THEN SUBSTR(lt, 1, 10) END)
FROM r;

-- [s2_social_dups_accounts] T-022：重复链接组与账号原值分布
WITH s AS (SELECT * FROM ods_pollo_feishu_social_promo_post_dfp WHERE p_date = '20261130')
SELECT 'dup_url_groups' AS item, COUNT(*) AS v1, SUM(n) AS v2 FROM (
  SELECT post_url, COUNT(*) AS n FROM s WHERE post_url LIKE 'http%' GROUP BY post_url HAVING COUNT(*) > 1) t
UNION ALL
SELECT CONCAT('acct_', COALESCE(NULLIF(TRIM(account_name), ''), '<NULL>')) AS item, COUNT(*) AS v1,
       SUM(CASE WHEN parent_bitable_record_id IS NULL OR TRIM(parent_bitable_record_id) = '' THEN 1 ELSE 0 END) AS v2
FROM s WHERE post_url LIKE 'http%' GROUP BY COALESCE(NULLIF(TRIM(account_name), ''), '<NULL>');

-- [s3_social_monthly] T-022：按上线月份的链接数与内容数（父记录去重）
WITH s AS (SELECT * FROM ods_pollo_feishu_social_promo_post_dfp WHERE p_date = '20261130'),
r AS (
  SELECT c.post_url, c.play_count,
         CASE WHEN c.parent_bitable_record_id IS NULL OR TRIM(c.parent_bitable_record_id) = '' THEN c.bitable_record_id
              WHEN p.parent_bitable_record_id IS NULL OR TRIM(p.parent_bitable_record_id) = '' THEN p.bitable_record_id
              ELSE g.bitable_record_id END AS content_id,
         COALESCE(NULLIF(TRIM(c.launch_time), ''), NULLIF(TRIM(p.launch_time), ''), NULLIF(TRIM(g.launch_time), '')) AS lt
  FROM s c
  LEFT JOIN s p ON c.parent_bitable_record_id = p.bitable_record_id
  LEFT JOIN s g ON p.parent_bitable_record_id = g.bitable_record_id
  WHERE c.post_url LIKE 'http%'
)
SELECT COALESCE(SUBSTR(lt, 1, 7), '<NULL>') AS launch_month, COUNT(DISTINCT post_url) AS distinct_urls, COUNT(DISTINCT content_id) AS distinct_contents,
       SUM(CASE WHEN play_count > 0 THEN 1 ELSE 0 END) AS rows_with_play, SUM(CASE WHEN play_count > 0 THEN play_count END) AS plays_rows
FROM r GROUP BY COALESCE(SUBSTR(lt, 1, 7), '<NULL>') ORDER BY launch_month LIMIT 50;

-- [s4_accounts] T-023 快照 20261130：官方账号清单（只列是否有链接）
SELECT lang_region, social_platform, CASE WHEN account_url IS NULL OR TRIM(account_url) = '' THEN 0 ELSE 1 END AS has_url
FROM ods_pollo_feishu_social_account_dfp WHERE p_date = '20261201' ORDER BY lang_region, social_platform LIMIT 200;

-- [s5_infer_dates] T-022：X/TikTok 链接 ID 推算发帖月份，与手填上线时间对比
WITH s AS (SELECT * FROM ods_pollo_feishu_social_promo_post_dfp WHERE p_date = '20261130'),
r AS (
  SELECT c.post_url,
         COALESCE(NULLIF(TRIM(c.launch_time), ''), NULLIF(TRIM(p.launch_time), ''), NULLIF(TRIM(g.launch_time), '')) AS lt,
         CASE WHEN c.post_url RLIKE '(^|//|\\.)(x|twitter)\\.com/.*/status/[0-9]+' THEN 'X'
              WHEN c.post_url RLIKE 'tiktok\\.com/.*/video/[0-9]+' THEN 'TIKTOK' ELSE 'OTHER' END AS platform,
         CAST(REGEXP_EXTRACT(c.post_url, '/status/([0-9]+)', 1) AS BIGINT) AS x_id,
         CAST(REGEXP_EXTRACT(c.post_url, '/video/([0-9]+)', 1) AS BIGINT) AS tk_id
  FROM s c
  LEFT JOIN s p ON c.parent_bitable_record_id = p.bitable_record_id
  LEFT JOIN s g ON p.parent_bitable_record_id = g.bitable_record_id
  WHERE c.post_url LIKE 'http%'
),
d AS (
  SELECT platform, lt,
         CASE WHEN platform = 'X' AND x_id IS NOT NULL THEN TO_CHAR(FROM_UNIXTIME(CAST((FLOOR(x_id / 4194304) + 1288834974657) / 1000 AS BIGINT)), 'yyyy-mm')
              WHEN platform = 'TIKTOK' AND tk_id IS NOT NULL THEN TO_CHAR(FROM_UNIXTIME(CAST(FLOOR(tk_id / 4294967296) AS BIGINT)), 'yyyy-mm')
         END AS id_month,
         CASE WHEN platform = 'X' AND x_id IS NOT NULL THEN TO_CHAR(FROM_UNIXTIME(CAST((FLOOR(x_id / 4194304) + 1288834974657) / 1000 AS BIGINT)), 'yyyy-mm-dd')
              WHEN platform = 'TIKTOK' AND tk_id IS NOT NULL THEN TO_CHAR(FROM_UNIXTIME(CAST(FLOOR(tk_id / 4294967296) AS BIGINT)), 'yyyy-mm-dd')
         END AS id_date
  FROM r WHERE platform IN ('X', 'TIKTOK')
)
SELECT platform, CASE WHEN lt IS NULL THEN 'launch_null' ELSE 'launch_filled' END AS launch_state, COALESCE(id_month, '<no_id>') AS id_month,
       COUNT(*) AS n,
       SUM(CASE WHEN lt IS NOT NULL AND ABS(DATEDIFF(TO_DATE(SUBSTR(lt, 1, 10), 'yyyy-mm-dd'), TO_DATE(id_date, 'yyyy-mm-dd'), 'dd')) <= 1 THEN 1 ELSE 0 END) AS filled_match_within_1d
FROM d
GROUP BY platform, CASE WHEN lt IS NULL THEN 'launch_null' ELSE 'launch_filled' END, COALESCE(id_month, '<no_id>')
ORDER BY platform, launch_state, id_month LIMIT 200;

