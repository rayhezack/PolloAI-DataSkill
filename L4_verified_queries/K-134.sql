-- K-134 竞品合作帖表现：按竞品 × 平台汇总帖子数、发帖红人数、播放 / 曝光、点赞、评论、分享、互动率
-- status: pending_review（营销域逐卡评审 2026-12-03 营销域评审人业务建议；竞品条目连续 7 个快照稳定后再交 DS）; owner: 数据组; created: 2026-12-03
-- tables: T-030 竞品合作帖子表 dwd_pollo_marketing_competitor_kol_post_dfp（每日全量快照，只读单个分区；一行 = 帖子 × 竞品）
-- parameters: ${snapshot_date}=yyyymmdd（最新快照）；${start_date}/${end_date}=yyyy-mm-dd（发布日，北京时间，闭区间）
-- metrics: M-MKT-045 帖子数、M-MKT-046 Instagram 播放量、M-MKT-047 X 曝光量、M-MKT-048 点赞数、M-MKT-049 评论数、M-MKT-050 分享数、M-MKT-051 互动率；dimensions: D-036
-- evidence: L5_evals/evidence/mkt_cards_s6_result.json（快照 20261202、发布日 2026-11）
-- 合作等级：A = 平台“付费合作”标记；B = 合作伙伴标签；C = Instagram 标记 / X @ 竞品官方账号；D = 只在文案或话题里提到，不算合作（按证据推断，以飞书交付说明第七节为准）。
-- 端别：站外营销数据，不分 Web/App 端。回答标“未评审”和快照日。
-- 口径：只算竞品合作（is_competitor_coop = 1，A～C 级）；Instagram 播放用 play_count（view_count 是旧口径、偏小，不用）；X 用曝光 impression_count，不是播放；
--   分享 = Instagram share_count，X 转推 repost_count + 引用 quote_count；互动率 =（点赞 + 评论 + 分享）÷ 播放（Instagram，只算有播放的帖子）或 ÷ 曝光（X），两个平台分开报。
-- 输出：competitor_name × post_platform 明细；competitor_name = 'ALL' 为跨竞品按帖子去重的汇总。同一条帖子合作多家竞品会出现在多个竞品行下，竞品行之间不能相加。
-- 防坑：一行是帖子 × 竞品，按帖子去重后再求和；互动数据只刷新发布 1～30 天的帖子，更早的停在最后一次读数；Instagram 播放覆盖率很低（DW-34）；
--   只覆盖 Instagram 和 X；11-20 人工名单里的竞品红人没有帖子明细（P-59、P-64）。
WITH pc AS (
    SELECT competitor_name, post_id, post_platform, creator_account_key,
           play_count, impression_count, like_count, comment_count,
           CASE WHEN post_platform = 'INSTAGRAM' THEN share_count
                ELSE CASE WHEN repost_count IS NULL AND quote_count IS NULL THEN NULL ELSE COALESCE(repost_count, 0) + COALESCE(quote_count, 0) END END AS shares,
           CASE WHEN post_platform = 'INSTAGRAM' THEN play_count ELSE impression_count END AS denom
    FROM mc_prd.dwd_pollo_marketing_competitor_kol_post_dfp
    WHERE p_date = '${snapshot_date}'
      AND is_competitor_coop = 1
      AND TO_CHAR(DATEADD(posted_at_utc, 8, 'hh'), 'yyyy-mm-dd') BETWEEN '${start_date}' AND '${end_date}'
),
post AS (   -- 跨竞品汇总用：按帖子去重
    SELECT 'ALL' AS competitor_name, post_id, MAX(post_platform) AS post_platform, MAX(creator_account_key) AS creator_account_key,
           MAX(play_count) AS play_count, MAX(impression_count) AS impression_count, MAX(like_count) AS like_count,
           MAX(comment_count) AS comment_count, MAX(shares) AS shares, MAX(denom) AS denom
    FROM pc GROUP BY post_id
),
u AS (
    SELECT competitor_name, post_id, post_platform, creator_account_key, play_count, impression_count, like_count, comment_count, shares, denom FROM pc
    UNION ALL
    SELECT competitor_name, post_id, post_platform, creator_account_key, play_count, impression_count, like_count, comment_count, shares, denom FROM post
)
SELECT competitor_name, post_platform,
       COUNT(DISTINCT post_id) AS posts,
       COUNT(DISTINCT creator_account_key) AS creators,
       COUNT(play_count) AS posts_with_play,
       SUM(play_count) AS ig_plays,
       SUM(impression_count) AS x_impressions,
       SUM(like_count) AS likes,
       SUM(comment_count) AS comments,
       SUM(shares) AS shares,
       ROUND(SUM(CASE WHEN denom > 0 THEN COALESCE(like_count, 0) + COALESCE(comment_count, 0) + COALESCE(shares, 0) END) * 100.0
             / NULLIF(SUM(CASE WHEN denom > 0 THEN denom END), 0), 4) AS engagement_rate_pct
FROM u
GROUP BY competitor_name, post_platform
ORDER BY CASE WHEN competitor_name = 'ALL' THEN 0 ELSE 1 END, posts DESC
LIMIT 500;
