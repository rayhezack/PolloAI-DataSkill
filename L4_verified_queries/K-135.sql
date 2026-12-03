-- K-135 Agent 支付归因（含账单页点击补充）：归因订单、归因 GMV、支付用户及支付侧比率（Web / App / 总体，逐日）
-- status: pilot（DS 与同事 2026-12-03 评审通过）; owner: 数据组; created: 2026-12-03
-- metrics: M-AGT-010 Agent 归因 GMV、M-AGT-014 Agent 归因订单数、M-AGT-013 Agent 支付用户数、
--          M-AGT-016 Agent 提交支付率、M-AGT-027 Agent 曝光支付率、M-AGT-017 Agent ARPPU、M-AGT-018 Agent 收入占比
-- tables: 订单来源证据 dwd_pollo_transaction_order_source_dip、订单事实 dwd_pollo_transaction_order_dip、
--         付费墙事件事实 dwd_pollo_behavior_paywall_event_dip、账号维 dim_pollo_user_account_dfp、Agent 支付漏斗日报（曝光、提交、全站 GMV）
-- parameters: ${start_date}, ${end_date}，支付日 yyyymmdd 闭区间（UTC+8）
-- 归因规则（DS 2026-12-03）：
--   1. 数仓已归因：付款前、同一天同一端最后一次提交订阅，按付费墙会话 ID 连到 Agent 付费墙曝光（订单来源证据 is_agent_attributed = 1）。
--   2. 账单页点击补充（数仓未实现，DW-36）：Web 订单付款前最后一次提交是账单页“刷新账单”点击（refresh_billing_click，没有会话 ID），
--      且点击前当天最近一次付费墙曝光（弹窗 sub_start，或进入账单页 / 定价页）是 Agent 的，也归给 Agent。
--   订单范围：主动付费、实付大于 0（订单来源证据收录范围）；金额为实收美元，不扣退款；剔除内部账号（任一规则命中）。
--   端（G-20）：支付端 pay_platform，WEB 为 Web，IOS / ANDROID 为 App，其余为未知；支付用户总体跨端去重。
--   比率的曝光、提交用户和全站 GMV 取 Agent 支付漏斗日报（端组 APP 含未知端，DW-10）。多天看时先合计再相除。
-- evidence: L5_evals/evidence/section15_agent_attribution_k135_result.json（2026-12-03 生产实跑）
WITH
-- 1. 主动付费订单（订单来源证据），带金额与支付端
pay_order AS (
    SELECT s.payment_id, s.p_date AS stat_date, s.user_id, s.pay_time, s.is_agent_attributed,
           UPPER(s.pay_platform) AS pay_platform,
           o.amount_received_usd
    FROM mc_prd.dwd_pollo_transaction_order_source_dip s
    JOIN mc_prd.dwd_pollo_transaction_order_dip o
      ON o.payment_id = s.payment_id AND o.p_date = s.p_date
    WHERE s.p_date BETWEEN '${start_date}' AND '${end_date}'
),
-- 2. Web 订单付款前、当天的提交，取最后一次
web_submit AS (
    SELECT p.payment_id, p.stat_date, p.user_id, e.event_time AS submit_time, e.sub_start_id,
           MAX(e.event_time) OVER (PARTITION BY p.payment_id) AS last_submit_time
    FROM pay_order p
    JOIN mc_prd.dwd_pollo_behavior_paywall_event_dip e
      ON e.p_date = p.stat_date AND e.uid = p.user_id
    WHERE p.pay_platform = 'WEB'
      AND p.is_agent_attributed = 0
      AND e.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND e.event_date = e.p_date
      AND e.platform_type = 'WEB'
      AND e.event_step IN ('SUBMIT', 'BILLING')
      AND e.event_time <= p.pay_time
),
-- 3. 最后一次提交是账单页点击（没有会话 ID）的订单
billing_last AS (
    SELECT payment_id, stat_date, user_id, MAX(last_submit_time) AS click_time
    FROM web_submit
    WHERE submit_time = last_submit_time
    GROUP BY payment_id, stat_date, user_id
    HAVING COUNT(*) = SUM(IF(sub_start_id IS NULL, 1, 0))
),
-- 4. 点击前当天最近一次付费墙曝光（弹窗或账单页 / 定价页）是否 Agent
billing_agent AS (
    SELECT b.payment_id,
           MAX_BY(e.is_agent_expose, CONCAT(TO_CHAR(e.event_time, 'yyyymmddhh24missff3'), e.event_record_id)) AS latest_is_agent
    FROM billing_last b
    JOIN mc_prd.dwd_pollo_behavior_paywall_event_dip e
      ON e.p_date = b.stat_date AND e.uid = b.user_id
    WHERE e.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND e.event_date = e.p_date
      AND e.platform_type = 'WEB'
      AND e.event_step IN ('EXPOSE', 'PAGE')
      AND e.event_time <= b.click_time
    GROUP BY b.payment_id
),
-- 5. Agent 归因订单 = 数仓已归因 + 账单页点击补充，剔除内部账号
agent_order AS (
    SELECT p.stat_date,
           CASE WHEN p.pay_platform = 'WEB' THEN 'Web'
                WHEN p.pay_platform IN ('IOS', 'ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           p.payment_id, p.user_id, p.amount_received_usd
    FROM pay_order p
    LEFT JOIN billing_agent b ON b.payment_id = p.payment_id
    LEFT ANTI JOIN (
        SELECT user_id FROM mc_prd.dim_pollo_user_account_dfp
        WHERE p_date = '${end_date}' AND (is_internal_account = 1 OR is_internal_user_da = 1)
    ) i ON i.user_id = p.user_id
    WHERE p.is_agent_attributed = 1 OR b.latest_is_agent = 1
),
agent_pay AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
           COUNT(DISTINCT payment_id) AS agent_pay_order_cnt,
           SUM(amount_received_usd) AS agent_gmv_usd,
           COUNT(DISTINCT user_id) AS agent_pay_uv
    FROM agent_order
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
),
-- 6. 曝光、提交用户与全站 GMV（Agent 支付漏斗日报，三个维度钉住“汇总”）
funnel AS (
    SELECT p_date AS stat_date,
           CASE platform_group WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' ELSE '总体' END AS end_type,
           paywall_expose_uv, paywall_submit_uv, site_gmv_usd
    FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND agent_user_type = '汇总' AND sub_status = '汇总'
)
-- 7. 同日同端合并与相除
SELECT f.stat_date, f.end_type,
       COALESCE(a.agent_pay_order_cnt, 0) AS agent_pay_order_cnt,
       COALESCE(a.agent_gmv_usd, 0) AS agent_gmv_usd,
       COALESCE(a.agent_pay_uv, 0) AS agent_pay_uv,
       f.paywall_expose_uv, f.paywall_submit_uv, f.site_gmv_usd,
       COALESCE(a.agent_pay_uv, 0) / NULLIF(f.paywall_submit_uv, 0) AS submit_to_pay_rate,
       COALESCE(a.agent_pay_uv, 0) / NULLIF(f.paywall_expose_uv, 0) AS pay_conv_rate,
       a.agent_gmv_usd / NULLIF(a.agent_pay_uv, 0) AS arppu_usd,
       COALESCE(a.agent_gmv_usd, 0) / NULLIF(f.site_gmv_usd, 0) AS agent_gmv_share
FROM funnel f
LEFT JOIN agent_pay a ON a.stat_date = f.stat_date AND a.end_type = f.end_type
ORDER BY f.stat_date, f.end_type;
