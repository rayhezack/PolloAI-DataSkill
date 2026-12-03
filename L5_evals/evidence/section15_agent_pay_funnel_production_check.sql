-- ===== c1 =====
-- 11/30 归因订单：订单来源证据全部 vs 日报（日报剔除内部账号）
SELECT IF(UPPER(o.pay_platform) = 'WEB','WEB','APP') AS platform_group,
       COUNT(*) AS attributed_orders, SUM(o.amount_received_usd) AS attributed_gmv,
       SUM(IF(a.is_internal_account = 1 OR a.is_internal_user_da = 1, o.amount_received_usd, 0)) AS internal_gmv,
       COUNT(IF(a.is_internal_account = 1 OR a.is_internal_user_da = 1, 1, NULL)) AS internal_orders
FROM mc_prd.dwd_pollo_transaction_order_source_dip s
JOIN mc_prd.dwd_pollo_transaction_order_dip o ON o.payment_id = s.payment_id AND o.p_date = '20261130'
LEFT JOIN mc_prd.dim_pollo_user_account_dfp a ON a.user_id = o.user_id AND a.p_date = '20261130'
WHERE s.p_date = '20261130' AND s.is_agent_attributed = 1
GROUP BY IF(UPPER(o.pay_platform) = 'WEB','WEB','APP');

-- ===== c2 =====
-- 11/30 付费墙事件：各端提交是否带 sub_start_id；Agent 曝光数
SELECT platform_type, event_step,
       COUNT(*) AS events,
       COUNT(IF(sub_start_id IS NOT NULL, 1, NULL)) AS with_sub_start_id,
       COUNT(IF(is_agent_expose = 1, 1, NULL)) AS agent_expose_events
FROM mc_prd.dwd_pollo_behavior_paywall_event_dip
WHERE p_date = '20261130' AND event_date = '20261130' AND event_step IN ('EXPOSE','PAGE','SUBMIT','BILLING')
GROUP BY platform_type, event_step
ORDER BY platform_type, event_step;

-- ===== c3 =====
-- 11/30 主动付费订单：没归因给 Agent 的原因（只看当天有 Agent 曝光的用户）
WITH o AS (
    SELECT s.payment_id, s.user_id, s.pay_platform, s.pay_time, s.is_agent_attributed, s.agent_last_submit_time, s.agent_last_submit_cnt,
           od.gateway, od.amount_received_usd
    FROM mc_prd.dwd_pollo_transaction_order_source_dip s
    JOIN mc_prd.dwd_pollo_transaction_order_dip od ON od.payment_id = s.payment_id AND od.p_date = '20261130'
    WHERE s.p_date = '20261130'
),
ex AS (
    SELECT uid, MAX(IF(platform_type = 'WEB', 1, 0)) AS has_web_expose, MAX(IF(platform_type <> 'WEB', 1, 0)) AS has_app_expose, MIN(event_time) AS first_expose_time
    FROM mc_prd.dwd_pollo_behavior_paywall_event_dip
    WHERE p_date = '20261130' AND event_date = '20261130' AND is_agent_expose = 1 AND uid IS NOT NULL
    GROUP BY uid
)
SELECT IF(UPPER(o.pay_platform) = 'WEB', 'WEB', 'APP') AS platform_group,
       CASE WHEN o.is_agent_attributed = 1 THEN '已归因'
            WHEN ex.uid IS NULL THEN '当天无 Agent 曝光'
            WHEN ex.first_expose_time > o.pay_time THEN '支付后才有 Agent 曝光'
            WHEN o.agent_last_submit_time IS NULL THEN '支付端当天无提交'
            ELSE '最近一次提交不来自 Agent 曝光（或混有非 Agent / 无会话ID）' END AS reason,
       IF(UPPER(o.pay_platform) <> 'WEB' AND LOWER(o.gateway) IN ('stripe','payinsider','paypal'), 'App 商品网页支付', '常规') AS pay_way,
       COUNT(*) AS orders, SUM(o.amount_received_usd) AS gmv
FROM o
LEFT JOIN ex ON ex.uid = o.user_id
GROUP BY IF(UPPER(o.pay_platform) = 'WEB', 'WEB', 'APP'),
         CASE WHEN o.is_agent_attributed = 1 THEN '已归因'
              WHEN ex.uid IS NULL THEN '当天无 Agent 曝光'
              WHEN ex.first_expose_time > o.pay_time THEN '支付后才有 Agent 曝光'
              WHEN o.agent_last_submit_time IS NULL THEN '支付端当天无提交'
              ELSE '最近一次提交不来自 Agent 曝光（或混有非 Agent / 无会话ID）' END,
         IF(UPPER(o.pay_platform) <> 'WEB' AND LOWER(o.gateway) IN ('stripe','payinsider','paypal'), 'App 商品网页支付', '常规')
ORDER BY platform_group, orders DESC
LIMIT 50;

-- ===== c4 =====
SELECT platform_group, agent_visit_uv, agent_visit_v2_uv, agent_visit_v1_uv, active_uv, paywall_expose_uv, paywall_submit_uv, agent_pay_uv, agent_pay_order_cnt,
       agent_gmv_usd, agent_gmv_v2_usd, agent_gmv_v1_usd, agent_gmv_credit_page_usd, agent_gmv_other_page_usd, site_pay_order_cnt, site_gmv_usd, expose_visit_cover_rate
FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
WHERE p_date = '20261130' AND agent_user_type = '汇总' AND sub_status = '汇总';

