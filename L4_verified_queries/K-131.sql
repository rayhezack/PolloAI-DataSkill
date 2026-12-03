-- K-131 官方社媒推广发帖数、内容数与播放量（按发帖月份 × 账号 × 平台）
-- status: pending_review（营销域 S5 2026-12-02 营销域评审人业务建议，待 DS 评审；没有发帖日的帖子降到 5% 以下后再提交 DS）; owner: 数据组; created: 2026-12-02
-- tables: T-027 官方社媒帖子表 ods_pollo_feishu_social_promo_post_dfp（最新分区是前天）；账号对照 T-028
-- parameters: ${snapshot_date}=yyyymmdd（最新分区，是前天不是昨天）；${start_date}/${end_date}=yyyy-mm-dd（发帖日期，北京时间，闭区间）
-- metrics: M-MKT-037 发帖数（links）、M-MKT-038 内容数（contents）、M-MKT-039 播放量（plays）；dimensions: D-035 官方社媒账号与平台
-- evidence: L5_evals/evidence/mkt_s5_k131_result.json（快照 20261130、发帖日 2026-10-01~11-30）
-- 端别：站外营销数据，不分 Web/App 端。回答须标“未评审”，并报出没有发帖日的条数（DW-23）。
-- 读法（S5）：子记录缺账号或上线时间时向上继承父记录（最多两级）；平台按链接域名推；
--   发帖日 = 手填上线时间；为空时 X、TikTok 用链接里的帖子 ID 推算（date_source=inferred_from_id，与手填时间 99% 以上相差不超过 1 天）；
--   仍为空的记为 post_month='NO_DATE' 单列，不受日期窗口限制。
--   发帖数按去重有效链接（每个平台各算一条），内容数按最上级父记录去重；同一链接多行时取最大播放量；play_count = 0 按空值。
-- 输出：post_month × 账号 × 平台明细，加 account='ALL'、platform='ALL' 的月度汇总行；汇总行不能与明细行相加。
-- 防坑：播放量每周一更上周、每月 1 号更上月，近期帖子多半还没有播放量，交付写明快照日（P-57）。
WITH s AS (
    SELECT * FROM mc_prd.ods_pollo_feishu_social_promo_post_dfp WHERE p_date = '${snapshot_date}'
),
r AS (
    SELECT
        c.post_url,
        c.play_count,
        CASE WHEN c.parent_bitable_record_id IS NULL OR TRIM(c.parent_bitable_record_id) = '' THEN c.bitable_record_id
             WHEN p.parent_bitable_record_id IS NULL OR TRIM(p.parent_bitable_record_id) = '' THEN p.bitable_record_id
             ELSE g.bitable_record_id END AS content_id,
        COALESCE(NULLIF(TRIM(c.account_name), ''), NULLIF(TRIM(p.account_name), ''), NULLIF(TRIM(g.account_name), ''), '<未填账号>') AS account,
        COALESCE(NULLIF(TRIM(c.launch_time), ''), NULLIF(TRIM(p.launch_time), ''), NULLIF(TRIM(g.launch_time), '')) AS lt,
        CASE WHEN c.post_url RLIKE 'instagram\\.com' THEN 'INSTAGRAM'
             WHEN c.post_url RLIKE 'tiktok\\.com' THEN 'TIKTOK'
             WHEN c.post_url RLIKE 'youtube\\.com|youtu\\.be' THEN 'YOUTUBE'
             WHEN c.post_url RLIKE '(^|//|\\.)(x|twitter)\\.com' THEN 'X'
             WHEN c.post_url RLIKE 'facebook\\.com|fb\\.watch' THEN 'FACEBOOK'
             WHEN c.post_url RLIKE 'linkedin\\.com' THEN 'LINKEDIN'
             WHEN c.post_url RLIKE 'threads\\.(net|com)' THEN 'THREADS'
             ELSE 'OTHER' END AS platform,
        CAST(REGEXP_EXTRACT(c.post_url, '/status/([0-9]+)', 1) AS BIGINT) AS x_id,
        CAST(REGEXP_EXTRACT(c.post_url, '/video/([0-9]+)', 1) AS BIGINT) AS tk_id
    FROM s c
    LEFT JOIN s p ON c.parent_bitable_record_id = p.bitable_record_id
    LEFT JOIN s g ON p.parent_bitable_record_id = g.bitable_record_id
    WHERE c.post_url LIKE 'http%'
),
d AS (
    SELECT
        post_url, play_count, content_id, account, platform,
        CASE WHEN lt IS NOT NULL THEN SUBSTR(lt, 1, 10)
             WHEN platform = 'X' AND x_id IS NOT NULL
                 THEN TO_CHAR(FROM_UNIXTIME(CAST((FLOOR(x_id / 4194304) + 1288834974657) / 1000 AS BIGINT)), 'yyyy-mm-dd')
             WHEN platform = 'TIKTOK' AND tk_id IS NOT NULL
                 THEN TO_CHAR(FROM_UNIXTIME(CAST(FLOOR(tk_id / 4294967296) AS BIGINT)), 'yyyy-mm-dd')
        END AS post_date,
        CASE WHEN lt IS NOT NULL THEN 'manual'
             WHEN (platform = 'X' AND x_id IS NOT NULL) OR (platform = 'TIKTOK' AND tk_id IS NOT NULL) THEN 'inferred_from_id'
        END AS date_source
    FROM r
),
link AS (
    SELECT
        post_url,
        MAX(account) AS account,
        MAX(platform) AS platform,
        MIN(content_id) AS content_id,
        MIN(post_date) AS post_date,
        MAX(date_source) AS date_source,
        MAX(CASE WHEN play_count > 0 THEN play_count END) AS play
    FROM d
    GROUP BY post_url
),
f AS (
    SELECT CASE WHEN post_date IS NULL THEN 'NO_DATE' ELSE SUBSTR(post_date, 1, 7) END AS post_month, l.*
    FROM link l
    WHERE post_date IS NULL OR post_date BETWEEN '${start_date}' AND '${end_date}'
)
SELECT * FROM (
    SELECT post_month, account, platform,
           COUNT(*) AS links, COUNT(DISTINCT content_id) AS contents,
           SUM(CASE WHEN date_source = 'inferred_from_id' THEN 1 ELSE 0 END) AS links_date_inferred,
           SUM(CASE WHEN play IS NOT NULL THEN 1 ELSE 0 END) AS links_with_play,
           SUM(play) AS plays
    FROM f GROUP BY post_month, account, platform
    UNION ALL
    SELECT post_month, 'ALL' AS account, 'ALL' AS platform,
           COUNT(*) AS links, COUNT(DISTINCT content_id) AS contents,
           SUM(CASE WHEN date_source = 'inferred_from_id' THEN 1 ELSE 0 END) AS links_date_inferred,
           SUM(CASE WHEN play IS NOT NULL THEN 1 ELSE 0 END) AS links_with_play,
           SUM(play) AS plays
    FROM f GROUP BY post_month
) t
ORDER BY post_month, account, platform
LIMIT 2000;
