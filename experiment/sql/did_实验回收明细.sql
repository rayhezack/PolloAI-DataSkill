-- ============================================================================
-- did 分流实验回收明细（一行 = 一台设备 × 一个日期）
-- status: pilot（DS 2026-12-02 确认）    reviewed_by: DS    reviewed_at: 2026-12-02    owner: 数据组
-- 用途：did 分流 AB 实验回收的唯一取数 SQL；SRM、假设检验、CUPED、累积趋势图由 experiment/tools/ab_recovery.py 计算。
-- 样本清洗沿用《设备分流实验 ID Mapping 与样本清洗口径》（2026-11-23，同 K-101）：
--   设备串组剔除 → 用户关联到多个组整户剔除（设备仍留在分母）→ 一人只归首次曝光最早的设备
-- 指标计算顺序：账号行为（支付、创作、注册）先按「用户 × 日」汇总，再归到用户的归属设备（数值求和，是否类按设备判断）；
--             设备原生行为（访问、付费墙、登录）按埋点 did 直接汇总，含未登录。指标口径见 experiment/metrics.yaml。
--
-- 分析口径（默认「样本首次命中后全实验周期」，需求方明确指定才换）：
--   全周期（默认）    period = 'exp' 的行：设备首次命中日 ≤ stat_date ≤ ${end_date}，按 unit_id 汇总
--   首次命中后 N 天    首次命中日 ≤ stat_date ≤ 首次命中日 + N − 1（命中日为第 1 天），${metric_end_date} 要覆盖到窗口末
--   每次命中当天      is_hit_day = 1 的行，单元 = unit_id × stat_date
--   汇总到单元：is_ 开头的列取 MAX（是否发生过），其余列求和。period = 'pre' 的行是首次命中前 ${pre_days} 天，只作 CUPED 协变量
--
-- 参数：同 uid 版（${exp_id} ${start_date} ${end_date} ${metric_end_date} ${pre_days} ${platforms}）
-- did 归一：Web 取前 32 位小写 hex（强制规则），App 取小写原值；匹配不到时 REGEXP_EXTRACT 返回空串，
--           一律 NULLIF 成 NULL，避免所有非法 did 被并成同一台「空设备」
-- ============================================================================
WITH
-- ① 曝光：did 归一后非空才算
exp_raw AS (
    SELECT CASE WHEN LOWER(platform) = 'web'
                THEN NULLIF(REGEXP_EXTRACT(LOWER(TRIM(device_id)), '^([0-9a-f]{32})', 1), '')
                ELSE NULLIF(LOWER(TRIM(device_id)), '') END AS device_id,
           NULLIF(TRIM(CAST(user_id AS STRING)), '') AS user_id,
           TRIM(group_label) AS group_label,
           CAST(exp_exposure_time AS DATETIME) AS exp_exposure_time
    FROM mc_prd.dwd_video_pollo_exp_log_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND exp_id = '${exp_id}'
      AND LOWER(platform) IN (${platforms})
      AND NULLIF(TRIM(group_label), '') IS NOT NULL
),

-- ② 设备首次曝光与串组
device_first AS (
    SELECT device_id,
           MIN(group_label) AS group_label,
           COUNT(DISTINCT group_label) AS device_group_cnt,
           MIN(exp_exposure_time) AS device_first_time
    FROM exp_raw
    WHERE device_id IS NOT NULL
      AND device_id <> '00000000000000000000000000000000'
    GROUP BY device_id
),

-- ③ 实验样本：只命中一个组的设备，一台设备一行
unit AS (
    SELECT device_id, group_label, CAST(device_first_time AS DATE) AS first_date
    FROM device_first
    WHERE device_group_cnt = 1
),

-- ④ 命中记录：样本设备每个命中日一行
hit_day AS (
    SELECT DISTINCT e.device_id, CAST(e.exp_exposure_time AS DATE) AS hit_date
    FROM exp_raw e
    INNER JOIN unit u ON e.device_id = u.device_id
),

-- ⑤ 用户-设备关系：曝光日志 user_id ∪ 设备关系表（实验窗口内），游客 anon- 账号不算
device_user_link AS (
    SELECT device_id, user_id
    FROM (
        SELECT device_id, user_id FROM exp_raw
        UNION
        SELECT CASE WHEN LOWER(platform_type) = 'web'
                    THEN NULLIF(REGEXP_EXTRACT(LOWER(TRIM(device_id)), '^([0-9a-f]{32})', 1), '')
                    ELSE NULLIF(LOWER(TRIM(device_id)), '') END AS device_id,
               NULLIF(TRIM(CAST(uid AS STRING)), '') AS user_id
        FROM mc_prd.dwd_pollo_user_device_relation_dip
        WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
          AND LOWER(platform_type) IN (${platforms})
    ) t
    WHERE device_id IS NOT NULL
      AND user_id IS NOT NULL
      AND user_id NOT LIKE 'anon-%'
),

-- ⑥ 用户归属设备：用户关联到的实验设备分属多个组（含串组设备）时整户剔除；
--    其余用户归到首次曝光最早的设备（device_id 作并列时的稳定排序）
device_user_exp AS (
    SELECT l.user_id, l.device_id, g.group_label, d.device_first_time
    FROM device_user_link l
    INNER JOIN (SELECT DISTINCT device_id, group_label FROM exp_raw WHERE device_id IS NOT NULL) g ON l.device_id = g.device_id
    INNER JOIN device_first d ON l.device_id = d.device_id
),
user_device AS (
    SELECT user_id, device_id
    FROM (
        SELECT e.user_id, e.device_id,
               COUNT(DISTINCT e.group_label) OVER (PARTITION BY e.user_id) AS user_group_cnt,
               ROW_NUMBER() OVER (PARTITION BY e.user_id ORDER BY e.device_first_time, e.device_id) AS rn
        FROM device_user_exp e
    ) t
    WHERE user_group_cnt = 1 AND rn = 1
),

-- ⑦ 用户级：归属到实验设备的用户，账号行为先按「用户 × 日」汇总（写法同 uid 版）
user_pay_day AS (
    SELECT CAST(o.user_id AS STRING) AS user_id,
           o.pay_date AS stat_date,
           SUM(o.amount_received_usd) AS gmv_usd,
           COUNT(DISTINCT o.payment_id) AS pay_order_cnt,
           SUM(CASE WHEN UPPER(o.pay_type) = 'NEW_SUB' THEN o.amount_received_usd END) AS newsub_gmv_usd,
           COUNT(DISTINCT CASE WHEN UPPER(o.pay_type) = 'NEW_SUB' THEN o.payment_id END) AS newsub_order_cnt,
           SUM(CASE WHEN UPPER(o.pay_type) = 'ADDON' THEN o.amount_received_usd END) AS addon_gmv_usd,
           COUNT(DISTINCT CASE WHEN UPPER(o.pay_type) = 'ADDON' THEN o.payment_id END) AS addon_order_cnt,
           SUM(CASE WHEN UPPER(o.pay_type) = 'RENEW' THEN o.amount_received_usd END) AS renew_gmv_usd,
           COUNT(DISTINCT CASE WHEN UPPER(o.pay_type) = 'RENEW' THEN o.payment_id END) AS renew_order_cnt
    FROM mc_prd.dwd_pollo_transaction_order_detail_view o
    LEFT SEMI JOIN user_device ud ON CAST(o.user_id AS STRING) = ud.user_id
    WHERE o.p_date BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyymmdd') AND '${metric_end_date}'
      AND TO_CHAR(o.pay_date, 'yyyymmdd') BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyymmdd') AND '${metric_end_date}'
      AND o.is_valid_order = 1
      AND LOWER(o.pay_platform) IN (${platforms})
    GROUP BY CAST(o.user_id AS STRING), o.pay_date
),
user_creation_day AS (
    SELECT CAST(c.user_id AS STRING) AS user_id,
           CAST(c.created_time AS DATE) AS stat_date,
           COUNT(DISTINCT c.record_id) AS creation_task_cnt,
           COUNT(DISTINCT CASE WHEN c.submit_time IS NOT NULL OR c.provider_task_id IS NOT NULL THEN c.record_id END) AS submit_task_cnt,
           COUNT(DISTINCT CASE WHEN c.is_success_by_output = 1 THEN c.record_id END) AS success_task_cnt,
           SUM(c.success_output_cnt) AS success_output_cnt,
           SUM(CASE WHEN c.is_success_by_output = 1 THEN c.credit_consume END) AS credit_consume,
           SUM(c.gen_duration_sec) AS gen_duration_sec,
           SUM(c.queue_wait_sec) AS queue_wait_sec
    FROM mc_prd.dwd_pollo_creation_task_dip c
    LEFT SEMI JOIN user_device ud ON CAST(c.user_id AS STRING) = ud.user_id
    WHERE c.p_date BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyymmdd') AND '${metric_end_date}'
      AND TO_CHAR(c.created_time, 'yyyymmdd') BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyymmdd') AND '${metric_end_date}'
      AND c.is_valid_task = 1
      AND LOWER(c.platform_type) IN (${platforms})
    GROUP BY CAST(c.user_id AS STRING), CAST(c.created_time AS DATE)
),
-- 采纳（用户采纳日表 T-012，按采纳发生日，同当天采纳任务数卡）：不限任务创建日，端按任务所属端
user_adopt_day AS (
    SELECT CAST(a.user_id AS STRING) AS user_id,
           a.stat_date,
           SUM(a.adopt_date_task_cnt) AS adopted_task_cnt
    FROM mc_prd.dws_pollo_creation_user_adopt_daily_dip a
    LEFT SEMI JOIN user_device ud ON CAST(a.user_id AS STRING) = ud.user_id
    WHERE a.p_date BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyymmdd') AND '${metric_end_date}'
      AND a.p_date = TO_CHAR(a.stat_date, 'yyyymmdd')
      AND a.is_valid_task = 1
      AND LOWER(a.platform_type) IN (${platforms})
    GROUP BY CAST(a.user_id AS STRING), a.stat_date
),
-- 注册：用户画像表注册日（M-USR-001 同口径，排除内部用户），注册当天记 1
user_signup_day AS (
    SELECT DISTINCT CAST(p.user_id AS STRING) AS user_id,
           CAST(TO_DATE(SUBSTR(CAST(p.register_date AS STRING), 1, 10), 'yyyy-mm-dd') AS DATE) AS stat_date
    FROM mc_prd.ads_pollo_user_profile_dfp p
    LEFT SEMI JOIN user_device ud ON CAST(p.user_id AS STRING) = ud.user_id
    WHERE p.p_date = TO_CHAR(DATEADD(GETDATE(), -1, 'dd'), 'yyyymmdd')
      AND p.is_registered = 1
      AND COALESCE(p.is_internal_user_da, 0) <> 1
      AND SUBSTR(CAST(p.register_date AS STRING), 1, 10)
          BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyy-mm-dd')
              AND TO_CHAR(TO_DATE('${metric_end_date}', 'yyyymmdd'), 'yyyy-mm-dd')
),

-- ⑧ 设备级：用户归到归属设备，一台设备有多个用户时数值求和；是否支付 / 创作在最终明细里按设备当天合计判断
pay_day AS (
    SELECT ud.device_id, p.stat_date,
           SUM(p.gmv_usd) AS gmv_usd,
           SUM(p.pay_order_cnt) AS pay_order_cnt,
           SUM(p.newsub_gmv_usd) AS newsub_gmv_usd,
           SUM(p.newsub_order_cnt) AS newsub_order_cnt,
           SUM(p.addon_gmv_usd) AS addon_gmv_usd,
           SUM(p.addon_order_cnt) AS addon_order_cnt,
           SUM(p.renew_gmv_usd) AS renew_gmv_usd,
           SUM(p.renew_order_cnt) AS renew_order_cnt
    FROM user_pay_day p
    INNER JOIN user_device ud ON p.user_id = ud.user_id
    GROUP BY ud.device_id, p.stat_date
),
-- 支付GMV 截尾：每天在当天付费设备里取 95 分位（线性插值，位置 = 1 + 0.95 × (付费设备数 − 1)，同火山实验表），
-- 设备当天金额超过就截到 95 分位；之后按回收口径累加
pay_p95 AS (
    SELECT stat_date,
           MAX(CASE WHEN rn = FLOOR(pos) THEN gmv_usd END)
           + (pos - FLOOR(pos)) * (MAX(CASE WHEN rn = CEIL(pos) THEN gmv_usd END) - MAX(CASE WHEN rn = FLOOR(pos) THEN gmv_usd END)) AS p95
    FROM (
        SELECT stat_date, gmv_usd,
               ROW_NUMBER() OVER (PARTITION BY stat_date ORDER BY gmv_usd) AS rn,
               1 + 0.95 * (COUNT(1) OVER (PARTITION BY stat_date) - 1) AS pos
        FROM pay_day
        WHERE gmv_usd > 0
    ) t
    GROUP BY stat_date, pos
),
creation_day AS (
    SELECT ud.device_id, c.stat_date,
           SUM(c.creation_task_cnt) AS creation_task_cnt,
           SUM(c.submit_task_cnt) AS submit_task_cnt,
           SUM(c.success_task_cnt) AS success_task_cnt,
           SUM(c.success_output_cnt) AS success_output_cnt,
           SUM(c.credit_consume) AS credit_consume,
           SUM(c.gen_duration_sec) AS gen_duration_sec,
           SUM(c.queue_wait_sec) AS queue_wait_sec
    FROM user_creation_day c
    INNER JOIN user_device ud ON c.user_id = ud.user_id
    GROUP BY ud.device_id, c.stat_date
),
adopt_day AS (
    SELECT ud.device_id, a.stat_date, SUM(a.adopted_task_cnt) AS adopted_task_cnt
    FROM user_adopt_day a
    INNER JOIN user_device ud ON a.user_id = ud.user_id
    GROUP BY ud.device_id, a.stat_date
),
signup_day AS (
    SELECT DISTINCT ud.device_id, s.stat_date
    FROM user_signup_day s
    INNER JOIN user_device ud ON s.user_id = ud.user_id
),

-- ⑨ 设备原生行为（埋点，事件日 = 分区日）：访问不含 MCP 程序调用；付费墙提交两端都是 sub_submit，Web 另有账单页 refresh_billing_click
event_day AS (
    SELECT e.device_id,
           e.stat_date,
           1 AS is_visit,
           MAX(e.is_paywall_expose) AS is_paywall_expose,
           MAX(e.is_paywall_submit) AS is_paywall_submit,
           MAX(e.is_login) AS is_login
    FROM (
        SELECT CASE WHEN LOWER(platform_type) = 'web'
                    THEN NULLIF(REGEXP_EXTRACT(LOWER(TRIM(device_id)), '^([0-9a-f]{32})', 1), '')
                    ELSE NULLIF(LOWER(TRIM(device_id)), '') END AS device_id,
               CAST(TO_DATE(p_date, 'yyyymmdd') AS DATE) AS stat_date,
               -- Web：付费墙弹窗 sub_start + 账单 / 定价页浏览；App：sub_start_expose（DS 2026-12-02）
               CASE WHEN (event_id = 'page_view' AND page_name IN ('account/billing', 'pricing'))
                         OR event_id IN ('sub_start', 'sub_start_expose') THEN 1 ELSE 0 END AS is_paywall_expose,
               CASE WHEN event_id IN ('sub_submit', 'refresh_billing_click') THEN 1 ELSE 0 END AS is_paywall_submit,
               CASE WHEN NULLIF(TRIM(uid), '') IS NOT NULL THEN 1 ELSE 0 END AS is_login
        FROM mc_prd.ods_pollo_log_event_dip
        WHERE p_date BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyymmdd') AND '${metric_end_date}'
          AND TO_CHAR(event_time, 'yyyymmdd') = p_date
          AND LOWER(platform_type) IN (${platforms})
          AND event_id IS NOT NULL
          AND event_id <> 'mcp_tool_call'
    ) e
    LEFT SEMI JOIN unit u ON e.device_id = u.device_id
    GROUP BY e.device_id, e.stat_date
),

-- ⑩ 设备×日骨架：命中日 ∪ 有任一行为的日子
unit_day AS (
    SELECT device_id, hit_date AS stat_date FROM hit_day
    UNION
    SELECT device_id, stat_date FROM event_day
    UNION
    SELECT device_id, stat_date FROM pay_day
    UNION
    SELECT device_id, stat_date FROM creation_day
    UNION
    SELECT device_id, stat_date FROM adopt_day
    UNION
    SELECT device_id, stat_date FROM signup_day
)

-- ⑪ 明细：行为日从首次命中日前 ${pre_days} 天到 ${metric_end_date}；period 标出属于哪段（默认口径汇总 period = 'exp'）
SELECT u.device_id AS unit_id,
       u.group_label,
       TO_CHAR(u.first_date, 'yyyy-mm-dd') AS first_date,
       TO_CHAR(d.stat_date, 'yyyy-mm-dd') AS stat_date,
       CASE WHEN d.stat_date < u.first_date THEN 'pre'
            WHEN d.stat_date <= CAST(TO_DATE('${end_date}', 'yyyymmdd') AS DATE) THEN 'exp'
            ELSE 'post' END AS period,
       CASE WHEN h.device_id IS NOT NULL THEN 1 ELSE 0 END AS is_hit_day,
       COALESCE(v.is_visit, 0) AS is_visit,
       COALESCE(v.is_login, 0) AS is_login,
       CASE WHEN s.device_id IS NOT NULL THEN 1 ELSE 0 END AS is_signup,
       COALESCE(v.is_paywall_expose, 0) AS is_paywall_expose,
       COALESCE(v.is_paywall_submit, 0) AS is_paywall_submit,
       CASE WHEN p.gmv_usd > 0 THEN 1 ELSE 0 END AS is_pay,
       CASE WHEN p.newsub_gmv_usd > 0 THEN 1 ELSE 0 END AS is_newsub_pay,
       CASE WHEN p.addon_gmv_usd > 0 THEN 1 ELSE 0 END AS is_addon_pay,
       CASE WHEN p.renew_gmv_usd > 0 THEN 1 ELSE 0 END AS is_renew_pay,
       COALESCE(p.gmv_usd, 0) AS gmv_usd,
       COALESCE(LEAST(p.gmv_usd, q.p95), 0) AS gmv_usd_95capping,
       COALESCE(p.pay_order_cnt, 0) AS pay_order_cnt,
       COALESCE(p.newsub_gmv_usd, 0) AS newsub_gmv_usd,
       COALESCE(p.newsub_order_cnt, 0) AS newsub_order_cnt,
       COALESCE(p.addon_gmv_usd, 0) AS addon_gmv_usd,
       COALESCE(p.addon_order_cnt, 0) AS addon_order_cnt,
       COALESCE(p.renew_gmv_usd, 0) AS renew_gmv_usd,
       COALESCE(p.renew_order_cnt, 0) AS renew_order_cnt,
       CASE WHEN c.creation_task_cnt > 0 THEN 1 ELSE 0 END AS is_create,
       COALESCE(c.creation_task_cnt, 0) AS creation_task_cnt,
       COALESCE(c.submit_task_cnt, 0) AS submit_task_cnt,
       COALESCE(c.success_task_cnt, 0) AS success_task_cnt,
       COALESCE(a.adopted_task_cnt, 0) AS adopted_task_cnt,
       COALESCE(c.success_output_cnt, 0) AS success_output_cnt,
       COALESCE(c.credit_consume, 0) AS credit_consume,
       COALESCE(c.gen_duration_sec, 0) AS gen_duration_sec,
       COALESCE(c.queue_wait_sec, 0) AS queue_wait_sec
FROM unit u
INNER JOIN unit_day d
        ON u.device_id = d.device_id
       AND d.stat_date >= DATEADD(u.first_date, -${pre_days}, 'dd')
LEFT JOIN hit_day h      ON d.device_id = h.device_id AND d.stat_date = h.hit_date
LEFT JOIN event_day v    ON d.device_id = v.device_id AND d.stat_date = v.stat_date
LEFT JOIN signup_day s   ON d.device_id = s.device_id AND d.stat_date = s.stat_date
LEFT JOIN pay_day p      ON d.device_id = p.device_id AND d.stat_date = p.stat_date
LEFT JOIN pay_p95 q      ON p.stat_date = q.stat_date
LEFT JOIN creation_day c ON d.device_id = c.device_id AND d.stat_date = c.stat_date
LEFT JOIN adopt_day a    ON d.device_id = a.device_id AND d.stat_date = a.stat_date;
