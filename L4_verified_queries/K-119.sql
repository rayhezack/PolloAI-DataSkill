-- K-119 付费墙漏斗日报：付费墙登录DAU、曝光率、付费墙提交率、提交支付率（Web / App / 总体）
-- status: pending_review; owner: 数据组; created: 2026-12-02
-- metrics: M-PAY-012 付费墙登录DAU、M-PAY-013 付费墙曝光率、M-PAY-014 付费墙提交率、M-PAY-015 提交支付率
-- table: T-002 付费墙日表 ads_pollo_transaction_paywall_user_daily_dip（一行 = 用户 × 日 × 端）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：
--   付费墙日表只用于支付链路，不用来区分新老。支付只含主动支付，不含自动续费；金额不能当支付GMV用（P-19）。
--   付费墙登录DAU = is_active = 1 的用户（P-24）；曝光率 = 活跃用户中看到过付费墙、定价页或账单页的比例；
--   付费墙提交率 = 提交 ÷ 曝光；提交支付率 = 主动支付 ÷ 提交（转化写明环节，G-18）。
--   端（G-20）：platform_type，WEB 为 Web，IOS / ANDROID 为 App；分端按“用户 × 日 × 端”计，
--     总体按“用户 × 日”去重（同一人同日在两端，各项取任一端为 1）。
--   多天合计是人日，不是期间去重人数。
-- evidence: L5_evals/evidence/section15_payment_gap_templates_result.json（2026-12-02 生产实跑）

-- 1. 用户 × 日 × 端（iOS、Android 合并为 App）
WITH user_end AS (
    SELECT TO_CHAR(stat_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           user_id,
           MAX(is_active) AS is_active,
           MAX(is_paywall_expose) AS is_expose,
           MAX(is_paywall_submit) AS is_submit,
           MAX(is_pay) AS is_pay
    FROM mc_prd.ads_pollo_transaction_paywall_user_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
    GROUP BY TO_CHAR(stat_date,'yyyymmdd'),
             CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                  WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                  ELSE '未知' END,
             user_id
),
-- 2. 用户 × 日（总体：跨端去重）
user_all AS (
    SELECT stat_date, '总体' AS end_type, user_id,
           MAX(is_active) AS is_active, MAX(is_expose) AS is_expose,
           MAX(is_submit) AS is_submit, MAX(is_pay) AS is_pay
    FROM user_end
    GROUP BY stat_date, user_id
),
funnel AS (
    SELECT stat_date, end_type,
           SUM(is_active) AS paywall_active_uv,
           SUM(IF(is_active = 1, is_expose, 0)) AS active_expose_uv,
           SUM(is_expose) AS expose_uv,
           SUM(is_submit) AS submit_uv,
           SUM(is_pay) AS pay_uv
    FROM (SELECT * FROM user_end UNION ALL SELECT * FROM user_all) u
    GROUP BY stat_date, end_type
)
SELECT stat_date, end_type,
       paywall_active_uv, active_expose_uv, expose_uv, submit_uv, pay_uv,
       active_expose_uv / NULLIF(paywall_active_uv, 0) AS paywall_expose_rate,
       submit_uv / NULLIF(expose_uv, 0)                AS paywall_submit_rate,
       pay_uv / NULLIF(submit_uv, 0)                   AS submit_pay_rate
FROM funnel
ORDER BY stat_date, end_type;
