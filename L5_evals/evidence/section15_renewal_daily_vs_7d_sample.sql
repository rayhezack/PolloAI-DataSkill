-- 当天口径 vs 7日口径 续订/续费对照（DS 2026-12-01 要求）
-- 当天：分子订单表按支付日（四类续订 / 仅RENEW），分母续费表当天到期用户与到期应续金额
SELECT TO_CHAR(pay_date,'yyyymmdd') AS d, SUM(CAST(amount_received_usd AS DOUBLE)) AS renew_amt_all,
       SUM(CASE WHEN UPPER(pay_type)='RENEW' THEN CAST(amount_received_usd AS DOUBLE) END) AS renew_amt_auto
FROM mc_prd.dwd_pollo_transaction_order_detail_view
WHERE p_date BETWEEN '20261030' AND '20261031' AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '20261030' AND '20261031'
  AND is_valid_order=1 AND UPPER(pay_type) IN ('RENEW','CYCLE_RESET','UPGRADE','DOWNGRADE')
GROUP BY TO_CHAR(pay_date,'yyyymmdd');
-- 7日：续费表到期cohort，五维ALL，is_7d_closed=1
SELECT p_date AS d, MAX(is_7d_closed) AS closed, SUM(expire_user_cnt) AS expire_users, SUM(expire_amount_usd) AS expire_amt,
       SUM(price_fallback_sub_cnt) AS fallback_subs, SUM(expire_sub_cnt) AS expire_subs,
       SUM(renew_7d_user_cnt) AS r7_users, SUM(renew_7d_auto_user_cnt) AS r7_auto_users,
       SUM(renew_7d_amount_usd) AS r7_amt, SUM(renew_7d_auto_amount_usd) AS r7_auto_amt,
       SUM(renew_same_day_user_cnt) AS sd_users, SUM(renew_same_day_amount_usd) AS sd_amt
FROM mc_prd.ads_pollo_transaction_renewal_cohort_daily_dip
WHERE p_date BETWEEN '20261030' AND '20261031' AND TO_CHAR(stat_date,'yyyymmdd')=p_date
  AND platform_type='ALL' AND plan_cycle='ALL' AND plan_tier='ALL' AND renew_stage='ALL' AND borderline_tag='ALL'
GROUP BY p_date ORDER BY p_date;
