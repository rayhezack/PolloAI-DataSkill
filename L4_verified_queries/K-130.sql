-- K-130 Pollo Earn KOC 投稿数、合格投稿数、可计入曝光与奖励成本（按发布时间，按投稿类型 × 标准活动）
-- status: pending_review（营销域 S5 2026-12-02 营销域评审人业务建议，待 DS 评审）; owner: 数据组; created: 2026-12-02
-- tables: T-026 Pollo Earn 投稿表 dwd_pollo_marketing_earn_post_dfp（每日全量快照，只读单个分区）
-- parameters: ${snapshot_date}=yyyymmdd（昨日快照）；${start_date}/${end_date}=yyyy-mm-dd（发布日期，闭区间）
-- metrics: M-MKT-033 投稿数、M-MKT-044 投稿用户数（creators，各行之间不能相加）、M-MKT-034 合格投稿数、M-MKT-035 可计入曝光量、M-MKT-036 奖励成本；dimensions: D-034 Earn 投稿类型与标准活动
-- evidence: L5_evals/evidence/mkt_s5_k130_result.json（快照 20261201、发布日 2026-11-01~11-30）
-- 端别：站外营销数据，不分 Web/App 端。
-- 口径（S5）：曝光只算满 7 天抓取值（d7）和历史表录入值（is_exposure_countable = 1）；超过 7 天才提交的抓取值单列参考，不并入曝光；
--   合格按表里的 is_qualified；默认按发布时间归属；投稿数按提交次数；奖励成本只算最终金额，还在测量或结算中的只有预估金额，单列不算成本。
-- 输出：post_type × campaign_name_std 明细；campaign_name_std='ALL' 为该投稿类型汇总；post_type='ALL' 为总汇总；
--   post_type='NO_PUBLISHED_AT' 单列没有发布时间的投稿（不受日期窗口限制）。汇总行不能与明细行相加。
-- 防坑：只读单个快照分区；活动汇总用 campaign_name_std；严禁输出 creator_email 等个人信息（P-58）。
WITH base AS (
    SELECT
        post_type,
        COALESCE(campaign_name_std, '<NULL>') AS campaign_name_std,
        CONCAT(source_system, ':', src_id) AS submission_id,
        COALESCE(NULLIF(TRIM(CAST(creator_user_id AS STRING)), ''),
                 CONCAT('email:', NULLIF(LOWER(TRIM(creator_email)), ''))) AS creator_key,   -- 投稿人：主站用户 ID，没有的用邮箱兜底（只去重，不输出）
        is_qualified,
        is_exposure_countable,
        metrics_window,
        view_count,
        final_amount,
        estimated_amount,
        status,
        published_at
    FROM mc_prd.dwd_pollo_marketing_earn_post_dfp
    WHERE p_date = '${snapshot_date}'
),
win AS (
    SELECT * FROM base
    WHERE published_at IS NOT NULL
      AND SUBSTR(CAST(published_at AS STRING), 1, 10) BETWEEN '${start_date}' AND '${end_date}'
),
labeled AS (
    SELECT post_type AS g_type, campaign_name_std AS g_campaign, b.* FROM win b
    UNION ALL
    SELECT post_type AS g_type, 'ALL' AS g_campaign, b.* FROM win b
    UNION ALL
    SELECT 'ALL' AS g_type, 'ALL' AS g_campaign, b.* FROM win b
    UNION ALL
    SELECT 'NO_PUBLISHED_AT' AS g_type, 'ALL' AS g_campaign, b.* FROM base b WHERE published_at IS NULL
)
SELECT
    g_type AS post_type,
    g_campaign AS campaign_name_std,
    COUNT(DISTINCT submission_id) AS submissions,
    COUNT(DISTINCT creator_key) AS creators,
    COUNT(DISTINCT CASE WHEN is_qualified = 1 THEN submission_id END) AS qualified_posts,
    SUM(CASE WHEN is_exposure_countable = 1 THEN 1 ELSE 0 END) AS countable_posts,
    SUM(CASE WHEN is_exposure_countable = 1 THEN view_count END) AS countable_views,
    SUM(CASE WHEN metrics_window = 'submitted_after_7d' THEN 1 ELSE 0 END) AS after_7d_posts,
    SUM(CASE WHEN metrics_window = 'submitted_after_7d' THEN view_count END) AS after_7d_views_reference,
    ROUND(SUM(final_amount), 2) AS final_cost_usd,
    ROUND(SUM(CASE WHEN final_amount IS NULL AND status IN ('pending_measurement', 'settling') THEN estimated_amount END), 2) AS estimated_pending_usd
FROM labeled
GROUP BY g_type, g_campaign
ORDER BY post_type, campaign_name_std
LIMIT 1000;
