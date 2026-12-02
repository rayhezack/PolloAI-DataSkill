-- K-104 采纳指标：采纳日口径与 3 日口径一并输出（Web / App / 总体）
-- status: pilot（DS 2026-12-02 评审：同意分端改写，生产重跑总体与指标卡一致）; owner: 数据组; created: 2026-11-26; rewritten: 2026-12-02（DS：所有指标分端；采纳两种口径一并输出，G-21）
-- metrics: M-CRE-019 当天采纳任务数、M-CRE-022 当天采纳作品数、M-CRE-023 当日作品采纳率（采纳日口径）；
--          M-CRE-004 采纳任务数（3日）、M-CRE-006 3日采纳作品数、M-CRE-012 任务采纳率、M-CRE-013 作品采纳率（3 日口径）
-- tables: T-012 用户采纳日汇总 dws_pollo_creation_user_adopt_daily_dip（按采纳发生日）、T-006 创作任务表（按任务创建日）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）；完整日通常取到昨日
-- 口径：
--   采纳日口径：采纳发生在当天的任务、作品，不限任务创建日；有效任务；采纳汇总表最近 3 天会重写，T-1~T-3 的数之后可能变化。
--   3 日口径：按任务创建日，创建后 3 天内被采纳的任务、作品；最近 3 天还没走完，数会偏低，交付注明。
--   两种口径同一行输出但日期含义不同：采纳日口径的“日期”是采纳日，3 日口径的“日期”是任务创建日。
--   端（G-20）：都按任务 platform_type，WEB 为 Web，IOS / ANDROID 为 App，其余为未知；总体含未知。
--   period_total 行为期间累计（任务日 / 作品日），不是跨天去重任务数。
-- evidence: L5_evals/evidence/section15_template_review_result.json（2026-12-02 生产实跑）

-- 1. 采纳日口径（按采纳发生日、任务端）
WITH adopt AS (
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
-- 2. 3 日口径与成功任务、成功作品（按任务创建日、任务端）
task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           record_id, is_success_by_output, success_output_cnt, create_date_adopted_output_cnt_3d
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
),
-- 3. 按天、期间汇总：各端一行，总体一行
adopt_agg AS (
    SELECT IF(GROUPING(stat_date) = 0, 'daily', 'period_total') AS row_type,
           COALESCE(stat_date, 'ALL') AS stat_date,
           COALESCE(end_type, '总体') AS end_type,
           SUM(adopt_date_task_cnt) AS adopt_day_task_cnt,
           SUM(adopt_date_output_cnt) AS adopt_day_output_cnt
    FROM adopt
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
),
task_agg AS (
    SELECT COALESCE(stat_date, 'ALL') AS stat_date,
           COALESCE(end_type, '总体') AS end_type,
           COUNT(DISTINCT IF(is_success_by_output = 1, record_id, NULL)) AS success_task_cnt,
           SUM(success_output_cnt) AS success_output_cnt,
           COUNT(DISTINCT IF(create_date_adopted_output_cnt_3d > 0, record_id, NULL)) AS adopted_task_cnt_3d,
           SUM(create_date_adopted_output_cnt_3d) AS adopted_output_cnt_3d
    FROM task
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
)
SELECT a.row_type, a.stat_date, a.end_type,
       a.adopt_day_task_cnt, a.adopt_day_output_cnt,
       a.adopt_day_output_cnt / NULLIF(t.success_output_cnt, 0)  AS adopt_day_output_rate,
       t.adopted_task_cnt_3d, t.adopted_output_cnt_3d,
       t.adopted_task_cnt_3d / NULLIF(t.success_task_cnt, 0)     AS task_adopt_rate_3d,
       t.adopted_output_cnt_3d / NULLIF(t.success_output_cnt, 0) AS output_adopt_rate_3d
FROM adopt_agg a
LEFT JOIN task_agg t ON t.stat_date = a.stat_date AND t.end_type = a.end_type
ORDER BY a.row_type, a.stat_date, a.end_type;
