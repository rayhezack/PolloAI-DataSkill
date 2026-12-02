-- ============================================================================
-- did 分流实验回收明细（一行 = 一台设备 × 一个有行为或命中的日期）
-- status: pending_review          owner: 数据组          created: 2026-12-02
-- 用途：did 分流 AB 实验回收的唯一取数 SQL；分析口径、SRM、假设检验、CUPED、累积趋势图由
--       experiment/tools/ab_recovery.py 在这份明细上计算。
-- 样本清洗沿用《设备分流实验 ID Mapping 与样本清洗口径》（2026-11-23，同 K-101）：
--   设备串组剔除 → 用户关联到多个组整户剔除（设备仍留在分母）→ 一人只归首次曝光最早的设备
-- 指标与 uid 版同名同口径；账号行为（支付、创作、注册）按用户归到其归属设备，
-- 设备原生行为（访问、付费墙、登录）按埋点 did 直接汇总，含未登录。
--
-- 参数：同 uid 版（${exp_id} ${start_date} ${end_date} ${metric_end_date} ${pre_days} ${platforms}）
-- did 归一：Web 取前 32 位小写 hex（强制规则），App 取小写原值；匹配不到时 REGEXP_EXTRACT 返回空串，
--           一律 NULLIF 成 NULL，避免所有非法 did 被并成同一台「空设备」
-- 输出列：unit_id = 设备；其余同 uid 版，另有 is_login（当天该设备有登录态埋点）、is_signup（当天注册）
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


-- 参照写法：先算用户级全周期指标（归属设备首次命中日 ≤ 行为日 ≤ 结束日），再聚合到设备
user_first AS (
    SELECT ud.user_id, ud.device_id, u.first_date
    FROM user_device ud INNER JOIN unit u ON ud.device_id = u.device_id
),
user_pay AS (
    SELECT f.user_id,
           MAX(CASE WHEN o.amount_received_usd > 0 THEN 1 ELSE 0 END) AS is_pay,
           SUM(o.amount_received_usd) AS gmv_usd,
           COUNT(DISTINCT o.payment_id) AS pay_order_cnt,
           SUM(CASE WHEN UPPER(o.pay_type) = 'NEW_SUB' THEN o.amount_received_usd ELSE 0 END) AS newsub_gmv_usd,
           SUM(CASE WHEN UPPER(o.pay_type) = 'ADDON' THEN o.amount_received_usd ELSE 0 END) AS addon_gmv_usd,
           SUM(CASE WHEN UPPER(o.pay_type) = 'RENEW' THEN o.amount_received_usd ELSE 0 END) AS renew_gmv_usd
    FROM user_first f
    INNER JOIN mc_prd.dwd_pollo_transaction_order_detail_view o ON f.user_id = CAST(o.user_id AS STRING)
    WHERE o.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(o.pay_date, 'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND o.is_valid_order = 1 AND LOWER(o.pay_platform) IN (${platforms})
      AND o.pay_date >= f.first_date
    GROUP BY f.user_id
),
user_creation AS (
    SELECT f.user_id,
           COUNT(DISTINCT c.record_id) AS creation_task_cnt,
           COUNT(DISTINCT CASE WHEN c.submit_time IS NOT NULL OR c.provider_task_id IS NOT NULL THEN c.record_id END) AS submit_task_cnt,
           COUNT(DISTINCT CASE WHEN c.is_success_by_output = 1 THEN c.record_id END) AS success_task_cnt,
           COUNT(DISTINCT CASE WHEN c.create_date_adopted_output_cnt_3d > 0 THEN c.record_id END) AS adopted_task_cnt,
           SUM(c.success_output_cnt) AS success_output_cnt,
           SUM(CASE WHEN c.is_success_by_output = 1 THEN c.credit_consume ELSE 0 END) AS credit_consume,
           SUM(c.gen_duration_sec) AS gen_duration_sec,
           SUM(c.queue_wait_sec) AS queue_wait_sec
    FROM user_first f
    INNER JOIN mc_prd.dwd_pollo_creation_task_dip c ON f.user_id = CAST(c.user_id AS STRING)
    WHERE c.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(c.created_time, 'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND c.is_valid_task = 1 AND LOWER(c.platform_type) IN (${platforms})
      AND CAST(c.created_time AS DATE) >= f.first_date
    GROUP BY f.user_id
),
user_signup AS (
    SELECT DISTINCT f.user_id
    FROM user_first f
    INNER JOIN mc_prd.ads_pollo_user_profile_dfp p ON f.user_id = CAST(p.user_id AS STRING)
    WHERE p.p_date = TO_CHAR(DATEADD(GETDATE(), -1, 'dd'), 'yyyymmdd')
      AND p.is_registered = 1 AND COALESCE(p.is_internal_user_da, 0) <> 1
      AND SUBSTR(CAST(p.register_date AS STRING), 1, 10) BETWEEN TO_CHAR(f.first_date, 'yyyy-mm-dd')
          AND TO_CHAR(TO_DATE('${end_date}', 'yyyymmdd'), 'yyyy-mm-dd')
),
device_account AS (
    SELECT f.device_id,
           MAX(COALESCE(p.is_pay, 0)) AS is_pay, SUM(COALESCE(p.gmv_usd, 0)) AS gmv_usd,
           SUM(COALESCE(p.pay_order_cnt, 0)) AS pay_order_cnt, SUM(COALESCE(p.newsub_gmv_usd, 0)) AS newsub_gmv_usd,
           SUM(COALESCE(p.addon_gmv_usd, 0)) AS addon_gmv_usd, SUM(COALESCE(p.renew_gmv_usd, 0)) AS renew_gmv_usd,
           MAX(CASE WHEN c.creation_task_cnt > 0 THEN 1 ELSE 0 END) AS is_create,
           SUM(COALESCE(c.creation_task_cnt, 0)) AS creation_task_cnt, SUM(COALESCE(c.submit_task_cnt, 0)) AS submit_task_cnt,
           SUM(COALESCE(c.success_task_cnt, 0)) AS success_task_cnt, SUM(COALESCE(c.adopted_task_cnt, 0)) AS adopted_task_cnt,
           SUM(COALESCE(c.success_output_cnt, 0)) AS success_output_cnt, SUM(COALESCE(c.credit_consume, 0)) AS credit_consume,
           SUM(COALESCE(c.gen_duration_sec, 0)) AS gen_duration_sec, SUM(COALESCE(c.queue_wait_sec, 0)) AS queue_wait_sec,
           MAX(CASE WHEN s.user_id IS NOT NULL THEN 1 ELSE 0 END) AS is_signup
    FROM user_first f
    LEFT JOIN user_pay p ON f.user_id = p.user_id
    LEFT JOIN user_creation c ON f.user_id = c.user_id
    LEFT JOIN user_signup s ON f.user_id = s.user_id
    GROUP BY f.device_id
),
device_native AS (
    SELECT e.device_id,
           1 AS is_visit, MAX(e.is_paywall_expose) AS is_paywall_expose,
           MAX(e.is_paywall_submit) AS is_paywall_submit, MAX(e.is_login) AS is_login
    FROM (
        SELECT CASE WHEN LOWER(platform_type) = 'web'
                    THEN NULLIF(REGEXP_EXTRACT(LOWER(TRIM(device_id)), '^([0-9a-f]{32})', 1), '')
                    ELSE NULLIF(LOWER(TRIM(device_id)), '') END AS device_id,
               CAST(TO_DATE(p_date, 'yyyymmdd') AS DATE) AS stat_date,
               CASE WHEN (event_id = 'page_view' AND page_name IN ('account/billing', 'pricing'))
                         OR event_id IN ('sub_start', 'sub_start_expose') THEN 1 ELSE 0 END AS is_paywall_expose,
               CASE WHEN event_id IN ('sub_submit', 'refresh_billing_click') THEN 1 ELSE 0 END AS is_paywall_submit,
               CASE WHEN NULLIF(TRIM(uid), '') IS NOT NULL THEN 1 ELSE 0 END AS is_login
        FROM mc_prd.ods_pollo_log_event_dip
        WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
          AND TO_CHAR(event_time, 'yyyymmdd') = p_date
          AND LOWER(platform_type) IN (${platforms})
          AND event_id IS NOT NULL AND event_id <> 'mcp_tool_call'
    ) e
    INNER JOIN unit u ON e.device_id = u.device_id
    WHERE e.stat_date >= u.first_date
    GROUP BY e.device_id
)
SELECT u.group_label, COUNT(1) AS devices,
       SUM(COALESCE(n.is_visit, 0)) visit, SUM(COALESCE(n.is_login, 0)) login, SUM(COALESCE(a.is_signup, 0)) signup,
       SUM(COALESCE(n.is_paywall_expose, 0)) expose, SUM(COALESCE(n.is_paywall_submit, 0)) submit,
       SUM(COALESCE(a.is_pay, 0)) pay, SUM(COALESCE(a.gmv_usd, 0)) gmv, SUM(COALESCE(a.pay_order_cnt, 0)) orders,
       SUM(COALESCE(a.newsub_gmv_usd, 0)) newsub_gmv, SUM(COALESCE(a.addon_gmv_usd, 0)) addon_gmv, SUM(COALESCE(a.renew_gmv_usd, 0)) renew_gmv,
       SUM(COALESCE(a.is_create, 0)) cr, SUM(COALESCE(a.creation_task_cnt, 0)) tasks, SUM(COALESCE(a.submit_task_cnt, 0)) submit_tasks,
       SUM(COALESCE(a.success_task_cnt, 0)) success_tasks, SUM(COALESCE(a.adopted_task_cnt, 0)) adopt_tasks,
       SUM(COALESCE(a.success_output_cnt, 0)) outputs, SUM(COALESCE(a.credit_consume, 0)) credits,
       SUM(COALESCE(a.gen_duration_sec, 0)) gen_sec, SUM(COALESCE(a.queue_wait_sec, 0)) queue_sec
FROM unit u
LEFT JOIN device_account a ON u.device_id = a.device_id
LEFT JOIN device_native n ON u.device_id = n.device_id
GROUP BY u.group_label
