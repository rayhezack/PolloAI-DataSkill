-- K-123 自家 KOL 上线后 7 日累计观看量（首周观看量）
-- status: pending_review（营销域 S3 2026-12-02 营销域评审人业务建议，待 DS 评审）; owner: 数据组; created: 2026-12-02
-- tables: T-019 自家 KOL 逐日观看表 dwd_pollo_marketing_kol_post_view_daily_dip（第 7 天的行在分区 p_date = 上线日 + 7 天）
-- parameters: ${start_date}/${end_date}=yyyy-mm-dd（东八区上线日，闭区间）；只统计已满 7 天的内容：end_date 不晚于最新分区日减 7 天
-- metrics: M-MKT-006 上线后 7 日累计观看量；dimensions: D-025 业务线
-- evidence: L5_evals/evidence/mkt_s3_k123_result.json（上线日 2026-11-17~11-23）
-- 端别：站外营销数据，不分 Web/App 端。
-- 读法：首周观看量 = 上线后第 7 天读到的累计观看量，不加总逐日新增 view_increase（P-52）。同一窗口内上线、在 T-019 有任意一天记录的内容作分母；
--   没有第 7 天记录的条数单列，不当成 0。kol_line='ALL' 是跨业务线汇总行，不能与明细行相加。
-- 输出 posts_with_d7_views（第 7 天有观看值的条数）与 d7_stale_posts（观看截至日早于第 7 天的条数）：KOL Manager 多数滞后 1 天，X 组没有截至日。
-- 防坑：T-019 不含日本营销部；KOL Manager 10-01~11-16 上线的内容没有逐日数据；X 组手填，第 7 天的值可能是更早的手填值；
--   Hina、Niko 在 11-23 前记在 X 线，转入日本营销部后不再进本表，这批内容没有第 7 天记录；短视频仅含 Ines 团队 12 人（P-47、P-52）。
WITH posts AS (
    SELECT kol_post_id, MAX(kol_line) AS kol_line
    FROM mc_prd.dwd_pollo_marketing_kol_post_view_daily_dip
    WHERE p_date BETWEEN REPLACE('${start_date}', '-', '')
                     AND TO_CHAR(DATEADD(TO_DATE('${end_date}', 'yyyy-mm-dd'), 7, 'dd'), 'yyyymmdd')
      AND CAST(published_date AS STRING) BETWEEN '${start_date}' AND '${end_date}'
      AND days_after_launch BETWEEN 0 AND 7
    GROUP BY kol_post_id
),
d7 AS (
    SELECT kol_post_id,
           view_count AS d7_views,
           CASE WHEN view_asof_date IS NOT NULL AND view_asof_date < stat_date THEN 1 ELSE 0 END AS is_stale
    FROM mc_prd.dwd_pollo_marketing_kol_post_view_daily_dip
    WHERE p_date BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyy-mm-dd'), 7, 'dd'), 'yyyymmdd')
                     AND TO_CHAR(DATEADD(TO_DATE('${end_date}', 'yyyy-mm-dd'), 7, 'dd'), 'yyyymmdd')
      AND CAST(published_date AS STRING) BETWEEN '${start_date}' AND '${end_date}'
      AND days_after_launch = 7
),
j AS (
    SELECT p.kol_line, p.kol_post_id, d.kol_post_id AS d7_post_id, d.d7_views, d.is_stale
    FROM posts p
    LEFT JOIN d7 d ON p.kol_post_id = d.kol_post_id
)
SELECT kol_line,
       COUNT(*) AS posts_in_t014,
       COUNT(d7_post_id) AS posts_with_d7,
       COUNT(d7_views) AS posts_with_d7_views,
       COUNT(*) - COUNT(d7_post_id) AS posts_without_d7,
       SUM(d7_views) AS d7_cumulative_views,
       SUM(is_stale) AS d7_stale_posts
FROM j
GROUP BY kol_line
UNION ALL
SELECT 'ALL' AS kol_line,
       COUNT(*) AS posts_in_t014,
       COUNT(d7_post_id) AS posts_with_d7,
       COUNT(d7_views) AS posts_with_d7_views,
       COUNT(*) - COUNT(d7_post_id) AS posts_without_d7,
       SUM(d7_views) AS d7_cumulative_views,
       SUM(is_stale) AS d7_stale_posts
FROM j;
