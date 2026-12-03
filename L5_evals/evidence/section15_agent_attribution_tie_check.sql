-- ===== 最后一次提交那一刻的构成 =====
-- 2026-11 主动付费订单：付款前最后一次提交那一刻有几条提交、几条连到 Agent 曝光、几条没有会话 ID
WITH
-- 1. 订单（订单来源证据，主动付费、实付 > 0）
o AS (
    SELECT payment_id, user_id, pay_time, p_date, IF(pay_platform = 'WEB', 1, 0) AS is_web, is_agent_attributed
    FROM mc_prd.dwd_pollo_transaction_order_source_dip
    WHERE p_date BETWEEN '20261101' AND '20261130'
),
-- 2. 当天提交（sub_submit / refresh_billing_click）
sub AS (
    SELECT DISTINCT p_date, uid, IF(platform_type = 'WEB', 1, 0) AS is_web, event_time AS submit_time, sub_start_id
    FROM mc_prd.dwd_pollo_behavior_paywall_event_dip
    WHERE p_date BETWEEN '20261101' AND '20261130' AND event_date = p_date
      AND event_step IN ('SUBMIT','BILLING') AND uid IS NOT NULL
),
-- 3. 当天 Agent 曝光（同一会话取最早一次）
exp AS (
    SELECT p_date, uid, IF(platform_type = 'WEB', 1, 0) AS is_web, sub_start_id, MIN(event_time) AS expose_time
    FROM mc_prd.dwd_pollo_behavior_paywall_event_dip
    WHERE p_date BETWEEN '20261101' AND '20261130' AND event_date = p_date
      AND is_agent_expose = 1 AND uid IS NOT NULL AND sub_start_id IS NOT NULL
    GROUP BY p_date, uid, IF(platform_type = 'WEB', 1, 0), sub_start_id
),
-- 4. 每笔订单付款前的提交，标出最近一次提交时刻
ps AS (
    SELECT o.payment_id, o.p_date, o.user_id, o.is_web, o.is_agent_attributed, s.submit_time, s.sub_start_id,
           MAX(s.submit_time) OVER (PARTITION BY o.payment_id) AS last_submit_time
    FROM o
    JOIN sub s ON s.p_date = o.p_date AND s.uid = o.user_id AND s.is_web = o.is_web
    WHERE s.submit_time <= o.pay_time
),
-- 5. 最近一次提交那一刻的构成
last_moment AS (
    SELECT p.payment_id, p.is_web, MAX(p.is_agent_attributed) AS is_agent_attributed,
           COUNT(*) AS n_submit,
           SUM(IF(e.expose_time IS NOT NULL AND e.expose_time <= p.submit_time, 1, 0)) AS n_agent,
           SUM(IF(p.sub_start_id IS NULL, 1, 0)) AS n_no_id
    FROM ps p
    LEFT JOIN exp e ON e.p_date = p.p_date AND e.uid = p.user_id AND e.is_web = p.is_web AND e.sub_start_id = p.sub_start_id
    WHERE p.submit_time = p.last_submit_time
    GROUP BY p.payment_id, p.is_web
)
SELECT IF(is_web = 1, 'Web', 'App') AS end_type,
       CASE WHEN n_submit = 1 AND n_agent = 1 THEN '1 条提交，来自 Agent（归因）'
            WHEN n_submit = 1 AND n_no_id = 1 THEN '1 条提交，没有会话 ID（账单页点击）'
            WHEN n_submit = 1 THEN '1 条提交，来自非 Agent 付费墙'
            WHEN n_agent = n_submit THEN '同一时刻多条，全部来自 Agent（归因）'
            WHEN n_agent > 0 THEN '同一时刻多条，Agent 与非 Agent 混合（不归因）'
            ELSE '同一时刻多条，都不来自 Agent' END AS last_moment_type,
       COUNT(*) AS orders,
       SUM(is_agent_attributed) AS attributed_orders
FROM last_moment
GROUP BY IF(is_web = 1, 'Web', 'App'),
         CASE WHEN n_submit = 1 AND n_agent = 1 THEN '1 条提交，来自 Agent（归因）'
              WHEN n_submit = 1 AND n_no_id = 1 THEN '1 条提交，没有会话 ID（账单页点击）'
              WHEN n_submit = 1 THEN '1 条提交，来自非 Agent 付费墙'
              WHEN n_agent = n_submit THEN '同一时刻多条，全部来自 Agent（归因）'
              WHEN n_agent > 0 THEN '同一时刻多条，Agent 与非 Agent 混合（不归因）'
              ELSE '同一时刻多条，都不来自 Agent' END
ORDER BY end_type, orders DESC;

-- ===== 账单页点击订单的 Agent 来源 =====
-- 2026-11 主动付费订单：付款前最后一次提交那一刻有几条提交、几条连到 Agent 曝光、几条没有会话 ID
WITH
-- 1. 订单（订单来源证据，主动付费、实付 > 0）
o AS (
    SELECT payment_id, user_id, pay_time, p_date, IF(pay_platform = 'WEB', 1, 0) AS is_web, is_agent_attributed
    FROM mc_prd.dwd_pollo_transaction_order_source_dip
    WHERE p_date BETWEEN '20261101' AND '20261130'
),
-- 2. 当天提交（sub_submit / refresh_billing_click）
sub AS (
    SELECT DISTINCT p_date, uid, IF(platform_type = 'WEB', 1, 0) AS is_web, event_time AS submit_time, sub_start_id
    FROM mc_prd.dwd_pollo_behavior_paywall_event_dip
    WHERE p_date BETWEEN '20261101' AND '20261130' AND event_date = p_date
      AND event_step IN ('SUBMIT','BILLING') AND uid IS NOT NULL
),
-- 3. 当天 Agent 曝光（同一会话取最早一次）
exp AS (
    SELECT p_date, uid, IF(platform_type = 'WEB', 1, 0) AS is_web, sub_start_id, MIN(event_time) AS expose_time
    FROM mc_prd.dwd_pollo_behavior_paywall_event_dip
    WHERE p_date BETWEEN '20261101' AND '20261130' AND event_date = p_date
      AND is_agent_expose = 1 AND uid IS NOT NULL AND sub_start_id IS NOT NULL
    GROUP BY p_date, uid, IF(platform_type = 'WEB', 1, 0), sub_start_id
),
-- 4. 每笔订单付款前的提交，标出最近一次提交时刻
ps AS (
    SELECT o.payment_id, o.p_date, o.user_id, o.is_web, o.is_agent_attributed, s.submit_time, s.sub_start_id,
           MAX(s.submit_time) OVER (PARTITION BY o.payment_id) AS last_submit_time
    FROM o
    JOIN sub s ON s.p_date = o.p_date AND s.uid = o.user_id AND s.is_web = o.is_web
    WHERE s.submit_time <= o.pay_time
),
-- 5. 最近一次提交是账单页点击（没有会话 ID）的 Web 订单
billing_last AS (
    SELECT DISTINCT p.payment_id, p.p_date, p.user_id, p.last_submit_time
    FROM ps p
    WHERE p.is_web = 1 AND p.submit_time = p.last_submit_time AND p.sub_start_id IS NULL
),
-- 6. 当天、点击之前从 Agent 页进入账单页 / 定价页的浏览（Agent 曝光里的 PAGE 部分，没有会话 ID）
agent_page AS (
    SELECT p_date, uid, MIN(event_time) AS first_time, MAX(event_time) AS last_time
    FROM mc_prd.dwd_pollo_behavior_paywall_event_dip
    WHERE p_date BETWEEN '20261101' AND '20261130' AND event_date = p_date
      AND platform_type = 'WEB' AND event_step = 'PAGE' AND is_agent_expose = 1 AND uid IS NOT NULL
    GROUP BY p_date, uid
),
-- 7. 当天、点击之前的 Agent 弹窗曝光（sub_start，有会话 ID）
agent_popup AS (
    SELECT p_date, uid, MIN(expose_time) AS first_time FROM exp WHERE is_web = 1 GROUP BY p_date, uid
)
SELECT COUNT(*) AS billing_last_orders,
       COUNT(IF(ap.first_time <= b.last_submit_time, 1, NULL)) AS with_agent_billing_page_before,
       COUNT(IF(pp.first_time <= b.last_submit_time, 1, NULL)) AS with_agent_popup_before,
       COUNT(IF(ap.first_time <= b.last_submit_time OR pp.first_time <= b.last_submit_time, 1, NULL)) AS with_any_agent_before
FROM billing_last b
LEFT JOIN agent_page ap ON ap.p_date = b.p_date AND ap.uid = b.user_id
LEFT JOIN agent_popup pp ON pp.p_date = b.p_date AND pp.uid = b.user_id;
