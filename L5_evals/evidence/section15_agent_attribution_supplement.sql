-- 账单页点击补充归因（DS 2026-12-03）：Web 订单付款前最后一次提交是账单页点击（无会话 ID），
-- 且点击前当天最近一次付费墙曝光（弹窗或进入账单页 / 定价页）是 Agent 的，归给 Agent
WITH
o AS (
    SELECT payment_id, user_id, pay_time, p_date, is_agent_attributed
    FROM mc_prd.dwd_pollo_transaction_order_source_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}' AND pay_platform = 'WEB'
),
sub AS (
    SELECT DISTINCT p_date, uid, event_time AS submit_time, sub_start_id
    FROM mc_prd.dwd_pollo_behavior_paywall_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}' AND event_date = p_date
      AND platform_type = 'WEB' AND event_step IN ('SUBMIT','BILLING') AND uid IS NOT NULL
),
ps AS (
    SELECT o.payment_id, o.p_date, o.user_id, o.is_agent_attributed, s.submit_time, s.sub_start_id,
           MAX(s.submit_time) OVER (PARTITION BY o.payment_id) AS last_submit_time
    FROM o JOIN sub s ON s.p_date = o.p_date AND s.uid = o.user_id
    WHERE s.submit_time <= o.pay_time
),
billing_last AS (
    SELECT payment_id, p_date, user_id, MAX(last_submit_time) AS click_time
    FROM ps
    WHERE submit_time = last_submit_time
    GROUP BY payment_id, p_date, user_id
    HAVING COUNT(*) = SUM(IF(sub_start_id IS NULL, 1, 0))
),
expose AS (
    SELECT p_date, uid, event_time, event_record_id, is_agent_expose
    FROM mc_prd.dwd_pollo_behavior_paywall_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}' AND event_date = p_date
      AND platform_type = 'WEB' AND event_step IN ('EXPOSE','PAGE') AND uid IS NOT NULL
),
latest AS (
    SELECT b.payment_id, b.p_date,
           MAX_BY(e.is_agent_expose, CONCAT(TO_CHAR(e.event_time,'yyyymmddhh24missff3'), e.event_record_id)) AS latest_is_agent
    FROM billing_last b
    JOIN expose e ON e.p_date = b.p_date AND e.uid = b.user_id AND e.event_time <= b.click_time
    GROUP BY b.payment_id, b.p_date
)
SELECT o.p_date,
       COUNT(IF(o.is_agent_attributed = 1, 1, NULL)) AS attributed_orders,
       COUNT(IF(b.payment_id IS NOT NULL, 1, NULL)) AS billing_last_orders,
       COUNT(IF(l.latest_is_agent = 1, 1, NULL)) AS supplement_orders,
       SUM(IF(l.latest_is_agent = 1, od.amount_received_usd, 0)) AS supplement_gmv,
       SUM(IF(o.is_agent_attributed = 1, od.amount_received_usd, 0)) AS attributed_gmv
FROM o
JOIN mc_prd.dwd_pollo_transaction_order_dip od ON od.payment_id = o.payment_id AND od.p_date = o.p_date
LEFT JOIN billing_last b ON b.payment_id = o.payment_id
LEFT JOIN latest l ON l.payment_id = o.payment_id
GROUP BY o.p_date
ORDER BY o.p_date;
