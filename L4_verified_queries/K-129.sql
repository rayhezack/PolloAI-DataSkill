-- K-129 SEO 页面访问：按天和页面分档汇总页面浏览量（PV），并列出单页单日的 PV、UV、登录 UV
-- status: pending_review（营销域 S4 2026-12-02 营销域评审人业务建议，待 DS 评审）; owner: 数据组; created: 2026-12-02
-- tables: T-025 SEO 页面日报 ads_pollo_seo_page_daily_dip
-- parameters: ${start_date}/${end_date}=yyyymmdd（访问日，北京时间，闭区间）；${path_like}=normalized_path 的 LIKE 条件（如 '/ja/%'，全部填 '%'）
-- metrics: M-MKT-026 SEO 页面浏览量 PV、M-MKT-027 SEO 单页单日访问人数 UV；dimensions: D-031 SEO 页面与语言、D-033 SEO 页面分档
-- evidence: L5_evals/evidence/mkt_s4_k129_result.json（访问日 2026-11-01~11-30）
-- 端别：只有 Web。
-- 输出两组行：row_type='DAY' 按访问日 × 页面分档汇总 PV（可加）；row_type='PAGE_DAY' 列出 PV 最多的页面 × 天（最多 500 行），带 UV 和登录 UV。
-- 防坑：PV、UV 是该页全部 Web 访问，不区分自然和付费来源；UV、登录 UV 只在单页单日有效，不能跨页面、跨天相加，所以 DAY 行不给 UV（P-56）；
--   访问列和注册付费列不是同一批人，不能相除算转化率（P-56）。
WITH b AS (
    SELECT stat_date, normalized_path, locale_code, pv, uv, login_uv,
           CASE WHEN normalized_path = '/' OR normalized_path RLIKE '^/[a-z]{2}/?$' THEN 'home' ELSE 'content' END AS page_group
    FROM mc_prd.ads_pollo_seo_page_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date, 'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND normalized_path LIKE '${path_like}'
),
day_rows AS (
    SELECT 'DAY' AS row_type, TO_CHAR(stat_date, 'yyyy-mm-dd') AS stat_day, page_group AS item, CAST(NULL AS STRING) AS locale_code,
           SUM(pv) AS pv, CAST(NULL AS BIGINT) AS uv, CAST(NULL AS BIGINT) AS login_uv
    FROM b GROUP BY TO_CHAR(stat_date, 'yyyy-mm-dd'), page_group
),
page_rows AS (
    SELECT 'PAGE_DAY' AS row_type, TO_CHAR(stat_date, 'yyyy-mm-dd') AS stat_day, normalized_path AS item, locale_code,
           pv, CAST(uv AS BIGINT) AS uv, CAST(login_uv AS BIGINT) AS login_uv
    FROM b ORDER BY pv DESC LIMIT 500
)
SELECT * FROM (SELECT * FROM day_rows UNION ALL SELECT * FROM page_rows) t
ORDER BY row_type, stat_day, pv DESC
LIMIT 1000;
