-- K-117 创作日报：任务漏斗、作品、创作用户、积分、成本、采纳（Web / App / 总体）
-- status: pilot（DS 2026-12-02 评审：同意分端改写，生产重跑总体与指标卡一致）; owner: 数据组; created: 2026-12-01; rewritten: 2026-12-02（DS：所有指标分端；采纳日口径与 3 日口径一并输出）
-- tables: T-006 创作任务表 dwd_pollo_creation_task_dip（按任务创建日）、T-012 用户采纳日汇总（按采纳发生日）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- metrics: M-CRE-001 创作任务数、M-CRE-002 请求任务数、M-CRE-003 成功任务数、M-CRE-004 采纳任务数（3日）、
--          M-CRE-017 产出作品数、M-CRE-005 成功作品数、M-CRE-006 3日采纳作品数、M-CRE-008 创作用户数、
--          M-CRE-007 积分消耗、M-CRE-015 生成成本、M-CRE-019 当天采纳任务数、M-CRE-022 当天采纳作品数、
--          M-CRE-023 当日作品采纳率，及成功率、采纳率、人均指标
-- 口径（DS 2026-12-01）：
--   有效任务 is_valid_task=1 只排除内部账号和内部 IP；被风控/审核拦截、失败的任务都算创作，只是没有成功请求。
--   大盘含 API 任务。作品数默认指成功作品。采纳率默认任务采纳率 = 3日采纳任务 ÷ 成功任务。
--   临时口径（交付须注明）：请求任务用 submit_time 非空（会漏语音转写，DW-04）；成功判定对转写偏低约 250 个/天（DW-05）；
--   积分消耗只算成功任务（DW-01）。3日采纳按任务创建日归属，不限成熟期。
--   period_total 行：创作用户数为期间去重人数，其余为期间合计。
--   端（G-20）：任务 platform_type，WEB 为 Web，IOS / ANDROID 为 App，其余为未知；总体含未知，创作用户跨端去重。
--   采纳（G-21）：3 日口径按任务创建日（最近 3 天还没走完，数会偏低，交付注明）；采纳日口径（当天采纳任务、作品）
--     按采纳发生日，来自用户采纳日汇总 dws_pollo_creation_user_adopt_daily_dip，按任务端拆。
--     当日作品采纳率 = 当天采纳作品 ÷ 同一天创建任务的成功作品。期间合计的采纳日数为“任务日 / 作品日”累计。
-- evidence: L5_evals/evidence/section15_creation_daily_k117_result.json（2026-12-02 分端版生产实跑）

-- 1. 有效任务（按任务创建日、任务端）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           record_id, user_id, submit_time, is_success_by_output,
           output_cnt, success_output_cnt, create_date_adopted_output_cnt_3d,
           credit_consume, cost_usd
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
),
-- 2. 采纳日口径：当天采纳任务、作品（按采纳发生日、任务端）
adopt AS (
    SELECT TO_CHAR(stat_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           adopt_date_task_cnt, adopt_date_output_cnt
    FROM mc_prd.dws_pollo_creation_user_adopt_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND is_valid_task = 1
),
-- 3. 每天、期间的任务指标：各端一行，总体一行（创作用户跨端去重）
task_agg AS (
    SELECT IF(GROUPING(stat_date) = 0, 'daily', 'period_total') AS row_type,
           COALESCE(stat_date, 'ALL') AS stat_date,
           COALESCE(end_type, '总体') AS end_type,
           MIN(stat_date) AS period_start, MAX(stat_date) AS period_end,
           COUNT(DISTINCT record_id) AS task_cnt,
           COUNT(DISTINCT IF(submit_time IS NOT NULL, record_id, NULL)) AS request_task_cnt,
           COUNT(DISTINCT IF(is_success_by_output = 1, record_id, NULL)) AS success_task_cnt,
           COUNT(DISTINCT IF(create_date_adopted_output_cnt_3d > 0, record_id, NULL)) AS adopted_task_cnt_3d,
           SUM(output_cnt) AS output_cnt,
           SUM(success_output_cnt) AS success_output_cnt,
           SUM(create_date_adopted_output_cnt_3d) AS adopted_output_cnt_3d,
           COUNT(DISTINCT user_id) AS creator_cnt,
           SUM(IF(is_success_by_output = 1, credit_consume, 0)) AS credit_consume_success,
           SUM(cost_usd) AS cost_usd
    FROM task
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
),
-- 4. 采纳日口径同样按天、期间汇总
adopt_agg AS (
    SELECT COALESCE(stat_date, 'ALL') AS stat_date,
           COALESCE(end_type, '总体') AS end_type,
           SUM(adopt_date_task_cnt) AS adopt_day_task_cnt,
           SUM(adopt_date_output_cnt) AS adopt_day_output_cnt
    FROM adopt
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
)
SELECT t.row_type, t.period_start, t.period_end, t.end_type,
       t.task_cnt, t.request_task_cnt, t.success_task_cnt,
       t.output_cnt, t.success_output_cnt, t.creator_cnt,
       t.credit_consume_success, t.cost_usd,
       t.adopted_task_cnt_3d, t.adopted_output_cnt_3d,
       a.adopt_day_task_cnt, a.adopt_day_output_cnt,
       t.success_task_cnt / NULLIF(t.task_cnt, 0)                AS task_success_rate,
       t.success_output_cnt / NULLIF(t.output_cnt, 0)            AS output_success_rate,
       t.adopted_task_cnt_3d / NULLIF(t.success_task_cnt, 0)     AS task_adopt_rate_3d,
       t.adopted_output_cnt_3d / NULLIF(t.success_output_cnt, 0) AS output_adopt_rate_3d,
       a.adopt_day_output_cnt / NULLIF(t.success_output_cnt, 0)  AS adopt_day_output_rate,
       t.task_cnt / NULLIF(t.creator_cnt, 0)                     AS tasks_per_creator,
       t.credit_consume_success / NULLIF(t.creator_cnt, 0)       AS credits_per_creator
FROM task_agg t
LEFT JOIN adopt_agg a ON a.stat_date = t.stat_date AND a.end_type = t.end_type
ORDER BY t.row_type, t.period_start, t.end_type;
