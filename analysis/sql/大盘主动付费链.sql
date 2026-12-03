-- ============================================================================
-- 大盘主动付费GMV 链：两期取数（LMDI 输入）
-- 链路（DS 2026-12-03）：主动付费GMV = 登录访问UV × 付费墙曝光率 × 付费墙提交率 × 提交支付率 × 客单价
-- status: pilot（DS 2026-12-03 确认）    reviewed_by: DS    reviewed_at: 2026-12-03    owner: 数据组
-- 参数：${base_start} ${base_end} 基准期，${cur_start} ${cur_end} 分析期（yyyymmdd 闭区间，UTC+8；基准期在前）
-- 输出：一行 = 期间 × 端（Web / App / 总体），各列为期间内逐日人数之和（人日）与金额合计，days 为期间天数；
--       因子在 analysis/run_chain.py 里按 analysis/chains.yaml 计算，连乘严格等于主动付费GMV
-- 口径：
--   登录访问UV：埋点表 uid 去重（注册访问UV 卡），剔 MCP 程序调用，事件日 = 分区日
--   付费墙曝光 / 提交：付费墙日表 is_paywall_expose / is_paywall_submit（付费墙漏斗卡）
--   主动支付用户、主动付费GMV：订单表有效订单，剔除自动扣费 RENEW 与 API，按付款日（DS 2026-12-03）；
--     支付用户只算当天实付金额 > 0 的人。付费墙日表的支付字段漏人（DW-18），这里不用
--   端：埋点 platform_type、付费墙日表 platform_type、订单 pay_platform；web 为 Web，ios / android 为 App；
--       总体按天跨端去重，端别未知只进总体
-- ============================================================================
WITH
-- ① 登录访问UV：用户 × 日 × 端
login AS (
    SELECT p_date AS d,
           CASE WHEN LOWER(platform_type) = 'web' THEN 'Web'
                WHEN LOWER(platform_type) IN ('ios', 'android') THEN 'App' ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${base_start}' AND '${cur_end}'
      AND TO_CHAR(event_time, 'yyyymmdd') = p_date
      AND event_id IS NOT NULL
      AND event_id <> 'mcp_tool_call'
      AND NULLIF(TRIM(uid), '') IS NOT NULL
    GROUP BY p_date,
             CASE WHEN LOWER(platform_type) = 'web' THEN 'Web'
                  WHEN LOWER(platform_type) IN ('ios', 'android') THEN 'App' ELSE '未知' END,
             CAST(uid AS STRING)
),
-- ② 付费墙曝光、提交：用户 × 日 × 端
paywall AS (
    SELECT p_date AS d,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS', 'ANDROID') THEN 'App' ELSE '未知' END AS end_type,
           CAST(user_id AS STRING) AS user_id, is_paywall_expose, is_paywall_submit
    FROM mc_prd.ads_pollo_transaction_paywall_user_daily_dip
    WHERE p_date BETWEEN '${base_start}' AND '${cur_end}'
      AND TO_CHAR(stat_date, 'yyyymmdd') = p_date
),
-- ③ 主动付费：订单 × 端（剔除 RENEW 与 API）
pay AS (
    SELECT TO_CHAR(pay_date, 'yyyymmdd') AS d,
           CASE WHEN UPPER(pay_platform) = 'WEB' THEN 'Web'
                WHEN UPPER(pay_platform) IN ('IOS', 'ANDROID') THEN 'App' ELSE '未知' END AS end_type,
           CAST(user_id AS STRING) AS user_id,
           CAST(amount_received_usd AS DOUBLE) AS amount_usd
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${base_start}' AND '${cur_end}'
      AND TO_CHAR(pay_date, 'yyyymmdd') BETWEEN '${base_start}' AND '${cur_end}'
      AND is_valid_order = 1
      AND UPPER(pay_type) NOT IN ('RENEW', 'API')
),
pay_user AS (
    SELECT d, end_type, user_id, SUM(amount_usd) AS amount_usd
    FROM pay
    GROUP BY d, end_type, user_id
),
-- ④ 逐日人数与金额：各端一行，总体一行（跨端去重）
daily AS (
    SELECT d, COALESCE(end_type, '总体') AS end_type, COUNT(DISTINCT user_id) AS login_uv,
           CAST(0 AS BIGINT) AS expose_uv, CAST(0 AS BIGINT) AS submit_uv, CAST(0 AS BIGINT) AS pay_uv, CAST(0 AS DOUBLE) AS active_gmv
    FROM login GROUP BY d, end_type GROUPING SETS ((d, end_type), (d))
    UNION ALL
    SELECT d, COALESCE(end_type, '总体'), CAST(0 AS BIGINT),
           COUNT(DISTINCT IF(is_paywall_expose = 1, user_id, NULL)),
           COUNT(DISTINCT IF(is_paywall_submit = 1, user_id, NULL)), CAST(0 AS BIGINT), CAST(0 AS DOUBLE)
    FROM paywall GROUP BY d, end_type GROUPING SETS ((d, end_type), (d))
    UNION ALL
    SELECT d, COALESCE(end_type, '总体'), CAST(0 AS BIGINT), CAST(0 AS BIGINT), CAST(0 AS BIGINT),
           COUNT(DISTINCT IF(amount_usd > 0, user_id, NULL)), SUM(amount_usd)
    FROM pay_user GROUP BY d, end_type GROUPING SETS ((d, end_type), (d))
)
-- ⑤ 两期汇总：人数为人日之和，金额为合计
SELECT CASE WHEN d BETWEEN '${base_start}' AND '${base_end}' THEN 'base' ELSE 'current' END AS period,
       end_type,
       COUNT(DISTINCT d) AS days,
       SUM(login_uv) AS login_ud,
       SUM(expose_uv) AS expose_ud,
       SUM(submit_uv) AS submit_ud,
       SUM(pay_uv) AS pay_ud,
       SUM(active_gmv) AS active_gmv
FROM daily
WHERE (d BETWEEN '${base_start}' AND '${base_end}' OR d BETWEEN '${cur_start}' AND '${cur_end}')
  AND end_type IN ('Web', 'App', '总体')
GROUP BY CASE WHEN d BETWEEN '${base_start}' AND '${base_end}' THEN 'base' ELSE 'current' END, end_type;
