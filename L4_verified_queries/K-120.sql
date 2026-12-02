-- K-120 按支付日追踪退款（分析用）：某天 / 某批订单到取数日为止被退了多少（Web / App / 总体）
-- status: pilot（DS 2026-12-02 评审通过）; owner: 数据组; created: 2026-12-02
-- metrics: M-PAY-025 按支付日追踪的退款金额、M-PAY-026 按支付日的订单退款率、M-PAY-027 按支付日实收GMV；M-PAY-001 支付GMV 作分母
-- table: T-001 订单明细表 dwd_pollo_transaction_order_detail_view（按支付日）
-- parameters: ${start_date}, ${end_date}，支付日 yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：
--   分析用，不用于日常报表；日常的“当日退款、当天实收GMV”按退款完成日，用支付日报（K-113）。
--   退款回写到原订单的支付日，是“到取数当天为止”的累计，之后还会变（数会随新退款上升），交付写明取数日期。
--   有效订单、含 API；实收 = 实付 − 累计退款，不扣税款、服务费。
--   端（G-20）：支付端 pay_platform，WEB 为 Web，IOS / ANDROID 为 App，其余为未知。
-- evidence: L5_evals/evidence/section15_payment_gap_templates_result.json（2026-12-02 生产实跑）

-- 1. 有效订单（按支付日、支付端）
WITH pay AS (
    SELECT TO_CHAR(pay_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(pay_platform) = 'WEB' THEN 'Web'
                WHEN UPPER(pay_platform) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(amount_received_usd AS DOUBLE) AS amount_usd,
           CAST(refund_usd_amount AS DOUBLE) AS refund_usd,
           CAST(revenue_usd_amount AS DOUBLE) AS revenue_usd
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_order = 1
)
-- 2. 按天、期间汇总：各端一行，总体一行
SELECT IF(GROUPING(stat_date) = 0, 'daily', 'period_total') AS row_type,
       MIN(stat_date) AS period_start, MAX(stat_date) AS period_end,
       COALESCE(end_type, '总体') AS end_type,
       SUM(amount_usd) AS pay_gmv_usd,
       SUM(refund_usd) AS paydate_refund_usd,
       SUM(refund_usd) / NULLIF(SUM(amount_usd), 0) AS paydate_refund_rate,
       SUM(revenue_usd) AS paydate_net_gmv_usd
FROM pay
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
ORDER BY row_type, period_start, end_type;
