-- K-116 分端支付日报（当天口径）：各端的支付GMV、当日退款、当日退款率、当天实收GMV
-- status: pilot（DS 2026-12-02 评审确认）; owner: 数据组; created: 2026-12-01
-- metrics: M-PAY-001 支付GMV、M-PAY-003 当日退款金额、M-PAY-004 当日退款率、M-PAY-002 当天实收GMV，按支付端拆分
-- tables: T-001 订单明细表（按支付日；退款关联原订单取端）、T-013 财务退款流水表（按退款完成日）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：报表看当天分端退款，必须关联原订单取支付端。
--   关联：退款流水 related_transaction_id = 订单 transaction_id；原订单可能很早，所以订单表取 end_date 及之前全部分区。
--   2026-10 实测 2,190 次退款匹配 2,189 次，未匹配 1 次（$111），未匹配的退款单列“未匹配”，不并入任何端。
--   端别：支付端 WEB / IOS / ANDROID / UNKNOWN；App = IOS + ANDROID，可直接相加。
--   分析某批订单的退款（按支付日追踪）不用本模板，直接用订单表的退款字段。
-- evidence: L5_evals/evidence/section15_payment_daily_by_platform_k116_result.json（2026-12-01 生产实跑 20261030~31）

-- 1. 每天每端的支付
WITH pay AS (
    SELECT TO_CHAR(pay_date,'yyyymmdd') AS stat_date,
           UPPER(pay_platform) AS pay_platform,
           SUM(CAST(amount_received_usd AS DOUBLE)) AS pay_gmv_usd
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_order = 1
    GROUP BY TO_CHAR(pay_date,'yyyymmdd'), UPPER(pay_platform)
),
-- 2. 每天实际完成的退款
refund AS (
    SELECT TO_CHAR(event_date,'yyyymmdd') AS stat_date,
           related_transaction_id,
           amount_delta_usd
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
order_platform AS (
    SELECT transaction_id, MAX(UPPER(pay_platform)) AS pay_platform
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date <= '${end_date}'
      AND NULLIF(TRIM(transaction_id),'') IS NOT NULL
    GROUP BY transaction_id
),
-- 4. 退款按原订单的端汇总
refund_by_platform AS (
    SELECT r.stat_date,
           COALESCE(o.pay_platform, '未匹配') AS pay_platform,
           SUM(r.amount_delta_usd) AS refund_usd
    FROM refund r
    LEFT JOIN order_platform o ON r.related_transaction_id = o.transaction_id
    GROUP BY r.stat_date, COALESCE(o.pay_platform, '未匹配')
),
-- 5. 支付与退款按 天 × 端 合并
daily AS (
    SELECT COALESCE(p.stat_date, r.stat_date) AS stat_date,
           COALESCE(p.pay_platform, r.pay_platform) AS pay_platform,
           COALESCE(p.pay_gmv_usd, 0) AS pay_gmv_usd,
           COALESCE(r.refund_usd, 0) AS refund_usd
    FROM pay p
    FULL OUTER JOIN refund_by_platform r
      ON p.stat_date = r.stat_date AND p.pay_platform = r.pay_platform
)
SELECT 'daily' AS row_type, stat_date AS period_start, stat_date AS period_end, pay_platform,
       pay_gmv_usd, refund_usd,
       refund_usd / NULLIF(pay_gmv_usd, 0) AS refund_rate,
       pay_gmv_usd - refund_usd AS net_gmv_usd
FROM daily
UNION ALL
SELECT 'period_total', MIN(stat_date), MAX(stat_date), pay_platform,
       SUM(pay_gmv_usd), SUM(refund_usd),
       SUM(refund_usd) / NULLIF(SUM(pay_gmv_usd), 0),
       SUM(pay_gmv_usd) - SUM(refund_usd)
FROM daily
GROUP BY pay_platform
ORDER BY row_type, period_start, pay_platform;
