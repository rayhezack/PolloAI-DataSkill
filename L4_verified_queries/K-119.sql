-- K-119 付费墙漏斗日报：付费墙登录DAU、曝光率、付费墙提交率、提交支付率（Web / App / 总体）
-- status: pending_review; owner: 数据组; created: 2026-12-02
-- metrics: M-PAY-012 付费墙登录DAU、M-PAY-013 付费墙曝光率、M-PAY-014 付费墙提交率、M-PAY-015 提交支付率
-- table: T-002 付费墙日表 ads_pollo_transaction_paywall_user_daily_dip（一行 = 用户 × 日 × 端）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：
--   付费墙日表只用于支付链路，不用来区分新老。支付只含主动支付，不含自动续费；金额不能当支付GMV用（P-19）。
--   付费墙登录DAU = is_active = 1 的用户（P-24）；曝光率 = 活跃用户中看到过付费墙、定价页或账单页的比例；
--   付费墙提交率 = 提交 ÷ 曝光；提交支付率 = 主动支付 ÷ 提交（转化写明环节，G-18）。
--   端（G-20）：platform_type，WEB 为 Web，IOS / ANDROID 为 App；人数按用户去重，总体跨端去重（同一人同日在两端只算一次）。
--   多天合计是人日，不是期间去重人数。
-- evidence: L5_evals/evidence/section15_payment_gap_templates_result.json（2026-12-02 生产实跑）

-- 1. 付费墙日表（按端）
WITH paywall AS (
    SELECT TO_CHAR(stat_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           user_id, is_active, is_paywall_expose, is_paywall_submit, is_pay
    FROM mc_prd.ads_pollo_transaction_paywall_user_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
),
-- 2. 各步人数：各端一行，总体一行（跨端去重）
funnel AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
           COUNT(DISTINCT IF(is_active = 1, user_id, NULL)) AS paywall_active_uv,
           COUNT(DISTINCT IF(is_active = 1 AND is_paywall_expose = 1, user_id, NULL)) AS active_expose_uv,
           COUNT(DISTINCT IF(is_paywall_expose = 1, user_id, NULL)) AS expose_uv,
           COUNT(DISTINCT IF(is_paywall_submit = 1, user_id, NULL)) AS submit_uv,
           COUNT(DISTINCT IF(is_pay = 1, user_id, NULL)) AS pay_uv
    FROM paywall
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
)
SELECT stat_date, end_type,
       paywall_active_uv, active_expose_uv, expose_uv, submit_uv, pay_uv,
       active_expose_uv / NULLIF(paywall_active_uv, 0) AS paywall_expose_rate,
       submit_uv / NULLIF(expose_uv, 0)                AS paywall_submit_rate,
       pay_uv / NULLIF(submit_uv, 0)                   AS submit_pay_rate
FROM funnel
ORDER BY stat_date, end_type;
