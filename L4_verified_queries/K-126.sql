-- K-126 GSC 自然搜索日度表现：全站或单个国家的展示、点击、点击率、加权排名，以及品牌词的展示、点击、点击率（太平洋时间日期，附北京时间对齐日期）
-- status: pending_review（营销域 S4 2026-12-02 营销域评审人业务建议，待 DS 评审）; owner: 数据组; created: 2026-12-02
-- tables: T-022 GSC 国家×设备表 ods_pollo_gsc_country_device_metrics_dip（加总等于全站表 T-021）、T-024 GSC 搜索词表 ods_pollo_gsc_query_page_metrics_dip
-- parameters: ${start_date}/${end_date}=yyyymmdd（太平洋时间日期，闭区间）；${country_iso3}=三位小写国家码（usa、jpn 等），填 all 表示全站
-- metrics: M-MKT-018 搜索展示数、M-MKT-019 搜索点击数、M-MKT-020 搜索点击率、M-MKT-021 加权平均排名、M-MKT-023 品牌词展示数、M-MKT-024 品牌词点击数、M-MKT-025 品牌词点击率
-- dimensions: D-030 GSC 国家与设备、D-032 GSC 品牌词
-- evidence: L5_evals/evidence/mkt_s4_k126_result.json（太平洋时间 2026-10-30~11-29，全站、usa、jpn）
-- 端别：Google 网页搜索数据（https://pollo.ai/），不分 Pollo 的 Web/App 端。
-- 时区：GSC 按太平洋时间切日；和北京时间日度数据并排时用 bj_aligned_date（太平洋时间日期 + 1 天，约三分之二时段重叠）近似对齐，看趋势以周为单位（S4）。
-- 防坑：默认只用终值 is_final = 1，需要最近两天时去掉该条件并标注临时值（P-55）；国家×设备表加总等于全站；
--   搜索词表每天只给 5 万行，只覆盖全站 55%~62% 的点击，品牌词只是被覆盖的部分，不能用全站减品牌词算非品牌词；
--   CTR 先求和再相除，排名按展示加权（P-54）；品牌词按 D-032，写法清单就在下面，发现新写法就补（P-61）。
WITH total AS (
    SELECT
        data_date,
        SUM(clicks) AS total_clicks,
        SUM(impressions) AS total_impressions,
        SUM(position * impressions) AS pos_x_impr
    FROM mc_prd.ods_pollo_gsc_country_device_metrics_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND REPLACE(data_date, '-', '') BETWEEN '${start_date}' AND '${end_date}'
      AND is_final = 1
      AND ('${country_iso3}' = 'all' OR country = '${country_iso3}')
    GROUP BY data_date
),
brand AS (
    SELECT
        data_date,
        SUM(clicks) AS brand_clicks,
        SUM(impressions) AS brand_impressions,
        SUM(position * impressions) AS brand_pos_x_impr
    FROM mc_prd.ods_pollo_gsc_query_page_metrics_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND REPLACE(data_date, '-', '') BETWEEN '${start_date}' AND '${end_date}'
      AND is_final = 1
      AND ('${country_iso3}' = 'all' OR country = '${country_iso3}')
      -- D-032 品牌词：含 pollo，或 polo ai / poloai / ポロai / ポロエーアイ / 폴로ai / поло аи 等拼写和音译变体；排除非 Pollo AI 的 pollo 词
      AND (LOWER(query) LIKE '%pollo%'
           OR LOWER(query) RLIKE '(^|[^a-z])(polo|poloo|polllo|poll)[ .]{0,2}(ai|ia|aı)([^a-z]|$)'
           OR LOWER(query) RLIKE '(poloai|polooai|poloia|pollai|aipolo)'
           OR LOWER(query) RLIKE 'ポロ[ ー]?(ai|エーアイ)|폴로 ?ai|пол+о ?(аи|ии|ai)')
      AND NOT LOWER(query) RLIKE '(pollos|receta|chicken|frito|asado|horno|brasa|tropical|pollo loco|campero|enchilada|pechuga)'
    GROUP BY data_date
)
SELECT
    t.data_date AS pt_date,
    TO_CHAR(DATEADD(TO_DATE(t.data_date, 'yyyy-mm-dd'), 1, 'dd'), 'yyyy-mm-dd') AS bj_aligned_date,
    '${country_iso3}' AS country_iso3,
    t.total_impressions,
    t.total_clicks,
    ROUND(t.total_clicks / NULLIF(t.total_impressions, 0), 4) AS total_ctr,
    ROUND(t.pos_x_impr / NULLIF(t.total_impressions, 0), 2) AS total_weighted_position,
    b.brand_impressions,
    b.brand_clicks,
    ROUND(b.brand_clicks / NULLIF(b.brand_impressions, 0), 4) AS brand_ctr,
    ROUND(b.brand_pos_x_impr / NULLIF(b.brand_impressions, 0), 2) AS brand_weighted_position
FROM total t
LEFT JOIN brand b ON t.data_date = b.data_date
ORDER BY pt_date
LIMIT 1000;
