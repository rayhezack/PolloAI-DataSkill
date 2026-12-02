-- K-109 广告 LTV 与 ROAS：按端 × 平台，再给端合计与总体；任选一个窗口
-- status: pilot; owner: 数据组; created: 2026-11-27; rewritten: 2026-12-01
-- metrics: M-AD-005 归因GMV、M-AD-006 LTV、M-AD-013 ROAS、M-AD-001 消耗、M-AD-004 D0 注册
-- table: T-010 投放日表 ads_pollo_ad_attribution_delivery_daily_hip
-- parameters: ${start_date}, ${end_date} 为投放日 yyyymmdd；${as_of_date} 为取数日；${window} 取 0/14/30/60/90/180/360/all
-- 口径（DS 2026-12-01）：LTV = GMV_N ÷ D0 广告归因注册（分母不随 N 变）；ROAS = GMV_N ÷ 花费；毛额，不算 ROI。
--   Web、App 都用全部平台，不做平台限制；先按端 × 平台汇总再相除；截到 T-2，有限 N 只用投放日 + N ≤ 昨日的日期。
--   比较多个窗口时，end_date 统一到最大 N 的成熟截止日。
-- evidence: L5_evals/evidence/section15_ltv_roas_k109_result.json

-- 1. 取出当期窗口的 GMV，并只保留窗口已成熟的投放日
WITH base AS (
    SELECT source_end, LOWER(ad_platform) AS ad_platform, cost_usd, reg_user_cnt_d0,
           CASE '${window}'
             WHEN '0'   THEN gmv_usd_d0   WHEN '14'  THEN gmv_usd_d14
             WHEN '30'  THEN gmv_usd_d30  WHEN '60'  THEN gmv_usd_d60
             WHEN '90'  THEN gmv_usd_d90  WHEN '180' THEN gmv_usd_d180
             WHEN '360' THEN gmv_usd_d360 WHEN 'all' THEN gmv_usd_all
           END AS gmv_usd_n
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')
      AND ('${window}' = 'all'
           OR p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -(CAST('${window}' AS BIGINT) + 1), 'dd'),'yyyymmdd'))
),
-- 2. 按端 × 平台汇总
by_platform AS (
    SELECT source_end, ad_platform,
           SUM(cost_usd) AS cost_usd, SUM(reg_user_cnt_d0) AS reg_d0, SUM(gmv_usd_n) AS gmv_usd_n
    FROM base
    GROUP BY source_end, ad_platform
),
-- 3. 加上端合计和总体
all_rows AS (
    SELECT source_end, ad_platform, cost_usd, reg_d0, gmv_usd_n FROM by_platform
    UNION ALL
    SELECT source_end, '端合计', SUM(cost_usd), SUM(reg_d0), SUM(gmv_usd_n) FROM by_platform GROUP BY source_end
    UNION ALL
    SELECT '总体', '总体', SUM(cost_usd), SUM(reg_d0), SUM(gmv_usd_n) FROM by_platform
)
SELECT source_end, ad_platform, '${window}' AS window_name,
       cost_usd, reg_d0, gmv_usd_n,
       gmv_usd_n / NULLIF(reg_d0, 0)   AS ltv_usd,
       gmv_usd_n / NULLIF(cost_usd, 0) AS roas
FROM all_rows
ORDER BY source_end, ad_platform;
