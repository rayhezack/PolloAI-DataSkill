-- K-127 GSC 落地页表现：按语言目录汇总，或列出单个落地页的展示、点击、点击率、加权排名（太平洋时间日期）
-- status: pending_review（营销域 S4 2026-12-02 营销域评审人业务建议，待 DS 评审）; owner: 数据组; created: 2026-12-02
-- tables: T-023 GSC 落地页表 ods_pollo_gsc_page_metrics_dip
-- parameters: ${start_date}/${end_date}=yyyymmdd（太平洋时间日期，闭区间）；${page_like}=落地页 URL 的 LIKE 条件（如 '%/ja/%'，全部填 '%'）
-- metrics: M-MKT-022 GSC 落地页展示数与点击数（及页面级点击率、加权排名）；dimensions: D-031 SEO 页面与语言
-- evidence: L5_evals/evidence/mkt_s4_k127_result.json（太平洋时间 2026-10-30~11-29）
-- 端别：Google 网页搜索数据（https://pollo.ai/），不分 Pollo 的 Web/App 端。
-- 输出两组行：row_type='LANG' 按语言目录（路径第一段是两位语言码就取它，否则记 en）汇总；row_type='PAGE' 列出展示最多的落地页（最多 200 个）。
-- 防坑：一次搜索出现两个 pollo 页面算两次展示，落地页合计比全站多，不能当全站总量（P-54）；只用终值 is_final = 1（P-55）；
--   只有展示、没有点击的少量冷门页面不在本表；CTR 先求和再相除，排名按展示加权。
WITH p AS (
    SELECT page,
           CASE WHEN REGEXP_EXTRACT(page, '^https://pollo\\.ai/([a-z]{2})(/|$)', 1) IN ('ja','es','de','ko','pt','fr','it','ru','tr','ar','zh','id','tw','th','pl','nl','da','nb','vi','hi','sv','fi','cs','uk','ms')
                THEN REGEXP_EXTRACT(page, '^https://pollo\\.ai/([a-z]{2})(/|$)', 1) ELSE 'en' END AS lang_dir,
           clicks, impressions, position
    FROM mc_prd.ods_pollo_gsc_page_metrics_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND REPLACE(data_date, '-', '') BETWEEN '${start_date}' AND '${end_date}'
      AND is_final = 1
      AND page LIKE '${page_like}'
),
lang AS (
    SELECT 'LANG' AS row_type, lang_dir AS item,
           SUM(impressions) AS impressions, SUM(clicks) AS clicks,
           ROUND(SUM(clicks) / NULLIF(SUM(impressions), 0), 4) AS ctr,
           ROUND(SUM(position * impressions) / NULLIF(SUM(impressions), 0), 2) AS weighted_position
    FROM p GROUP BY lang_dir
),
page AS (
    SELECT 'PAGE' AS row_type, page AS item,
           SUM(impressions) AS impressions, SUM(clicks) AS clicks,
           ROUND(SUM(clicks) / NULLIF(SUM(impressions), 0), 4) AS ctr,
           ROUND(SUM(position * impressions) / NULLIF(SUM(impressions), 0), 2) AS weighted_position
    FROM p GROUP BY page
    ORDER BY impressions DESC LIMIT 200
)
SELECT * FROM (SELECT * FROM lang UNION ALL SELECT * FROM page) t
ORDER BY row_type, impressions DESC
LIMIT 300;
