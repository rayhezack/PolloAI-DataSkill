-- ============================================================================
-- 提交支付率按支付渠道拆：两期取数（两因子 Shapley 输入）
-- status: pilot（DS 2026-12-03 确认）    reviewed_by: DS    reviewed_at: 2026-12-03    owner: 数据组
-- 参数：${base_start} ${base_end} 基准期，${cur_start} ${cur_end} 分析期（yyyymmdd 闭区间，UTC+8；基准期在前）
-- 输出：一行 = 期间 × 端（Web / App）× 分组；submit_ud 为分组内提交人日（分母），pay_ud 为分组内主动支付人日（分子）
-- 口径（DS 2026-12-03）：
--   提交：付费墙日表 is_paywall_submit = 1，分组 = 提交渠道 submit_channel，为空的记「空渠道」（只含真正的提交）
--   支付：订单表主动支付用户（有效订单、剔除 RENEW 与 API、当天实付 > 0），同大盘主动付费链，所以整体率 = 链里的提交支付率
--   当天在同端有提交的支付用户归到其提交渠道；没有提交的支付用户（含付费墙日表漏掉的，DW-18）单独一组「不经提交直接支付」，
--   这一组没有分母，Shapley 里整块记未归因
--   端：Web 与 App 各自拆（渠道不同），不出总体；App 同一用户当天 iOS、Android 都有提交时取渠道名较大者
-- ============================================================================
WITH
-- ① 提交用户 × 日 × 端，带提交渠道
submit AS (
    SELECT p_date AS d,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web' ELSE 'App' END AS end_type,
           CAST(user_id AS STRING) AS user_id,
           MAX(COALESCE(NULLIF(TRIM(submit_channel), ''), '空渠道')) AS channel
    FROM mc_prd.ads_pollo_transaction_paywall_user_daily_dip
    WHERE p_date BETWEEN '${base_start}' AND '${cur_end}'
      AND TO_CHAR(stat_date, 'yyyymmdd') = p_date
      AND is_paywall_submit = 1
      AND UPPER(platform_type) IN ('WEB', 'IOS', 'ANDROID')
    GROUP BY p_date, CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web' ELSE 'App' END, CAST(user_id AS STRING)
),
-- ② 主动支付用户 × 日 × 端（订单表）
payer AS (
    SELECT TO_CHAR(pay_date, 'yyyymmdd') AS d,
           CASE WHEN UPPER(pay_platform) = 'WEB' THEN 'Web' ELSE 'App' END AS end_type,
           CAST(user_id AS STRING) AS user_id
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${base_start}' AND '${cur_end}'
      AND TO_CHAR(pay_date, 'yyyymmdd') BETWEEN '${base_start}' AND '${cur_end}'
      AND is_valid_order = 1
      AND UPPER(pay_type) NOT IN ('RENEW', 'API')
      AND UPPER(pay_platform) IN ('WEB', 'IOS', 'ANDROID')
    GROUP BY TO_CHAR(pay_date, 'yyyymmdd'), CASE WHEN UPPER(pay_platform) = 'WEB' THEN 'Web' ELSE 'App' END, CAST(user_id AS STRING)
    HAVING SUM(CAST(amount_received_usd AS DOUBLE)) > 0
),
-- ③ 分组人日：提交按渠道；支付按同端当天的提交渠道，没有提交的归「不经提交直接支付」
grouped AS (
    SELECT d, end_type, channel AS item, COUNT(DISTINCT user_id) AS submit_uv, CAST(0 AS BIGINT) AS pay_uv
    FROM submit
    GROUP BY d, end_type, channel
    UNION ALL
    SELECT p.d, p.end_type, COALESCE(s.channel, '不经提交直接支付') AS item, CAST(0 AS BIGINT), COUNT(DISTINCT p.user_id)
    FROM payer p
    LEFT JOIN submit s ON p.d = s.d AND p.end_type = s.end_type AND p.user_id = s.user_id
    GROUP BY p.d, p.end_type, COALESCE(s.channel, '不经提交直接支付')
)
-- ④ 两期汇总
SELECT CASE WHEN d BETWEEN '${base_start}' AND '${base_end}' THEN 'base' ELSE 'current' END AS period,
       end_type, item,
       SUM(submit_uv) AS submit_ud,
       SUM(pay_uv) AS pay_ud
FROM grouped
WHERE d BETWEEN '${base_start}' AND '${base_end}' OR d BETWEEN '${cur_start}' AND '${cur_end}'
GROUP BY CASE WHEN d BETWEEN '${base_start}' AND '${base_end}' THEN 'base' ELSE 'current' END, end_type, item;
