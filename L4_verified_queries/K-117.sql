-- K-117 创作日报：任务漏斗、作品、创作用户、积分、成本
-- status: pending_review; owner: 数据组; created: 2026-12-01
-- table: T-006 创作任务表 dwd_pollo_creation_task_dip（按任务创建日）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- metrics: M-CRE-001 创作任务数、M-CRE-002 请求任务数、M-CRE-003 成功任务数、M-CRE-004 采纳任务数（3日）、
--          M-CRE-017 产出作品数、M-CRE-005 成功作品数、M-CRE-006 3日采纳作品数、M-CRE-008 创作用户数、
--          M-CRE-007 积分消耗、M-CRE-015 生成成本，及成功率、采纳率、人均指标
-- 口径（DS 2026-12-01）：
--   有效任务 is_valid_task=1 只排除内部账号和内部 IP；被风控/审核拦截、失败的任务都算创作，只是没有成功请求。
--   大盘含 API 任务。作品数默认指成功作品。采纳率默认任务采纳率 = 3日采纳任务 ÷ 成功任务。
--   临时口径（交付须注明）：请求任务用 submit_time 非空（会漏语音转写，DW-04）；成功判定对转写偏低约 250 个/天（DW-05）；
--   积分消耗只算成功任务（DW-01）。3日采纳按任务创建日归属，不限成熟期。
--   period_total 行：创作用户数为期间去重人数，其余为期间合计。
-- evidence: L5_evals/evidence/section15_creation_daily_k117_result.json（2026-12-01 生产实跑）

-- 1. 每天的任务、作品、积分、成本
WITH daily AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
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
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
    GROUP BY TO_CHAR(created_time,'yyyymmdd')
),
-- 2. 期间去重创作用户
period_creators AS (
    SELECT COUNT(DISTINCT user_id) AS creator_cnt
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
SELECT 'daily' AS row_type, stat_date AS period_start, stat_date AS period_end,
       task_cnt, request_task_cnt, success_task_cnt, adopted_task_cnt_3d,
       output_cnt, success_output_cnt, adopted_output_cnt_3d,
       creator_cnt, credit_consume_success, cost_usd,
       success_task_cnt / NULLIF(task_cnt, 0)                AS task_success_rate,
       adopted_task_cnt_3d / NULLIF(success_task_cnt, 0)     AS task_adopt_rate,
       success_output_cnt / NULLIF(output_cnt, 0)            AS output_success_rate,
       adopted_output_cnt_3d / NULLIF(success_output_cnt, 0) AS output_adopt_rate,
       task_cnt / NULLIF(creator_cnt, 0)                     AS tasks_per_creator,
       credit_consume_success / NULLIF(creator_cnt, 0)       AS credits_per_creator
FROM daily
UNION ALL
SELECT /*+ MAPJOIN(u) */ 'period_total', MIN(d.stat_date), MAX(d.stat_date),
       SUM(d.task_cnt), SUM(d.request_task_cnt), SUM(d.success_task_cnt), SUM(d.adopted_task_cnt_3d),
       SUM(d.output_cnt), SUM(d.success_output_cnt), SUM(d.adopted_output_cnt_3d),
       MAX(u.creator_cnt), SUM(d.credit_consume_success), SUM(d.cost_usd),
       SUM(d.success_task_cnt) / NULLIF(SUM(d.task_cnt), 0),
       SUM(d.adopted_task_cnt_3d) / NULLIF(SUM(d.success_task_cnt), 0),
       SUM(d.success_output_cnt) / NULLIF(SUM(d.output_cnt), 0),
       SUM(d.adopted_output_cnt_3d) / NULLIF(SUM(d.success_output_cnt), 0),
       SUM(d.task_cnt) / NULLIF(MAX(u.creator_cnt), 0),
       SUM(d.credit_consume_success) / NULLIF(MAX(u.creator_cnt), 0)
FROM daily d CROSS JOIN period_creators u
ORDER BY row_type, period_start;
