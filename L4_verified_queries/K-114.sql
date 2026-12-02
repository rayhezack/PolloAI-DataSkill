-- K-114 当日续费（自然日）：分类型续费金额/订单/用户 + 当日自动续订率 + 当日金额续费率
-- status: deprecated; superseded_by: K-115（2026-12-01 DS：当日续费统一用续费表，口径为自动扣费）
-- 本文件按订单表自然日计算，只作历史对照，问数不得使用。
-- metrics: M-PAY-028 当日续费金额、M-PAY-029 当日续订用户数、M-PAY-030 当日续订订单量、
--          M-PAY-020 当日自动续订率、M-PAY-032 当日金额续费率；分母 M-PAY-016 到期用户数、M-PAY-031 到期应续金额
-- tables: T-001 订单明细表（按支付日）、T-003 续费到期日表（按到期日，五维 ALL）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：当日续费按支付日，不限定到期日；默认主数字是自动扣费（RENEW）。
--   升级/降级/周期重置单列，四类合计只作参考，不用于算比率。
--   当日自动续订率 = 当天自动扣费用户 ÷ 当天到期用户；当日金额续费率 = 当天自动扣费金额 ÷ 当天到期应续金额。
--   分子分母各按自然日，不要求同一批人。
--   period_total 行的用户数为“用户·天”（各日相加），与到期用户·天对齐计算比率；不是期间去重人数。
--   交易类型只按 pay_type 划分；升级里子类型为 FIRST_SUB 的少量订单（2026-10 共 59 笔）是否排除待 DS 确认，当前未排除。
-- evidence（2026-12-01 生产实跑 20261030~31，与样本逐项一致）: L5_evals/evidence/section15_daily_renewal_k114_result.json
WITH renew_orders AS (
    SELECT TO_CHAR(pay_date,'yyyymmdd') AS stat_date, UPPER(pay_type) AS pay_type,
           payment_id, NULLIF(TRIM(CAST(user_id AS STRING)),'') AS user_id,
           CAST(amount_received_usd AS DOUBLE) AS amount_usd
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_order = 1
      AND UPPER(pay_type) IN ('RENEW','CYCLE_RESET','UPGRADE','DOWNGRADE')
),
renew_daily AS (
    SELECT stat_date,
           SUM(CASE WHEN pay_type='RENEW' THEN amount_usd END) AS auto_amount_usd,
           COUNT(DISTINCT CASE WHEN pay_type='RENEW' THEN payment_id END) AS auto_orders,
           COUNT(DISTINCT CASE WHEN pay_type='RENEW' THEN user_id END) AS auto_users,
           SUM(CASE WHEN pay_type='UPGRADE' THEN amount_usd END) AS upgrade_amount_usd,
           COUNT(DISTINCT CASE WHEN pay_type='UPGRADE' THEN payment_id END) AS upgrade_orders,
           SUM(CASE WHEN pay_type='CYCLE_RESET' THEN amount_usd END) AS cycle_reset_amount_usd,
           COUNT(DISTINCT CASE WHEN pay_type='CYCLE_RESET' THEN payment_id END) AS cycle_reset_orders,
           SUM(CASE WHEN pay_type='DOWNGRADE' THEN amount_usd END) AS downgrade_amount_usd,
           COUNT(DISTINCT CASE WHEN pay_type='DOWNGRADE' THEN payment_id END) AS downgrade_orders,
           SUM(amount_usd) AS all4_amount_usd_reference,
           COUNT(DISTINCT payment_id) AS all4_orders_reference,
           COUNT(DISTINCT user_id) AS all4_users_reference
    FROM renew_orders
    GROUP BY stat_date
),
expire_daily AS (
    SELECT p_date AS stat_date, SUM(expire_user_cnt) AS expire_users, SUM(expire_amount_usd) AS expire_amount_usd
    FROM mc_prd.ads_pollo_transaction_renewal_cohort_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND platform_type='ALL' AND plan_cycle='ALL' AND plan_tier='ALL' AND renew_stage='ALL' AND borderline_tag='ALL'
    GROUP BY p_date
),
daily AS (
    SELECT COALESCE(r.stat_date, e.stat_date) AS stat_date,
           r.auto_amount_usd, r.auto_orders, r.auto_users,
           r.upgrade_amount_usd, r.upgrade_orders, r.cycle_reset_amount_usd, r.cycle_reset_orders,
           r.downgrade_amount_usd, r.downgrade_orders,
           r.all4_amount_usd_reference, r.all4_orders_reference, r.all4_users_reference,
           e.expire_users, e.expire_amount_usd
    FROM renew_daily r
    FULL OUTER JOIN expire_daily e ON r.stat_date = e.stat_date
)
SELECT 'daily' AS row_type, stat_date AS period_start, stat_date AS period_end,
       auto_amount_usd, auto_orders, auto_users,
       upgrade_amount_usd, upgrade_orders, cycle_reset_amount_usd, cycle_reset_orders, downgrade_amount_usd, downgrade_orders,
       all4_amount_usd_reference, all4_orders_reference, all4_users_reference,
       expire_users, expire_amount_usd,
       CAST(auto_users AS DOUBLE) / NULLIF(expire_users, 0) AS daily_auto_renewal_rate,
       auto_amount_usd / NULLIF(expire_amount_usd, 0) AS daily_auto_amount_renewal_rate
FROM daily
UNION ALL
SELECT 'period_total', MIN(stat_date), MAX(stat_date),
       SUM(auto_amount_usd), SUM(auto_orders), SUM(auto_users),
       SUM(upgrade_amount_usd), SUM(upgrade_orders), SUM(cycle_reset_amount_usd), SUM(cycle_reset_orders), SUM(downgrade_amount_usd), SUM(downgrade_orders),
       SUM(all4_amount_usd_reference), SUM(all4_orders_reference), SUM(all4_users_reference),
       SUM(expire_users), SUM(expire_amount_usd),
       CAST(SUM(auto_users) AS DOUBLE) / NULLIF(SUM(expire_users), 0),
       SUM(auto_amount_usd) / NULLIF(SUM(expire_amount_usd), 0)
FROM daily
ORDER BY row_type, period_start;
