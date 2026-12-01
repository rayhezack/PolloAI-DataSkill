-- K-113 支付日报（当天口径）：支付GMV、订单、用户、当日退款、当日退款率、当天实收GMV
-- status: pending_review; owner: 数据组; created: 2026-12-01
-- metrics: M-PAY-001 支付GMV、M-PAY-005 支付订单数、M-PAY-006 支付用户数、
--          M-PAY-003 当日退款金额、M-PAY-004 当日退款率、M-PAY-002 当天实收GMV
-- tables: T-001 订单明细表（按支付日）、T-013 财务退款流水表（按退款完成日）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：退款按退款完成日计，不回写原支付日；当天实收GMV = 当日支付GMV − 当日退款金额。
--   有效订单、含 API；退款只算 succeeded、排除内部账号。
--   period_total 行：支付用户数为期间去重人数，其余为期间合计。
-- evidence（2026-12-01 生产实跑 20261030~31，与样本逐项一致）: L5_evals/evidence/section15_payment_daily_k113_result.json

-- 1. 每天的支付
WITH pay AS (
    SELECT TO_CHAR(pay_date,'yyyymmdd') AS stat_date,
           SUM(CAST(amount_received_usd AS DOUBLE)) AS pay_gmv_usd,
           COUNT(DISTINCT payment_id) AS pay_orders,
           COUNT(DISTINCT user_id) AS pay_users
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_order = 1
    GROUP BY TO_CHAR(pay_date,'yyyymmdd')
),
-- 2. 期间去重支付用户
pay_period AS (
    SELECT COUNT(DISTINCT user_id) AS pay_users
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_order = 1
),
-- 3. 每天实际完成的退款
refund AS (
    SELECT TO_CHAR(event_date,'yyyymmdd') AS stat_date,
           SUM(amount_delta_usd) AS refund_usd
    FROM mc_prd.dwd_pollo_finance_refund_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND `status` = 'succeeded'
      AND amount_delta_original <> 0
      AND COALESCE(amount_refunded_cum_original,0) <= COALESCE(amount_total_original,0)
      AND NULLIF(TRIM(related_transaction_id),'') IS NOT NULL
      AND COALESCE(is_internal_account,0) = 0
    GROUP BY TO_CHAR(event_date,'yyyymmdd')
),
-- 4. 支付与退款按天合并（某天没有退款即退款为 0）
daily AS (
    SELECT p.stat_date, p.pay_gmv_usd, p.pay_orders, p.pay_users,
           COALESCE(r.refund_usd, 0) AS refund_usd
    FROM pay p
    LEFT JOIN refund r ON p.stat_date = r.stat_date
)
SELECT 'daily' AS row_type, stat_date AS period_start, stat_date AS period_end,
       pay_gmv_usd, pay_orders, pay_users, refund_usd,
       refund_usd / NULLIF(pay_gmv_usd, 0) AS refund_rate,
       pay_gmv_usd - refund_usd AS net_gmv_usd
FROM daily
UNION ALL
SELECT /*+ MAPJOIN(u) */ 'period_total', MIN(d.stat_date), MAX(d.stat_date),
       SUM(d.pay_gmv_usd), SUM(d.pay_orders), MAX(u.pay_users), SUM(d.refund_usd),
       SUM(d.refund_usd) / NULLIF(SUM(d.pay_gmv_usd), 0),
       SUM(d.pay_gmv_usd) - SUM(d.refund_usd)
FROM daily d CROSS JOIN pay_period u
ORDER BY row_type, period_start;
