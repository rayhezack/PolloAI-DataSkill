-- 自然日续费（按支付日）分交易类型样本；DS 2026-12-01：当日续费金额/用户/订单按自然日，不限定到期日
SELECT UPPER(pay_type) AS pay_type, COUNT(DISTINCT payment_id) AS orders, COUNT(DISTINCT user_id) AS users,
       SUM(CAST(amount_received_usd AS DOUBLE)) AS gmv_usd
FROM mc_prd.dwd_pollo_transaction_order_detail_view
WHERE p_date='20261031' AND TO_CHAR(pay_date,'yyyymmdd')='20261031' AND is_valid_order=1
GROUP BY UPPER(pay_type) ORDER BY gmv_usd DESC;
