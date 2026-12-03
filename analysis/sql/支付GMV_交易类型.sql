-- ============================================================================
-- 支付GMV 按交易类型下钻：两期取数（维度下钻输入）
-- status: pilot（DS 2026-12-03 确认）    reviewed_by: DS    reviewed_at: 2026-12-03    owner: 数据组
-- 参数：${base_start} ${base_end} 基准期，${cur_start} ${cur_end} 分析期（付款日，yyyymmdd 闭区间，UTC+8；基准期在前）
-- 输出：一行 = 期间 × 端（Web / App / 总体）× 交易类型；gmv 为期间合计，days 为期间天数，工具折成日均
-- 口径：支付GMV（有效订单实付，含税和服务费、不扣退款、含 API 与自动扣费）；交易类型按 pay_type 中文名；
--       端按支付端 pay_platform，未知端只进总体。DS 2026-12-03：不做端 × 类型两层下钻，需要时按端分别出表
-- ============================================================================
WITH pay AS (
    SELECT TO_CHAR(pay_date, 'yyyymmdd') AS d,
           CASE WHEN UPPER(pay_platform) = 'WEB' THEN 'Web'
                WHEN UPPER(pay_platform) IN ('IOS', 'ANDROID') THEN 'App' ELSE '未知' END AS end_type,
           CASE UPPER(pay_type) WHEN 'NEW_SUB' THEN '首订' WHEN 'RENEW' THEN '自动续订' WHEN 'ADDON' THEN '积分包'
                WHEN 'UPGRADE' THEN '套餐升级' WHEN 'CYCLE_RESET' THEN '重置订阅周期' WHEN 'RESUBSCRIBE' THEN '重新订阅'
                WHEN 'DOWNGRADE' THEN '套餐降级' WHEN 'API' THEN 'API' ELSE CONCAT('其他：', UPPER(pay_type)) END AS item,
           CAST(amount_received_usd AS DOUBLE) AS amount_usd
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${base_start}' AND '${cur_end}'
      AND TO_CHAR(pay_date, 'yyyymmdd') BETWEEN '${base_start}' AND '${cur_end}'
      AND is_valid_order = 1
),
labeled AS (
    SELECT CASE WHEN d BETWEEN '${base_start}' AND '${base_end}' THEN 'base' ELSE 'current' END AS period,
           d, end_type, item, amount_usd
    FROM pay
    WHERE d BETWEEN '${base_start}' AND '${base_end}' OR d BETWEEN '${cur_start}' AND '${cur_end}'
),
-- 期间天数按日历天，不受某类型某天没有订单影响
days AS (
    SELECT period, COUNT(DISTINCT d) AS days FROM labeled GROUP BY period
)
SELECT l.period, COALESCE(l.end_type, '总体') AS end_type, l.item, MAX(t.days) AS days, SUM(l.amount_usd) AS gmv
FROM labeled l
INNER JOIN days t ON l.period = t.period
GROUP BY l.period, l.item, l.end_type
GROUPING SETS ((l.period, l.item, l.end_type), (l.period, l.item));
