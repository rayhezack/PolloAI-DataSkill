-- K-132 竞品合作红人数与红人缺口（按平台 × 层级，以及按竞品）
-- status: pending_review（营销域 S6 2026-12-02 营销域评审人业务建议；连续 7 个快照稳定后再提交 DS，最早 12-07 前后）; owner: 数据组; created: 2026-12-02
-- tables: T-029 竞品红人比对表 ads_pollo_marketing_competitor_kol_dfp（每日全量快照，只读单个分区）
-- parameters: ${snapshot_date}=yyyymmdd（最新快照分区）
-- metrics: M-MKT-040 竞品合作红人数（competitor_coop_accounts）、M-MKT-041 竞品红人缺口数（gap_never_contacted）；dimensions: D-036 竞品红人层级与竞品
-- evidence: L5_evals/evidence/mkt_s6_k132_result.json（快照 20261201）
-- 合作等级：A = 平台“付费合作”标记；B = 合作伙伴标签；C = Instagram 标记 / X @ 竞品官方账号；D = 只在文案或话题里提到，不算合作（按证据推断，以飞书交付说明第七节为准）。
-- 端别：站外营销数据，不分 Web/App 端。回答须标“未评审”和快照日。
-- 口径（S6）：竞品合作红人 = is_competitor_coop = 1；缺口 = 竞品合作过且我们从没接触过（is_contacted = 0）；
--   接触过但没合作成、已合作的单列；只被提及的（is_competitor_coop = 0）单列，不算竞品合作红人。
-- 输出：group_type='platform_tier' 为平台 × 层级明细，group_value='ALL' 为平台汇总，平台也为 'ALL' 的是总汇总；
--   group_type='competitor' 为按合作竞品展开（一个账号合作多家竞品会在多行出现，竞品行之间不能相加）。
-- 防坑：只读单个快照；采集从 11-25 开始累积，账号数每天在涨，不能用单个快照讲趋势；Instagram 才有均播层级，X 层级待定；
--   国家大多为空；均播不能和自家账号库的观看中位数比（P-48、P-59）。
WITH base AS (
    SELECT
        creator_account_key,
        creator_platform,
        COALESCE(tier, '<NULL>') AS tier,
        is_competitor_coop,
        is_contacted,
        contact_status,
        coop_competitors
    FROM mc_prd.ads_pollo_marketing_competitor_kol_dfp
    WHERE p_date = '${snapshot_date}'
),
labeled AS (
    SELECT creator_platform AS g1, tier AS g2, b.* FROM base b
    UNION ALL
    SELECT creator_platform AS g1, 'ALL' AS g2, b.* FROM base b
    UNION ALL
    SELECT 'ALL' AS g1, 'ALL' AS g2, b.* FROM base b
),
by_platform AS (
    SELECT
        'platform_tier' AS group_type,
        g1 AS platform,
        g2 AS group_value,
        COUNT(DISTINCT CASE WHEN is_competitor_coop = 1 THEN creator_account_key END) AS competitor_coop_accounts,
        COUNT(DISTINCT CASE WHEN is_competitor_coop = 1 AND is_contacted = 0 THEN creator_account_key END) AS gap_never_contacted,
        COUNT(DISTINCT CASE WHEN is_competitor_coop = 1 AND is_contacted = 1 AND COALESCE(contact_status, '') <> 'COOPERATED' THEN creator_account_key END) AS contacted_not_cooperated,
        COUNT(DISTINCT CASE WHEN is_competitor_coop = 1 AND contact_status = 'COOPERATED' THEN creator_account_key END) AS already_cooperated,
        COUNT(DISTINCT CASE WHEN is_competitor_coop = 0 THEN creator_account_key END) AS mention_only_accounts
    FROM labeled
    GROUP BY g1, g2
),
by_competitor AS (
    SELECT
        'competitor' AS group_type,
        'ALL' AS platform,
        TRIM(comp) AS group_value,
        COUNT(DISTINCT creator_account_key) AS competitor_coop_accounts,
        COUNT(DISTINCT CASE WHEN is_contacted = 0 THEN creator_account_key END) AS gap_never_contacted,
        COUNT(DISTINCT CASE WHEN is_contacted = 1 AND COALESCE(contact_status, '') <> 'COOPERATED' THEN creator_account_key END) AS contacted_not_cooperated,
        COUNT(DISTINCT CASE WHEN contact_status = 'COOPERATED' THEN creator_account_key END) AS already_cooperated,
        CAST(NULL AS BIGINT) AS mention_only_accounts
    FROM base
    LATERAL VIEW EXPLODE(SPLIT(coop_competitors, ',')) t AS comp
    WHERE is_competitor_coop = 1 AND coop_competitors IS NOT NULL AND coop_competitors <> ''
    GROUP BY TRIM(comp)
)
SELECT * FROM (
    SELECT * FROM by_platform
    UNION ALL
    SELECT * FROM by_competitor
) t
ORDER BY group_type DESC, platform, competitor_coop_accounts DESC
LIMIT 1000;
