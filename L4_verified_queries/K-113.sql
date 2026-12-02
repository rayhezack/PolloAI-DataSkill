-- K-113 支付日报（当天口径）：支付GMV、订单、用户、当日退款、当日退款率、当天实收GMV（Web / App / 总体）
-- status: pilot（DS 2026-12-02 评审：同意分端改写，生产重跑总体与指标卡一致）; owner: 数据组; created: 2026-12-01; rewritten: 2026-12-02（DS：所有指标分端）
-- metrics: M-PAY-001 支付GMV、M-PAY-005 支付订单数、M-PAY-006 支付用户数、
--          M-PAY-003 当日退款金额、M-PAY-004 当日退款率、M-PAY-002 当天实收GMV
-- tables: T-001 订单明细表（按支付日）、T-013 财务退款流水表（按退款完成日）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：退款按退款完成日计，不回写原支付日；当天实收GMV = 当日支付GMV − 当日退款金额。
--   有效订单、含 API；退款只算 succeeded、排除内部账号。
--   period_total 行：支付用户数为期间去重人数，其余为期间合计。
--   端（G-20）：支付端 pay_platform，WEB 为 Web，IOS / ANDROID 为 App，其余为未知；支付用户总体跨端去重。
--     退款关联原订单（related_transaction_id = transaction_id）取支付端；原订单可能很早，订单表取 end_date 及之前全部分区；
--     关联不上的退款记“未匹配”（2026-10 实测 2,190 次只有 1 次），只计入总体。iOS / Android 明细用分端支付日报（K-116）。
-- evidence（2026-12-02 分端版生产实跑 20261030~31，总体与 12-01 版逐项一致）: L5_evals/evidence/section15_payment_daily_k113_result.json

-- 1. 有效订单（按支付日、支付端）
WITH pay AS (
    SELECT TO_CHAR(pay_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(pay_platform) = 'WEB' THEN 'Web'
                WHEN UPPER(pay_platform) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           payment_id, user_id, CAST(amount_received_usd AS DOUBLE) AS amount_usd
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_order = 1
),
-- 2. 当天完成的退款（按退款完成日）
refund AS (
    SELECT TO_CHAR(event_date,'yyyymmdd') AS stat_date, related_transaction_id, amount_delta_usd
    FROM mc_prd.dwd_pollo_finance_refund_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND `status` = 'succeeded'
      AND amount_delta_original <> 0
      AND COALESCE(amount_refunded_cum_original,0) <= COALESCE(amount_total_original,0)
      AND NULLIF(TRIM(related_transaction_id),'') IS NOT NULL
      AND COALESCE(is_internal_account,0) = 0
),
-- 3. 原订单的支付端（一个交易号对应一张订单）
order_end AS (
    SELECT transaction_id,
           MAX(CASE WHEN UPPER(pay_platform) = 'WEB' THEN 'Web'
                    WHEN UPPER(pay_platform) IN ('IOS','ANDROID') THEN 'App'
                    ELSE '未知' END) AS end_type
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date <= '${end_date}'
      AND NULLIF(TRIM(transaction_id),'') IS NOT NULL
    GROUP BY transaction_id
),
refund_end AS (
    SELECT r.stat_date, COALESCE(o.end_type, '未匹配') AS end_type, r.amount_delta_usd
    FROM refund r
    LEFT JOIN order_end o ON o.transaction_id = r.related_transaction_id
),
-- 4. 按天、期间汇总：各端一行，总体一行（支付用户跨端去重）
pay_agg AS (
    SELECT IF(GROUPING(stat_date) = 0, 'daily', 'period_total') AS row_type,
           COALESCE(stat_date, 'ALL') AS stat_date,
           COALESCE(end_type, '总体') AS end_type,
           MIN(stat_date) AS period_start, MAX(stat_date) AS period_end,
           SUM(amount_usd) AS pay_gmv_usd,
           COUNT(DISTINCT payment_id) AS pay_orders,
           COUNT(DISTINCT user_id) AS pay_users
    FROM pay
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
),
refund_agg AS (
    SELECT COALESCE(stat_date, 'ALL') AS stat_date,
           COALESCE(end_type, '总体') AS end_type,
           SUM(amount_delta_usd) AS refund_usd
    FROM refund_end
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
)
SELECT p.row_type, p.period_start, p.period_end, p.end_type,
       p.pay_gmv_usd, p.pay_orders, p.pay_users,
       COALESCE(r.refund_usd, 0) AS refund_usd,
       COALESCE(r.refund_usd, 0) / NULLIF(p.pay_gmv_usd, 0) AS refund_rate,
       p.pay_gmv_usd - COALESCE(r.refund_usd, 0) AS net_gmv_usd
FROM pay_agg p
LEFT JOIN refund_agg r ON r.stat_date = p.stat_date AND r.end_type = p.end_type
ORDER BY p.row_type, p.period_start, p.end_type;
