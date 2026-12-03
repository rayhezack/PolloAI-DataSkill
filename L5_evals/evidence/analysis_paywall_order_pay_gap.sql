-- 付费墙日表 is_pay / gmv_usd 与订单表主动支付（剔除 RENEW、API）逐用户日对比，2026-11-16 ~ 11-29
WITH od AS (
    SELECT TO_CHAR(pay_date,'yyyymmdd') AS d, CAST(user_id AS STRING) AS user_id,
           UPPER(pay_platform) AS pay_platform, UPPER(pay_type) AS pay_type,
           SUM(CAST(amount_received_usd AS DOUBLE)) AS amt
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '20261116' AND '20261129' AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '20261116' AND '20261129'
      AND is_valid_order = 1 AND UPPER(pay_type) NOT IN ('RENEW','API')
    GROUP BY TO_CHAR(pay_date,'yyyymmdd'), CAST(user_id AS STRING), UPPER(pay_platform), UPPER(pay_type)
),
od_user AS (
    SELECT d, user_id, SUM(amt) AS amt, MAX(pay_platform) AS pay_platform,
           CONCAT_WS(',', COLLECT_SET(pay_type)) AS pay_types
    FROM od GROUP BY d, user_id
),
pw_user AS (
    SELECT p_date AS d, CAST(user_id AS STRING) AS user_id, MAX(is_pay) AS is_pay, SUM(gmv_usd) AS gmv,
           MAX(is_active) AS is_active
    FROM mc_prd.ads_pollo_transaction_paywall_user_daily_dip
    WHERE p_date BETWEEN '20261116' AND '20261129' AND TO_CHAR(stat_date,'yyyymmdd') = p_date
    GROUP BY p_date, CAST(user_id AS STRING)
)
SELECT CASE WHEN o.user_id IS NULL THEN '仅付费墙日表有支付'
            WHEN p.user_id IS NULL THEN '订单有、付费墙日表无此用户日'
            WHEN COALESCE(p.is_pay,0) = 0 THEN '订单有、付费墙日表 is_pay=0'
            WHEN ABS(o.amt - p.gmv) > 0.01 THEN '两边都有、金额不等'
            ELSE '一致' END AS gap_type,
       COALESCE(o.pay_types, '—') AS pay_types,
       COALESCE(o.pay_platform, '—') AS pay_platform,
       COUNT(1) AS user_days,
       SUM(COALESCE(o.amt,0)) AS order_amt, SUM(COALESCE(p.gmv,0)) AS paywall_amt
FROM od_user o
FULL OUTER JOIN (SELECT * FROM pw_user WHERE is_pay = 1 OR gmv > 0) p ON o.d = p.d AND o.user_id = p.user_id
LEFT JOIN pw_user pa ON o.d = pa.d AND o.user_id = pa.user_id
GROUP BY CASE WHEN o.user_id IS NULL THEN '仅付费墙日表有支付'
              WHEN p.user_id IS NULL THEN '订单有、付费墙日表无此用户日'
              WHEN COALESCE(p.is_pay,0) = 0 THEN '订单有、付费墙日表 is_pay=0'
              WHEN ABS(o.amt - p.gmv) > 0.01 THEN '两边都有、金额不等'
              ELSE '一致' END,
         COALESCE(o.pay_types, '—'), COALESCE(o.pay_platform, '—')
