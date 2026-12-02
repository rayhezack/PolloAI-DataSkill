-- K-118 分交易类型日报：各交易类型的支付GMV、订单、用户（Web / App / 总体），含首订、积分包、套餐升级、当日续费（按付款日）
-- status: pilot（DS 2026-12-02 评审通过）; owner: 数据组; created: 2026-12-02
-- metrics: M-PAY-010 首订用户数、M-PAY-011 首订GMV、M-PAY-036 首订订单量（NEW_SUB）；
--          M-PAY-037 积分包GMV、M-PAY-038 积分包支付订单量（ADDON）；M-PAY-039 套餐升级GMV、M-PAY-040 套餐升级支付订单量（UPGRADE）；
--          M-PAY-028 当日续费金额、M-PAY-029 当日续订用户数、M-PAY-030 当日续订订单量（RENEW，按付款日）
-- table: T-001 订单明细表 dwd_pollo_transaction_order_detail_view（按支付日）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：
--   有效订单；金额为实付（含税款、服务费），不扣退款。交易类型按 UPPER(pay_type) 逐类输出（D-002）：
--   NEW_SUB 首订（重新订阅 RESUBSCRIBE 不算首订）、ADDON 积分包、UPGRADE 套餐升级、RENEW 自动续费，其余类型照常列出。
--   当日续费金额 / 用户 / 订单 = 当天付款日的全部 RENEW，不限到期日（不是续费表的到期批次口径）。
--   已知：2026-10 有 59 单 iOS 首次订阅被数仓记成 UPGRADE（DW-09），修正前首订略少、升级略多。
--   端（G-20）：支付端 pay_platform，WEB 为 Web，IOS / ANDROID 为 App，其余为未知；用户数总体跨端去重。
--   period_total 行：用户数为期间去重人数，其余为期间合计。
-- evidence: L5_evals/evidence/section15_payment_gap_templates_result.json（2026-12-02 生产实跑）

-- 1. 有效订单（按支付日、支付端、交易类型）
WITH pay AS (
    SELECT TO_CHAR(pay_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(pay_platform) = 'WEB' THEN 'Web'
                WHEN UPPER(pay_platform) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           UPPER(pay_type) AS pay_type,
           payment_id, user_id, CAST(amount_received_usd AS DOUBLE) AS amount_usd
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_order = 1
)
-- 2. 按天、期间汇总：各端一行，总体一行
SELECT IF(GROUPING(stat_date) = 0, 'daily', 'period_total') AS row_type,
       MIN(stat_date) AS period_start, MAX(stat_date) AS period_end,
       COALESCE(end_type, '总体') AS end_type,
       pay_type,
       SUM(amount_usd) AS gmv_usd,
       COUNT(DISTINCT payment_id) AS orders,
       COUNT(DISTINCT user_id) AS users
FROM pay
GROUP BY stat_date, end_type, pay_type
GROUPING SETS ((stat_date, end_type, pay_type), (stat_date, pay_type), (end_type, pay_type), (pay_type))
ORDER BY row_type, period_start, pay_type, end_type;
