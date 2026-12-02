-- ============================================================================
-- uid 分流实验回收明细（一行 = 一个用户 × 一个有行为或命中的日期）
-- status: pilot（DS 2026-12-02 确认）    reviewed_by: DS    reviewed_at: 2026-12-02    owner: 数据组
-- 用途：uid 分流 AB 实验回收的唯一取数 SQL。三种分析口径、SRM、假设检验、CUPED、累积趋势图
--       都由 experiment/tools/ab_recovery.py 在这份明细上计算，不再为每种口径各写一份 SQL。
-- 来源：AB回收标准SQL_UID.sql（DS 2026-12-02 提供）；指标口径按本库指标卡对齐，差异见 experiment/README.md
--
-- 参数（日期一律 yyyymmdd，UTC+8）：
--   ${exp_id}           实验 ID
--   ${start_date}       实验开始日；${end_date} 实验结束日（进组只看这段时间的曝光）
--   ${metric_end_date}  行为数据截止日。全周期口径填 ${end_date}；首次命中后 N 天、留存要等窗口走完，
--                       可填到 ${end_date} + N - 1（不超过昨天），没走完窗口的用户由工具剔除并报告
--   ${pre_days}         CUPED 实验前窗口天数，默认 14：每个用户取首次命中日前 ${pre_days} 天
--   ${platforms}        实验端：Web 填 'web'；App 填 'ios','android'。曝光、支付、付费墙、创作都限定在该端
--
-- 输出列：
--   unit_id / group_label / first_date  用户、组别、首次命中日
--   stat_date / period  行为日及所属段：pre = 首次命中前 ${pre_days} 天（CUPED 协变量），
--                       exp = 首次命中日 ≤ stat_date ≤ ${end_date}，post = 结束日之后（N 天口径与留存用）
--   is_hit_day   当天是否命中实验（「每次命中后当天」口径用）
--   其余为当天的行为指标，口径见 experiment/metrics.yaml
--
-- 分析口径（默认「样本首次命中后全实验周期」，需求方明确指定才换）：
--   全周期（默认）    period = 'exp' 的行按 unit_id 汇总
--   首次命中后 N 天    首次命中日 ≤ stat_date ≤ 首次命中日 + N − 1（命中日为第 1 天），${metric_end_date} 要覆盖到窗口末
--   每次命中当天      is_hit_day = 1 的行，单元 = unit_id × stat_date
--   汇总到单元：is_ 开头的列取 MAX（是否发生过），其余列求和
-- ============================================================================
WITH
-- ① 命中记录：实验窗口内每个用户每个命中日一行
hit_day AS (
    SELECT DISTINCT
           CAST(user_id AS STRING) AS user_id,
           TRIM(group_label) AS group_label,
           CAST(exp_exposure_time AS DATE) AS hit_date
    FROM mc_prd.dwd_video_pollo_exp_log_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND exp_id = '${exp_id}'
      AND LOWER(platform) IN (${platforms})
      AND NULLIF(TRIM(CAST(user_id AS STRING)), '') IS NOT NULL
      AND NULLIF(TRIM(group_label), '') IS NOT NULL
),

-- ② 实验样本：一个用户一行；命中多个组的用户整户剔除（不进分母）
unit AS (
    SELECT user_id,
           MIN(group_label) AS group_label,
           MIN(hit_date) AS first_date
    FROM hit_day
    GROUP BY user_id
    HAVING COUNT(DISTINCT group_label) = 1
),

-- ③ 支付（订单明细 T-001，按付款日）：支付GMV含 API、含税和服务费、不扣退款；交易类型按 D-002
pay_day AS (
    SELECT CAST(user_id AS STRING) AS user_id,
           pay_date AS stat_date,
           SUM(amount_received_usd) AS gmv_usd,
           COUNT(DISTINCT payment_id) AS pay_order_cnt,
           SUM(CASE WHEN UPPER(pay_type) = 'NEW_SUB' THEN amount_received_usd END) AS newsub_gmv_usd,
           COUNT(DISTINCT CASE WHEN UPPER(pay_type) = 'NEW_SUB' THEN payment_id END) AS newsub_order_cnt,
           SUM(CASE WHEN UPPER(pay_type) = 'ADDON' THEN amount_received_usd END) AS addon_gmv_usd,
           COUNT(DISTINCT CASE WHEN UPPER(pay_type) = 'ADDON' THEN payment_id END) AS addon_order_cnt,
           SUM(CASE WHEN UPPER(pay_type) = 'RENEW' THEN amount_received_usd END) AS renew_gmv_usd,
           COUNT(DISTINCT CASE WHEN UPPER(pay_type) = 'RENEW' THEN payment_id END) AS renew_order_cnt
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyymmdd') AND '${metric_end_date}'
      AND TO_CHAR(pay_date, 'yyyymmdd') BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyymmdd') AND '${metric_end_date}'
      AND is_valid_order = 1
      AND LOWER(pay_platform) IN (${platforms})
      AND user_id IS NOT NULL
    GROUP BY CAST(user_id AS STRING), pay_date
),

-- 支付GMV 截尾：每天在当天付费单元里取 95 分位（线性插值，位置 = 1 + 0.95 × (付费单元数 − 1)，同火山实验表），
-- 单元当天金额超过就截到 95 分位；之后按回收口径累加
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

-- ④ 访问与付费墙（付费墙日表 T-002，现成的用户×日×端标记）：访问 = 当天有有效埋点，付费墙曝光 / 提交同 M-PAY-013/014
paywall_day AS (
    SELECT CAST(user_id AS STRING) AS user_id,
           stat_date,
           MAX(is_active) AS is_visit,
           MAX(is_paywall_expose) AS is_paywall_expose,
           MAX(is_paywall_submit) AS is_paywall_submit
    FROM mc_prd.ads_pollo_transaction_paywall_user_daily_dip
    WHERE p_date BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyymmdd') AND '${metric_end_date}'
      AND p_date = TO_CHAR(stat_date, 'yyyymmdd')
      AND LOWER(platform_type) IN (${platforms})
    GROUP BY CAST(user_id AS STRING), stat_date
),

-- ⑤ 创作（创作任务表 T-006，按任务创建日）：有效任务只排除内部账号和内部 IP；积分消耗按 M-CRE-007 临时口径只算成功任务
creation_day AS (
    SELECT CAST(user_id AS STRING) AS user_id,
           CAST(created_time AS DATE) AS stat_date,
           COUNT(DISTINCT record_id) AS creation_task_cnt,
           COUNT(DISTINCT CASE WHEN submit_time IS NOT NULL OR provider_task_id IS NOT NULL THEN record_id END) AS submit_task_cnt,
           COUNT(DISTINCT CASE WHEN is_success_by_output = 1 THEN record_id END) AS success_task_cnt,
           SUM(success_output_cnt) AS success_output_cnt,
           SUM(CASE WHEN is_success_by_output = 1 THEN credit_consume END) AS credit_consume,
           SUM(gen_duration_sec) AS gen_duration_sec,
           SUM(queue_wait_sec) AS queue_wait_sec
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyymmdd') AND '${metric_end_date}'
      AND TO_CHAR(created_time, 'yyyymmdd') BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyymmdd') AND '${metric_end_date}'
      AND is_valid_task = 1
      AND LOWER(platform_type) IN (${platforms})
    GROUP BY CAST(user_id AS STRING), CAST(created_time AS DATE)
),

-- ⑤-b 采纳（用户采纳日表 T-012，按采纳发生日，同当天采纳任务数卡）：当天至少一次下载 / 分享 / 复用的有效任务数，
--      不限任务创建日；端按任务所属端。跨日相加是「任务·天」，同一任务在不同日被采纳会各算一次
adopt_day AS (
    SELECT CAST(user_id AS STRING) AS user_id,
           stat_date,
           SUM(adopt_date_task_cnt) AS adopted_task_cnt
    FROM mc_prd.dws_pollo_creation_user_adopt_daily_dip
    WHERE p_date BETWEEN TO_CHAR(DATEADD(TO_DATE('${start_date}', 'yyyymmdd'), -${pre_days}, 'dd'), 'yyyymmdd') AND '${metric_end_date}'
      AND p_date = TO_CHAR(stat_date, 'yyyymmdd')
      AND is_valid_task = 1
      AND LOWER(platform_type) IN (${platforms})
    GROUP BY CAST(user_id AS STRING), stat_date
),

-- ⑥ 用户×日骨架：命中日 ∪ 有任一行为的日子；每个用户至少有首次命中日这一行，没有行为的用户也在分母里
unit_day AS (
    SELECT user_id, hit_date AS stat_date FROM hit_day
    UNION
    SELECT user_id, stat_date FROM pay_day
    UNION
    SELECT user_id, stat_date FROM paywall_day
    UNION
    SELECT user_id, stat_date FROM creation_day
    UNION
    SELECT user_id, stat_date FROM adopt_day
)

-- ⑦ 明细：只留实验样本，行为日从首次命中日前 ${pre_days} 天到 ${metric_end_date}；period 标出属于哪段（默认口径汇总 period = 'exp'）
SELECT u.user_id AS unit_id,
       u.group_label,
       TO_CHAR(u.first_date, 'yyyy-mm-dd') AS first_date,
       TO_CHAR(d.stat_date, 'yyyy-mm-dd') AS stat_date,
       CASE WHEN d.stat_date < u.first_date THEN 'pre'
            WHEN d.stat_date <= CAST(TO_DATE('${end_date}', 'yyyymmdd') AS DATE) THEN 'exp'
            ELSE 'post' END AS period,
       CASE WHEN h.user_id IS NOT NULL THEN 1 ELSE 0 END AS is_hit_day,
       COALESCE(w.is_visit, 0) AS is_visit,
       COALESCE(w.is_paywall_expose, 0) AS is_paywall_expose,
       COALESCE(w.is_paywall_submit, 0) AS is_paywall_submit,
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
        ON u.user_id = d.user_id
       AND d.stat_date >= DATEADD(u.first_date, -${pre_days}, 'dd')
LEFT JOIN (SELECT DISTINCT user_id, hit_date FROM hit_day) h ON d.user_id = h.user_id AND d.stat_date = h.hit_date
LEFT JOIN paywall_day w  ON d.user_id = w.user_id AND d.stat_date = w.stat_date
LEFT JOIN pay_day p      ON d.user_id = p.user_id AND d.stat_date = p.stat_date
LEFT JOIN pay_p95 q      ON p.stat_date = q.stat_date
LEFT JOIN creation_day c ON d.user_id = c.user_id AND d.stat_date = c.stat_date
LEFT JOIN adopt_day a    ON d.user_id = a.user_id AND d.stat_date = a.stat_date;
