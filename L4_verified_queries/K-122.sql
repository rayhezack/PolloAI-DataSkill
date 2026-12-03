-- K-122 自家 KOL 投入产出：按归属国家 × 业务线汇总内容数、KOL 发布账号数、花费下限、累计观看、KOL CPM
-- status: pending_review（营销域 S3 2026-12-02 营销域评审人业务建议，待 DS 评审）; owner: 数据组; created: 2026-12-02
-- tables: T-018 自家 KOL 合作内容表 dwd_pollo_marketing_kol_post_dfp（每日全量快照，只读单个分区）
-- parameters: ${snapshot_date}=yyyymmdd（默认昨日快照；未产出时改用前一天并写明快照日）；${start_date}/${end_date}=yyyy-mm-dd（东八区上线日，闭区间）
-- metrics: M-MKT-001 上线内容数、M-MKT-002 KOL 发布账号数、M-MKT-003 花费下限（total_cost_usd_lower_bound = 已发布 cost_usd_lower_bound + 排期 scheduled_cost_usd）、M-MKT-004 累计观看量、M-MKT-005 KOL CPM、
--          M-MKT-009 短视频 KOL 点赞数（sv_likes）、M-MKT-013 短视频 KOL 点赞率（sv_like_rate），只统计短视频，其他业务线为空；
--          M-MKT-015 KOL 评论数（comments）、M-MKT-016 KOL 分享数（shares），目前字段为空，没有数时不填 0；
--          M-MKT-014 KOL 互动率（engagement_rate_pct，%）：（点赞+评论+分享+收藏）÷ 播放，缺的项按 0，只算至少有一项互动数据的内容；dimensions: D-025 业务线、D-028 KOL 归属国家
-- evidence: L5_evals/evidence/mkt_s3_k122_result.json（快照 20261201、上线日 2026-11-01~11-30）
-- 端别：站外营销数据，不分 Web/App 端。
-- 归属国家（D-028）：日本营销部（JAPAN）整线记 JP；长视频没有国家字段，按语言记 LANG:xx 单列，不并入国家数；
--   区域值（北美、SOUTH ASIA 等）记 REGION:原值 单列；其他线按 country_raw 归一到两位码，归不了的记 UNMAPPED:原值（补进映射），空值记 UNKNOWN。
-- 输出两层：kol_line='ALL' 是该归属国家跨业务线的汇总行（账号已跨线去重），只能单独使用，不能与明细行相加（R4）。
-- 读法：kol_country_out / kol_line_out 是输出的国家和业务线（只有排期、没有已发布内容的组合，t.* 各列为空）；除花费外各列只算已发布内容。
-- 防坑：只读单个快照分区，固定 is_dup_entry=0，已发布 is_launched=1（P-46）；花费是 USD 下限，空值不填 0，同时输出有花费条数（P-50）；
--   长视频源表没填的价格被记成 0（DW-22），长视频 CPM 偏低；CPM 只用花费和观看都有且观看>0 的内容先分别求和再相除，
--   跨行汇总时用 cpm_cost_usd 与 cpm_views 重算（P-51）；KOL 发布账号数跨国家不可相加；短视频仅含 Ines 团队 12 人（P-47）；点赞只有短视频有，评论、转发为空（P-53）。
WITH base AS (
    SELECT
        is_launched,
        kol_line,
        kol_post_id,
        kol_account_key,
        cost_usd,
        view_count,
        comment_count,
        repost_count,
        CASE WHEN kol_line = 'SHORT_VIDEO' THEN like_count END AS sv_like_count,   -- 点赞只有短视频有（M-MKT-009）
        CASE WHEN view_count > 0 AND (like_count IS NOT NULL OR comment_count IS NOT NULL OR repost_count IS NOT NULL)
             THEN COALESCE(like_count, 0) + COALESCE(comment_count, 0) + COALESCE(repost_count, 0) END AS eng_interactions,   -- 互动（M-MKT-014），收藏暂无字段
        CASE
            WHEN kol_line = 'JAPAN' THEN 'JP'
            WHEN kol_line = 'LONG_VIDEO' THEN CONCAT('LANG:', COALESCE(NULLIF(LOWER(TRIM(language_raw)), ''), 'unknown'))
            WHEN country_raw IS NULL OR TRIM(country_raw) = '' THEN 'UNKNOWN'
            WHEN UPPER(TRIM(country_raw)) IN ('US', 'USA', 'UNITED STATES', '美国') THEN 'US'
            WHEN UPPER(TRIM(country_raw)) IN ('JP', 'JPN', 'JAPAN', '日本') THEN 'JP'
            WHEN UPPER(TRIM(country_raw)) IN ('KR', 'KOREA', 'SOUTH KOREA', '韩国') THEN 'KR'
            WHEN UPPER(TRIM(country_raw)) IN ('IN', 'INDIA', '印度') THEN 'IN'
            WHEN UPPER(TRIM(country_raw)) IN ('ES', 'SPAIN', '西班牙') THEN 'ES'
            WHEN UPPER(TRIM(country_raw)) IN ('BR', 'BRAZIL', '巴西') THEN 'BR'
            WHEN UPPER(TRIM(country_raw)) IN ('PK', 'PAKISTAN', '巴基斯坦') THEN 'PK'
            WHEN UPPER(TRIM(country_raw)) IN ('AR', 'ARGENTINA', '阿根廷') THEN 'AR'
            WHEN UPPER(TRIM(country_raw)) IN ('NG', 'NIGERIA', '尼日利亚') THEN 'NG'
            WHEN UPPER(TRIM(country_raw)) IN ('UA', 'UKRAINE', '乌克兰') THEN 'UA'
            WHEN UPPER(TRIM(country_raw)) IN ('ID', 'INDONESIA', '印度尼西亚', '印尼') THEN 'ID'
            WHEN UPPER(TRIM(country_raw)) IN ('TR', 'TURKEY', 'TURKIYE', '土耳其') THEN 'TR'
            WHEN UPPER(TRIM(country_raw)) IN ('CL', 'CHILE', '智利') THEN 'CL'
            WHEN UPPER(TRIM(country_raw)) IN ('GB', 'UK', 'UNITED KINGDOM', '英国') THEN 'GB'
            WHEN UPPER(TRIM(country_raw)) IN ('CN', 'CHINA', '中国') THEN 'CN'
            WHEN UPPER(TRIM(country_raw)) IN ('DE', 'GERMANY', '德国') THEN 'DE'
            WHEN UPPER(TRIM(country_raw)) IN ('VN', 'VIETNAM', 'VIET NAM', '越南') THEN 'VN'
            WHEN UPPER(TRIM(country_raw)) IN ('MY', 'MALAYSIA', '马来西亚') THEN 'MY'
            WHEN UPPER(TRIM(country_raw)) IN ('NL', 'NETHERLANDS', '荷兰') THEN 'NL'
            WHEN UPPER(TRIM(country_raw)) IN ('SA', 'SAUDI ARABIA', '沙特阿拉伯', '沙特') THEN 'SA'
            WHEN UPPER(TRIM(country_raw)) IN ('KE', 'KENYA', '肯尼亚') THEN 'KE'
            WHEN UPPER(TRIM(country_raw)) IN ('DK', 'DENMARK', '丹麦') THEN 'DK'
            WHEN UPPER(TRIM(country_raw)) IN ('UY', 'URUGUAY', '乌拉圭') THEN 'UY'
            WHEN UPPER(TRIM(country_raw)) IN ('CA', 'CANADA', '加拿大') THEN 'CA'
            WHEN UPPER(TRIM(country_raw)) IN ('MX', 'MEXICO', '墨西哥') THEN 'MX'
            WHEN UPPER(TRIM(country_raw)) IN ('BY', 'BELARUS', '白俄罗斯') THEN 'BY'
            WHEN UPPER(TRIM(country_raw)) IN ('BD', 'BANGLADESH', '孟加拉', '孟加拉国') THEN 'BD'
            WHEN UPPER(TRIM(country_raw)) IN ('PL', 'POLAND', '波兰') THEN 'PL'
            WHEN UPPER(TRIM(country_raw)) IN ('AU', 'AUSTRALIA', '澳大利亚', '澳洲') THEN 'AU'
            WHEN UPPER(TRIM(country_raw)) IN ('SE', 'SWEDEN', '瑞典') THEN 'SE'
            WHEN UPPER(TRIM(country_raw)) IN ('PT', 'PORTUGAL', '葡萄牙') THEN 'PT'
            WHEN UPPER(TRIM(country_raw)) IN ('EE', 'ESTONIA', '爱沙尼亚') THEN 'EE'
            WHEN UPPER(TRIM(country_raw)) IN ('AL', 'ALBANIA', '阿尔巴尼亚') THEN 'AL'
            WHEN UPPER(TRIM(country_raw)) IN ('FR', 'FRANCE', '法国') THEN 'FR'
            WHEN UPPER(TRIM(country_raw)) IN ('IT', 'ITALY', '意大利') THEN 'IT'
            WHEN UPPER(TRIM(country_raw)) IN ('RU', 'RUSSIA', '俄罗斯') THEN 'RU'
            WHEN UPPER(TRIM(country_raw)) IN ('TH', 'THAILAND', '泰国') THEN 'TH'
            WHEN UPPER(TRIM(country_raw)) IN ('PH', 'PHILIPPINES', '菲律宾') THEN 'PH'
            WHEN UPPER(TRIM(country_raw)) IN ('EG', 'EGYPT', '埃及') THEN 'EG'
            WHEN UPPER(TRIM(country_raw)) IN ('MA', 'MOROCCO', '摩洛哥') THEN 'MA'
            WHEN UPPER(TRIM(country_raw)) IN ('CZ', 'CZECH REPUBLIC', 'CZECHIA', '捷克') THEN 'CZ'
            WHEN UPPER(TRIM(country_raw)) IN ('DZ', 'ALGERIA', '阿尔及利亚') THEN 'DZ'
            WHEN UPPER(TRIM(country_raw)) IN ('CO', 'COLOMBIA', '哥伦比亚') THEN 'CO'
            WHEN UPPER(TRIM(country_raw)) IN ('PE', 'PERU', '秘鲁') THEN 'PE'
            WHEN UPPER(TRIM(country_raw)) IN ('ZA', 'SOUTH AFRICA', '南非') THEN 'ZA'
            WHEN UPPER(TRIM(country_raw)) IN ('AE', 'UAE', 'UNITED ARAB EMIRATES', '阿联酋') THEN 'AE'
            WHEN UPPER(TRIM(country_raw)) IN ('SG', 'SINGAPORE', '新加坡') THEN 'SG'
            WHEN UPPER(TRIM(country_raw)) IN ('TW', 'TAIWAN', '台湾', '中国台湾') THEN 'TW'
            WHEN UPPER(TRIM(country_raw)) IN ('HK', 'HONG KONG', '香港', '中国香港') THEN 'HK'
            WHEN UPPER(TRIM(country_raw)) IN ('IR', 'IRAN', '伊朗') THEN 'IR'
            WHEN UPPER(TRIM(country_raw)) IN ('IL', 'ISRAEL', '以色列') THEN 'IL'
            WHEN UPPER(TRIM(country_raw)) IN ('北美', 'NORTH AMERICA', '南美', 'SOUTH AMERICA', '拉美', 'LATAM', '非洲', 'AFRICA',
                                              '南亚', 'SOUTH ASIA', '西亚', 'WEST ASIA', '中东', 'MIDDLE EAST', '东南亚', 'SOUTHEAST ASIA',
                                              '欧洲', 'EUROPE', '全球', 'GLOBAL')
                THEN CONCAT('REGION:', UPPER(TRIM(country_raw)))
            WHEN UPPER(TRIM(country_raw)) RLIKE '^[A-Z]{2}$' THEN UPPER(TRIM(country_raw))
            ELSE CONCAT('UNMAPPED:', TRIM(country_raw))
        END AS kol_country
    FROM mc_prd.dwd_pollo_marketing_kol_post_dfp
    WHERE p_date = '${snapshot_date}'
      AND is_dup_entry = 0
      AND (   (is_launched = 1 AND CAST(published_date AS STRING) BETWEEN '${start_date}' AND '${end_date}')
           -- 排期中的合作（还没发布）只用于花费：有计划上线日按计划上线日，没有的按快照日归属（逐卡评审第 5 张）
           OR (is_launched = 0 AND COALESCE(CAST(published_date AS STRING), TO_CHAR(TO_DATE('${snapshot_date}', 'yyyymmdd'), 'yyyy-mm-dd'))
                                   BETWEEN '${start_date}' AND '${end_date}'))
),
launched AS (   -- 已发布内容：内容数、账号数、观看、CPM、互动都只看这一部分
    SELECT * FROM base WHERE is_launched = 1
),
scheduled AS (  -- 排期中的合作花费，按国家 × 业务线和按国家汇总
    SELECT kol_country, kol_line, COUNT(DISTINCT kol_post_id) AS scheduled_posts, ROUND(SUM(cost_usd), 2) AS scheduled_cost_usd
    FROM base WHERE is_launched = 0 GROUP BY kol_country, kol_line
    UNION ALL
    SELECT kol_country, 'ALL' AS kol_line, COUNT(DISTINCT kol_post_id), ROUND(SUM(cost_usd), 2)
    FROM base WHERE is_launched = 0 GROUP BY kol_country
),
detail AS (
    SELECT
        kol_country,
        kol_line,
        COUNT(DISTINCT kol_post_id) AS posts,
        COUNT(DISTINCT kol_account_key) AS kol_accounts,
        SUM(CASE WHEN cost_usd IS NOT NULL THEN 1 ELSE 0 END) AS has_cost_posts,
        ROUND(SUM(cost_usd), 2) AS cost_usd_lower_bound,
        SUM(CASE WHEN view_count IS NOT NULL THEN 1 ELSE 0 END) AS has_view_posts,
        SUM(view_count) AS total_views,
        SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN 1 ELSE 0 END) AS cpm_posts,
        ROUND(SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN cost_usd END), 2) AS cpm_cost_usd,
        SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN view_count END) AS cpm_views,
        ROUND(SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN cost_usd END) * 1000.0
              / NULLIF(SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN view_count END), 0), 4) AS weighted_cpm_usd,
        SUM(CASE WHEN sv_like_count IS NOT NULL THEN 1 ELSE 0 END) AS sv_has_like_posts,
        SUM(sv_like_count) AS sv_likes,
        ROUND(SUM(CASE WHEN sv_like_count IS NOT NULL AND view_count > 0 THEN sv_like_count END)
              / NULLIF(SUM(CASE WHEN sv_like_count IS NOT NULL AND view_count > 0 THEN view_count END), 0), 6) AS sv_like_rate,
        SUM(CASE WHEN comment_count IS NOT NULL THEN 1 ELSE 0 END) AS has_comment_posts,
        SUM(comment_count) AS comments,
        SUM(CASE WHEN repost_count IS NOT NULL THEN 1 ELSE 0 END) AS has_share_posts,
        SUM(repost_count) AS shares,
        SUM(CASE WHEN eng_interactions IS NOT NULL THEN 1 ELSE 0 END) AS eng_posts,
        ROUND(SUM(eng_interactions) * 100.0 / NULLIF(SUM(CASE WHEN eng_interactions IS NOT NULL THEN view_count END), 0), 4) AS engagement_rate_pct
    FROM launched
    GROUP BY kol_country, kol_line
),
rollup_by_country AS (
    SELECT
        kol_country,
        'ALL' AS kol_line,
        COUNT(DISTINCT kol_post_id) AS posts,
        COUNT(DISTINCT kol_account_key) AS kol_accounts,
        SUM(CASE WHEN cost_usd IS NOT NULL THEN 1 ELSE 0 END) AS has_cost_posts,
        ROUND(SUM(cost_usd), 2) AS cost_usd_lower_bound,
        SUM(CASE WHEN view_count IS NOT NULL THEN 1 ELSE 0 END) AS has_view_posts,
        SUM(view_count) AS total_views,
        SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN 1 ELSE 0 END) AS cpm_posts,
        ROUND(SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN cost_usd END), 2) AS cpm_cost_usd,
        SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN view_count END) AS cpm_views,
        ROUND(SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN cost_usd END) * 1000.0
              / NULLIF(SUM(CASE WHEN cost_usd IS NOT NULL AND view_count > 0 THEN view_count END), 0), 4) AS weighted_cpm_usd,
        SUM(CASE WHEN sv_like_count IS NOT NULL THEN 1 ELSE 0 END) AS sv_has_like_posts,
        SUM(sv_like_count) AS sv_likes,
        ROUND(SUM(CASE WHEN sv_like_count IS NOT NULL AND view_count > 0 THEN sv_like_count END)
              / NULLIF(SUM(CASE WHEN sv_like_count IS NOT NULL AND view_count > 0 THEN view_count END), 0), 6) AS sv_like_rate,
        SUM(CASE WHEN comment_count IS NOT NULL THEN 1 ELSE 0 END) AS has_comment_posts,
        SUM(comment_count) AS comments,
        SUM(CASE WHEN repost_count IS NOT NULL THEN 1 ELSE 0 END) AS has_share_posts,
        SUM(repost_count) AS shares,
        SUM(CASE WHEN eng_interactions IS NOT NULL THEN 1 ELSE 0 END) AS eng_posts,
        ROUND(SUM(eng_interactions) * 100.0 / NULLIF(SUM(CASE WHEN eng_interactions IS NOT NULL THEN view_count END), 0), 4) AS engagement_rate_pct
    FROM launched
    GROUP BY kol_country
)
SELECT COALESCE(t.kol_country, s.kol_country) AS kol_country_out, COALESCE(t.kol_line, s.kol_line) AS kol_line_out, t.*,
       COALESCE(s.scheduled_posts, 0) AS scheduled_posts,
       s.scheduled_cost_usd,
       ROUND(COALESCE(t.cost_usd_lower_bound, 0) + COALESCE(s.scheduled_cost_usd, 0), 2) AS total_cost_usd_lower_bound   -- 花费下限（M-MKT-003）= 已发布 + 排期中
FROM (
    SELECT * FROM detail
    UNION ALL
    SELECT * FROM rollup_by_country
) t
FULL OUTER JOIN scheduled s ON t.kol_country = s.kol_country AND t.kol_line = s.kol_line
ORDER BY kol_country_out, kol_line_out
LIMIT 2000;
