-- 当日退款金额（按退款完成日 event_date）生产样本；DS 2026-12-01 确认报表默认当天口径
-- 过滤沿用经营日报 Sq_ads_pollo_business_daily_dip 的 refund_raw，另排除内部账号（财务口径）
SELECT TO_CHAR(event_date,'yyyymmdd') AS d, COUNT(*) AS n, SUM(amount_delta_usd) AS usd_all,
       SUM(CASE WHEN COALESCE(is_internal_account,0)=0 THEN amount_delta_usd END) AS usd_ext,
       SUM(CASE WHEN amount_delta_usd IS NULL THEN 1 ELSE 0 END) AS null_usd
FROM mc_prd.dwd_pollo_finance_refund_event_dip
WHERE p_date BETWEEN '20261030' AND '20261102'
  AND TO_CHAR(event_date,'yyyymmdd') BETWEEN '20261030' AND '20261031'
  AND status='succeeded' AND amount_delta_original<>0
  AND COALESCE(amount_refunded_cum_original,0)<=COALESCE(amount_total_original,0)
  AND NULLIF(TRIM(related_transaction_id),'') IS NOT NULL
GROUP BY TO_CHAR(event_date,'yyyymmdd');

-- 对照：订单表按最近退款日 last_refund_date 汇总累计退款（只能近似，部分退款多次时会错位）
SELECT TO_CHAR(last_refund_date,'yyyymmdd') AS d, COUNT(*) AS orders, SUM(CAST(refund_usd_amount AS DOUBLE)) AS refund_usd
FROM mc_prd.dwd_pollo_transaction_order_detail_view
WHERE p_date BETWEEN '20260101' AND '20261031' AND is_valid_order=1 AND refund_usd_amount>0
  AND TO_CHAR(last_refund_date,'yyyymmdd') BETWEEN '20261030' AND '20261031'
GROUP BY TO_CHAR(last_refund_date,'yyyymmdd');
