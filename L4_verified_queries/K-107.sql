-- status: pilot
-- K-107 Web付费渠道大盘CAC；M-AD-007；2026-11-27最新DS纠正。
-- 全部Web付费渠道成本合计 / 全部Web付费渠道注册人数合计；不含自然渠道注册。
-- 复用T-008注册日表，与渠道CAC K-110使用同一批成本和注册，只改变汇总层级。
-- 成本按花费日、注册按注册日；不是投放日D0注册，也不使用T-009全Web注册。
-- start_date/end_date/as_of_date为yyyymmdd；仅Web、截到T-2；本版生产样本见section11_paid_cac_total_result.json。
-- 主行固定ALL/汇总，保留全部match_level；付费渠道覆盖沿用表内广告归因定义。
-- 输出每日及期间合计；期间用总成本/总付费注册，不平均每日或渠道CAC；零分母返回NULL。
-- 成本覆盖（DW-07）：先按 日×渠道 汇总；某渠道当日有注册但成本整体为NULL（如X、Yandex），
--   cac_usd 仍按"已入库成本/全部付费注册"计算（不删注册、不把NULL写成0），
--   同时输出 signup_without_cost_uv、missing_cost_platform_cnt；二者>0 时交付须注明成本未齐，不称完整CAC。
--   match_level 3 等行本就没有成本，行级NULL是正常的，只看渠道整体是否缺成本。
-- 2026-12-01 Claude Code：新增覆盖列，cac_usd 公式未变；新增列尚未生产重跑。
WITH platform_daily AS (
    SELECT p_date AS stat_date, LOWER(ad_platform) AS ad_platform,
           SUM(cost_usd) AS cost_usd, SUM(cohort_user_cnt) AS paid_signup_uv
    FROM mc_prd.ads_pollo_ad_attribution_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND p_date = TO_CHAR(stat_date,'yyyymmdd')
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'),-2,'dd'),'yyyymmdd')
      AND source_end = 'WEB'
      AND product_type = 'ALL' AND is_first_purchase = '汇总'
    GROUP BY p_date, LOWER(ad_platform)
),
daily AS (
    SELECT stat_date, SUM(cost_usd) AS cost_usd, SUM(paid_signup_uv) AS paid_signup_uv,
           SUM(CASE WHEN cost_usd IS NULL THEN COALESCE(paid_signup_uv,0) ELSE 0 END) AS signup_without_cost_uv,
           COUNT(CASE WHEN cost_usd IS NULL AND paid_signup_uv > 0 THEN 1 END) AS missing_cost_platform_cnt
    FROM platform_daily
    GROUP BY stat_date
)
SELECT 'daily' AS row_type, stat_date AS period_start, stat_date AS period_end,
       cost_usd, paid_signup_uv,
       CAST(cost_usd AS DOUBLE)/NULLIF(paid_signup_uv,0) AS cac_usd,
       signup_without_cost_uv, missing_cost_platform_cnt
FROM daily
UNION ALL
SELECT 'period_total' AS row_type, MIN(stat_date) AS period_start, MAX(stat_date) AS period_end,
       SUM(cost_usd) AS cost_usd, SUM(paid_signup_uv) AS paid_signup_uv,
       -- 某天全部渠道都没有成本时整期返回NULL；部分渠道缺成本时看覆盖列
       CASE WHEN COUNT(*)=COUNT(cost_usd) AND COUNT(*)=COUNT(paid_signup_uv)
            THEN CAST(SUM(cost_usd) AS DOUBLE)/NULLIF(SUM(paid_signup_uv),0)
            ELSE NULL END AS cac_usd,
       SUM(signup_without_cost_uv) AS signup_without_cost_uv,
       SUM(missing_cost_platform_cnt) AS missing_cost_platform_cnt
FROM daily
ORDER BY row_type, period_start;
