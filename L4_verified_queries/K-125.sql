-- K-125 自家 KOL 按推广功能汇总：内容数、KOL 发布账号数、花费下限、累计观看、KOL CPM、短视频点赞与点赞率
-- status: pending_review（营销域 S3 2026-12-02 营销域评审人业务建议，待 DS 评审）; owner: 数据组; created: 2026-12-02
-- tables: T-018 自家 KOL 合作内容表 dwd_pollo_marketing_kol_post_dfp（每日全量快照，只读单个分区）
-- parameters: ${snapshot_date}=yyyymmdd（默认昨日快照）；${start_date}/${end_date}=yyyy-mm-dd（东八区上线日，闭区间）
-- metrics: M-MKT-001/002/003/004/005/009/013/014 按推广功能拆；dimensions: D-025 业务线、D-029 KOL 推广功能
-- evidence: L5_evals/evidence/mkt_s3_k125_result.json（快照 20261201、上线日 2026-11-01~11-30 与全部历史）
-- 端别：站外营销数据，不分 Web/App 端。
-- 推广功能（D-029）：feature_raw 按 | ｜ 、 , ， / + & 换行拆成多项，每项按映射归到标准功能；一条内容写了几个功能就在每个功能下各算一次，
--   各功能之间不能相加，合计看 feature='ALL' 行（按内容去重）；没填的记 NOT_FILLED（X 组全部没填，日本营销部只填了一部分，DW-24）；
--   映射里没有的写法记 OTHER:原值，看到后补进映射。模型名（Seedance、Kling、GPT Image 等）归 MODEL，套餐（Ultra Plan）归 PLAN。
-- 防坑：只读单个快照分区，固定 is_launched=1 AND is_dup_entry=0（P-46）；花费是下限（P-50）；CPM 先求和再相除（P-51）；
--   点赞只有短视频有，点赞率只用有点赞、观看大于 0 的短视频内容（P-53）；短视频仅含 Ines 团队 12 人（P-47）。
WITH base AS (
    SELECT kol_post_id, kol_line, kol_account_key, cost_usd, view_count,
           CASE WHEN kol_line = 'SHORT_VIDEO' THEN like_count END AS sv_like_count,
           CASE WHEN view_count > 0 AND (like_count IS NOT NULL OR comment_count IS NOT NULL OR repost_count IS NOT NULL)
                THEN COALESCE(like_count, 0) + COALESCE(comment_count, 0) + COALESCE(repost_count, 0) END AS eng_interactions,
           feature_raw
    FROM mc_prd.dwd_pollo_marketing_kol_post_dfp
    WHERE p_date = '${snapshot_date}'
      AND is_launched = 1
      AND is_dup_entry = 0
      AND CAST(published_date AS STRING) BETWEEN '${start_date}' AND '${end_date}'
),
items AS (   -- 一条内容拆成多个功能项；没填的保留一行 NOT_FILLED
    SELECT b.kol_post_id, LOWER(TRIM(f)) AS item
    FROM base b
    LATERAL VIEW EXPLODE(SPLIT(REGEXP_REPLACE(COALESCE(b.feature_raw, ''), '[|｜、,，/+&\\n\\r]', '|'), '\\|')) e AS f
    WHERE TRIM(f) <> ''
),
mapped AS (
    SELECT kol_post_id,
        CASE
            WHEN item RLIKE 'story' THEN 'STORY_VIDEO'
            WHEN item RLIKE 'cinema' THEN 'CINEMA'
            WHEN item RLIKE 'recast' THEN 'RECAST'
            WHEN item RLIKE 'influencer' THEN 'AI_INFLUENCER'
            WHEN item RLIKE 'motion' THEN 'MOTION'
            WHEN item RLIKE 'short drama|短剧' THEN 'SHORT_DRAMA'
            WHEN item RLIKE 'director' THEN 'DIRECTOR'
            WHEN item RLIKE 'mcp' THEN 'MCP'
            WHEN item RLIKE 'agent' THEN 'AGENT'
            WHEN item RLIKE 'mimic' THEN 'MIMIC'
            WHEN item RLIKE 'marketing|commerce|creative|^studio$|brand kit' THEN 'MARKETING_STUDIO'
            WHEN item RLIKE 'photo to|video ads|product listing|product showcase' THEN 'AD_TOOLS'
            WHEN item RLIKE 'seedance|kling|gpt image|happy horse|nano banana|minimax|magi|veo|sora' THEN 'MODEL'
            WHEN item RLIKE 'ultra' THEN 'PLAN'
            WHEN item RLIKE '视频生成|图片生成|生成图片|图生视频|图生图|文生视频|生图生视频|文字生成|音频生成|^video$|^image$|^audio$|image\\s*video' THEN 'GENERAL_GENERATION'
            WHEN item RLIKE 'ugc' THEN 'UGC'
            WHEN item RLIKE '特效|visual effects' THEN 'EFFECTS'
            ELSE CONCAT('OTHER:', item)
        END AS feature
    FROM items
),
post_feature AS (
    SELECT DISTINCT b.kol_post_id, b.kol_line, b.kol_account_key, b.cost_usd, b.view_count, b.sv_like_count, b.eng_interactions,
           COALESCE(m.feature, 'NOT_FILLED') AS feature
    FROM base b
    LEFT JOIN mapped m ON b.kol_post_id = m.kol_post_id
),
unioned AS (
    SELECT kol_post_id, kol_line, kol_account_key, cost_usd, view_count, sv_like_count, eng_interactions, feature FROM post_feature
    UNION ALL
    SELECT kol_post_id, kol_line, kol_account_key, cost_usd, view_count, sv_like_count, eng_interactions, 'ALL' AS feature FROM base
)
SELECT feature,
       COUNT(DISTINCT kol_post_id) AS posts,
       COUNT(DISTINCT kol_account_key) AS kol_accounts,
       COUNT(DISTINCT CASE WHEN cost_usd IS NOT NULL THEN kol_post_id END) AS has_cost_posts,
       ROUND(SUM(cost_usd), 2) AS cost_usd_lower_bound,
       SUM(view_count) AS total_views,
       ROUND(SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN cost_usd END) * 1000.0
             / NULLIF(SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN view_count END), 0), 4) AS kol_cpm_usd,
       SUM(sv_like_count) AS sv_likes,
       ROUND(SUM(CASE WHEN sv_like_count IS NOT NULL AND view_count > 0 THEN sv_like_count END)
             / NULLIF(SUM(CASE WHEN sv_like_count IS NOT NULL AND view_count > 0 THEN view_count END), 0), 6) AS sv_like_rate,
       ROUND(SUM(eng_interactions) * 100.0 / NULLIF(SUM(CASE WHEN eng_interactions IS NOT NULL THEN view_count END), 0), 4) AS engagement_rate_pct,
       CONCAT_WS(',', COLLECT_SET(kol_line)) AS kol_lines
FROM unioned
GROUP BY feature
ORDER BY CASE WHEN feature = 'ALL' THEN 0 ELSE 1 END, posts DESC
LIMIT 500;
