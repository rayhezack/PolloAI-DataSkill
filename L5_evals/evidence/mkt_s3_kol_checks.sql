-- 营销域 S3（重建版，2026-12-02）只读核验。T-018/T-020 快照 20261201；“11 月”= 上线日 2026-11-01~11-30。

-- [q5_first_week_views] T-019：11-17~11-23 上线内容第 7 天累计与逐日新增加总对比
-- [q5_first_week_views] T-014：11-17~11-22 上线内容的第 0 天行、逐日新增加总与第 7 天累计对比
WITH v AS (
  SELECT kol_post_id, SUBSTR(kol_post_id, 1, INSTR(kol_post_id, ':') - 1) AS src, kol_line,
         days_after_launch AS d, view_count, view_increase
  FROM dwd_pollo_marketing_kol_post_view_daily_dip
  WHERE p_date BETWEEN '20261117' AND '20261201'
    AND CAST(published_date AS STRING) BETWEEN '2026-11-17' AND '2026-11-23'
    AND days_after_launch BETWEEN 0 AND 7
),
p AS (
  SELECT kol_post_id, MAX(src) AS src, MAX(kol_line) AS kol_line, COUNT(*) AS n_days,
         MAX(CASE WHEN d = 0 THEN 1 ELSE 0 END) AS has_d0,
         MAX(CASE WHEN d = 0 AND view_increase IS NULL THEN 1 ELSE 0 END) AS d0_inc_null,
         MAX(CASE WHEN d = 0 THEN view_count END) AS d0_views,
         MAX(CASE WHEN d = 7 THEN view_count END) AS d7_views,
         MAX(view_count) AS max_views_d0_7,
         SUM(view_increase) AS sum_inc,
         SUM(CASE WHEN view_increase IS NULL THEN 1 ELSE 0 END) AS null_inc_days,
         SUM(CASE WHEN view_increase < 0 THEN 1 ELSE 0 END) AS neg_inc_days
  FROM v GROUP BY kol_post_id
)
SELECT src, kol_line, COUNT(*) AS posts, SUM(CASE WHEN n_days = 8 THEN 1 ELSE 0 END) AS posts_all_8_days,
       SUM(has_d0) AS posts_has_d0, SUM(d0_inc_null) AS posts_d0_inc_null, SUM(null_inc_days) AS null_inc_days,
       SUM(neg_inc_days) AS neg_inc_days, SUM(CASE WHEN d7_views IS NOT NULL THEN 1 ELSE 0 END) AS posts_has_d7,
       SUM(d0_views) AS d0_views, SUM(d7_views) AS d7_views, SUM(max_views_d0_7) AS max_views_d0_7, SUM(sum_inc) AS sum_inc_d0_7
FROM p GROUP BY src, kol_line ORDER BY posts DESC LIMIT 50;

-- [q7_country_values] 11 月 T-018 国家原值分布
-- [q7_country_values] 近 30 天（10-31~11-29）T-013 国家原值归一后分布
SELECT kol_line, COALESCE(UPPER(TRIM(country_raw)), '<NULL>') AS country_norm, COUNT(*) AS posts, ROUND(SUM(cost_usd), 2) AS cost_usd
FROM dwd_pollo_marketing_kol_post_dfp
WHERE p_date = '20261201' AND is_launched = 1 AND is_dup_entry = 0
  AND CAST(published_date AS STRING) BETWEEN '2026-11-01' AND '2026-11-30'
GROUP BY kol_line, COALESCE(UPPER(TRIM(country_raw)), '<NULL>')
ORDER BY posts DESC LIMIT 80;

-- [q8_missing_country_lang] 11 月没有国家的内容按业务线/平台/语言
-- [q8_missing_country_lang] 近 30 天无国家内容按业务线/平台/语言分布
SELECT kol_line, COALESCE(social_platform, '<NULL>') AS social_platform, COALESCE(LOWER(TRIM(language_raw)), '<NULL>') AS lang,
       COUNT(*) AS posts, ROUND(SUM(cost_usd), 2) AS cost_usd, SUM(view_count) AS views
FROM dwd_pollo_marketing_kol_post_dfp
WHERE p_date = '20261201' AND is_launched = 1 AND is_dup_entry = 0
  AND CAST(published_date AS STRING) BETWEEN '2026-11-01' AND '2026-11-30'
  AND (country_raw IS NULL OR TRIM(country_raw) = '')
GROUP BY kol_line, COALESCE(social_platform, '<NULL>'), COALESCE(LOWER(TRIM(language_raw)), '<NULL>')
ORDER BY posts DESC LIMIT 60;

-- [q9_cost_view_cpm] 11 月花费、观看、CPM 覆盖与加权/直接平均对比
-- [q9_cost_view_cpm] 近 30 天花费、观看、CPM 覆盖与加权/直接平均对比
SELECT kol_line, COUNT(*) AS posts,
       SUM(CASE WHEN cost_usd IS NOT NULL THEN 1 ELSE 0 END) AS has_cost,
       SUM(CASE WHEN cost_usd = 0 THEN 1 ELSE 0 END) AS zero_cost,
       ROUND(SUM(cost_usd), 2) AS cost_lower_bound,
       SUM(CASE WHEN view_count IS NOT NULL THEN 1 ELSE 0 END) AS has_view,
       SUM(view_count) AS views,
       SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN 1 ELSE 0 END) AS cpm_posts,
       ROUND(SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN cost_usd END), 2) AS cpm_cost,
       SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN view_count END) AS cpm_views,
       ROUND(SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN cost_usd END) * 1000.0 / SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN view_count END), 4) AS cpm_weighted,
       ROUND(AVG(cpm_usd), 4) AS cpm_naive_avg,
       SUM(CASE WHEN view_asof_date IS NOT NULL THEN 1 ELSE 0 END) AS has_asof,
       MIN(CAST(view_asof_date AS STRING)) AS asof_min, MAX(CAST(view_asof_date AS STRING)) AS asof_max
FROM dwd_pollo_marketing_kol_post_dfp
WHERE p_date = '20261201' AND is_launched = 1 AND is_dup_entry = 0
  AND CAST(published_date AS STRING) BETWEEN '2026-11-01' AND '2026-11-30'
GROUP BY kol_line;

-- [q10_account_scope] T-020 账号按业务线范围与接触状态（快照 20261201）
-- [q10_account_scope] T-015 账号按业务线范围（KOL 线/仅 KOC/其他）与接触状态
SELECT CASE WHEN business_lines IS NULL OR TRIM(business_lines) = '' THEN 'NO_LINE'
            WHEN business_lines RLIKE '(^|,)(X|JAPAN|LONG_VIDEO|SHORT_VIDEO)(,|$)' THEN 'HAS_KOL_LINE'
            WHEN business_lines RLIKE '(^|,)(OPS_KOC|EARN_KOC)(,|$)' AND NOT business_lines RLIKE '(^|,)(AD|SOCIAL_OPS)(,|$)' THEN 'KOC_ONLY'
            ELSE 'OTHER_ONLY' END AS scope,
       COALESCE(contact_status, '<NULL>') AS contact_status,
       COUNT(*) AS accounts, SUM(CASE WHEN cooperation_cnt > 0 THEN 1 ELSE 0 END) AS with_coop
FROM dim_pollo_marketing_kol_account_dfp
WHERE p_date = '20261201'
GROUP BY CASE WHEN business_lines IS NULL OR TRIM(business_lines) = '' THEN 'NO_LINE'
              WHEN business_lines RLIKE '(^|,)(X|JAPAN|LONG_VIDEO|SHORT_VIDEO)(,|$)' THEN 'HAS_KOL_LINE'
              WHEN business_lines RLIKE '(^|,)(OPS_KOC|EARN_KOC)(,|$)' AND NOT business_lines RLIKE '(^|,)(AD|SOCIAL_OPS)(,|$)' THEN 'KOC_ONLY'
              ELSE 'OTHER_ONLY' END,
         COALESCE(contact_status, '<NULL>');

-- [q11_d7_staleness] T-019 第 7 天行的观看截至日滞后
-- [q11_d7_staleness] T-014 第 7 天行的观看截至日滞后天数
SELECT SUBSTR(kol_post_id, 1, INSTR(kol_post_id, ':') - 1) AS src,
       CASE WHEN view_asof_date IS NULL THEN 'asof_null' ELSE CAST(DATEDIFF(stat_date, view_asof_date, 'dd') AS STRING) END AS lag_days,
       COUNT(*) AS d7_rows, SUM(CASE WHEN view_count IS NULL THEN 1 ELSE 0 END) AS view_null_rows
FROM dwd_pollo_marketing_kol_post_view_daily_dip
WHERE p_date BETWEEN '20261124' AND '20261201'
  AND CAST(published_date AS STRING) BETWEEN '2026-11-17' AND '2026-11-23'
  AND days_after_launch = 7
GROUP BY SUBSTR(kol_post_id, 1, INSTR(kol_post_id, ':') - 1),
         CASE WHEN view_asof_date IS NULL THEN 'asof_null' ELSE CAST(DATEDIFF(stat_date, view_asof_date, 'dd') AS STRING) END
ORDER BY src, lag_days LIMIT 100;

-- [lv_zero] 长视频花费为 0 或空的内容对照源表价格（快照 20261201）
WITH src AS (
    SELECT source_key AS source_system, bitable_record_id AS src_id, GET_JSON_OBJECT(fields_json, '$.美金价格') AS src_price_raw
    FROM ods_pollo_feishu_kol_promo_record_dfp WHERE p_date = '20261201' AND SUBSTR(source_key, 1, 8) <> 'kol_res_'
    UNION ALL
    SELECT source_key, bitable_record_id, GET_JSON_OBJECT(fields_json, '$.美金价格')
    FROM ods_pollo_feishu_kol_bitable_record_dfp WHERE p_date = '20261201'
),
k AS (
    SELECT kol_post_id, source_system, src_id, published_date, cost_usd, is_launched, is_dup_entry
    FROM dwd_pollo_marketing_kol_post_dfp
    WHERE p_date = '20261201' AND kol_line = 'LONG_VIDEO'
),
j AS (
    SELECT k.*, s.src_price_raw,
           CASE WHEN s.src_id IS NULL THEN 'src_not_found'
                WHEN s.src_price_raw IS NULL OR TRIM(s.src_price_raw) IN ('', '""', '[]', 'null') THEN 'src_empty'
                WHEN LOWER(s.src_price_raw) RLIKE '免费|free|置换' THEN 'src_free_text'
                WHEN REGEXP_REPLACE(s.src_price_raw, '[^0-9.]', '') RLIKE '^0*(\\.0+)?$' THEN 'src_zero'
                ELSE 'src_has_amount' END AS src_class
    FROM k LEFT JOIN src s ON s.source_system = k.source_system AND s.src_id = k.src_id
)
SELECT CASE WHEN cost_usd IS NULL THEN 'dwd_null' WHEN cost_usd = 0 THEN 'dwd_zero' ELSE 'dwd_positive' END AS dwd_cost,
       src_class, source_system,
       CASE WHEN is_launched = 1 AND is_dup_entry = 0 THEN 'valid' ELSE 'excluded' END AS valid_flag,
       COUNT(*) AS posts,
       SUM(CASE WHEN CAST(published_date AS STRING) BETWEEN '2026-11-01' AND '2026-11-30' THEN 1 ELSE 0 END) AS posts_nov,
       MIN(CAST(published_date AS STRING)) AS first_pub, MAX(CAST(published_date AS STRING)) AS last_pub
FROM j
WHERE cost_usd IS NULL OR cost_usd = 0
GROUP BY CASE WHEN cost_usd IS NULL THEN 'dwd_null' WHEN cost_usd = 0 THEN 'dwd_zero' ELSE 'dwd_positive' END,
         src_class, source_system, CASE WHEN is_launched = 1 AND is_dup_entry = 0 THEN 'valid' ELSE 'excluded' END
ORDER BY dwd_cost, src_class, source_system
LIMIT 100;

-- [q6_future_dates] T-018 上线日晚于快照日或为空的记录（快照 20261201）
SELECT source_system, COALESCE(CAST(published_date AS STRING), '<NULL>') AS pub, is_launched, is_dup_entry, COUNT(*) AS n,
       SUM(CASE WHEN view_count IS NOT NULL THEN 1 ELSE 0 END) AS has_view
FROM dwd_pollo_marketing_kol_post_dfp
WHERE p_date = '20261201' AND (published_date IS NULL OR CAST(published_date AS STRING) > '2026-12-01')
GROUP BY source_system, COALESCE(CAST(published_date AS STRING), '<NULL>'), is_launched, is_dup_entry
ORDER BY n DESC LIMIT 50;
