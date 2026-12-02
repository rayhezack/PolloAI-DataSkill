-- K-107 大盘获客成本 CAC：每天和期间合计，Web / App / 总体
-- status: pilot（DS 2026-12-02 评审确认）; owner: 数据组; created: 2026-11-27; rewritten: 2026-12-01
-- metric: M-AD-007；table: T-010 投放日表 ads_pollo_ad_attribution_delivery_daily_hip
-- parameters: ${start_date}, ${end_date} 为投放日 yyyymmdd 闭区间；${as_of_date} 为取数日 yyyymmdd
-- 口径（DS 2026-12-01）：CAC = 当天广告花费 ÷ 当天广告归因注册数（reg_user_cnt_d0，注册日 = 投放日），同一张表计算。
--   只含广告带来的注册，不含自然注册；先合计花费和注册再相除，不平均每天或各渠道的 CAC；零分母返回 NULL。
--   统计截到 T-2（今天和昨天的花费未结清）。投放日表没有汇总行，总体 = Web + App。
--   旧版用注册日表（花费日成本 ÷ 注册日注册），已于 2026-12-01 改为本口径。
-- evidence: L5_evals/evidence/section15_cac_delivery_k107_result.json

-- 1. 每天每端的花费和当天注册
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end,
           SUM(cost_usd) AS cost_usd,
           SUM(reg_user_cnt_d0) AS reg_users
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')
    GROUP BY p_date, source_end
),
-- 2. 加上每天的总体行（总体 = Web + App）
daily AS (
    SELECT stat_date, source_end, cost_usd, reg_users FROM daily_end
    UNION ALL
    SELECT stat_date, '总体', SUM(cost_usd), SUM(reg_users) FROM daily_end GROUP BY stat_date
)
SELECT 'daily' AS row_type, stat_date AS period_start, stat_date AS period_end, source_end,
       cost_usd, reg_users, cost_usd / NULLIF(reg_users, 0) AS cac_usd
FROM daily
UNION ALL
SELECT 'period_total', MIN(stat_date), MAX(stat_date), source_end,
       SUM(cost_usd), SUM(reg_users), SUM(cost_usd) / NULLIF(SUM(reg_users), 0)
FROM daily
GROUP BY source_end
ORDER BY row_type, period_start, source_end;
