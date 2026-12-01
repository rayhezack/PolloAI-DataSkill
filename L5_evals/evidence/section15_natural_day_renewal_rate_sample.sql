-- 当日续订率（自然日）样本：分子=当天有续订订单的用户（订单表，支付日），分母=当天到期用户（续费表，到期日）
-- DS 2026-12-01：当日续订率不限定同一批到期用户；7日续订率仍按到期cohort
SELECT TO_CHAR(pay_date,'yyyymmdd') AS d, COUNT(DISTINCT user_id) AS renew_users_all_types,
       COUNT(DISTINCT CASE WHEN UPPER(pay_type)='RENEW' THEN user_id END) AS auto_renew_users
FROM mc_prd.dwd_pollo_transaction_order_detail_view
WHERE p_date BETWEEN '20261030' AND '20261031' AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '20261030' AND '20261031'
  AND is_valid_order=1 AND UPPER(pay_type) IN ('RENEW','CYCLE_RESET','UPGRADE','DOWNGRADE')
GROUP BY TO_CHAR(pay_date,'yyyymmdd');

SELECT p_date AS d, SUM(expire_user_cnt) AS expire_users
FROM mc_prd.ads_pollo_transaction_renewal_cohort_daily_dip
WHERE p_date BETWEEN '20261030' AND '20261031' AND TO_CHAR(stat_date,'yyyymmdd')=p_date
  AND platform_type='ALL' AND plan_cycle='ALL' AND plan_tier='ALL' AND renew_stage='ALL' AND borderline_tag='ALL'
GROUP BY p_date;
