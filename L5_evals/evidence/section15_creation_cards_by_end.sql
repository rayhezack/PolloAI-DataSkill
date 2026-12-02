-- ===== 创作任务数（M-CRE-001） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           record_id
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       COUNT(DISTINCT record_id) AS task_cnt
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 请求任务数（M-CRE-002） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           record_id,
           submit_time
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       COUNT(DISTINCT IF(submit_time IS NOT NULL, record_id, NULL)) AS request_task_cnt
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 成功任务数（M-CRE-003） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           record_id,
           is_success_by_output
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       COUNT(DISTINCT IF(is_success_by_output = 1, record_id, NULL)) AS success_task_cnt
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 采纳任务数（3日）（M-CRE-004） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           record_id,
           create_date_adopted_output_cnt_3d
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       COUNT(DISTINCT IF(create_date_adopted_output_cnt_3d > 0, record_id, NULL)) AS adopted_task_cnt_3d
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 产出作品数（M-CRE-017） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           output_cnt
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       SUM(output_cnt) AS output_cnt
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 成功作品数（M-CRE-005） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           success_output_cnt
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       SUM(success_output_cnt) AS success_output_cnt
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 3日采纳作品数（M-CRE-006） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           create_date_adopted_output_cnt_3d
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       SUM(create_date_adopted_output_cnt_3d) AS adopted_output_cnt_3d
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 任务成功率（M-CRE-011） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           record_id,
           is_success_by_output
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       COUNT(DISTINCT IF(is_success_by_output = 1, record_id, NULL)) / COUNT(DISTINCT record_id) AS task_success_rate
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 任务采纳率（M-CRE-012） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           record_id,
           is_success_by_output,
           create_date_adopted_output_cnt_3d
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       COUNT(DISTINCT IF(create_date_adopted_output_cnt_3d > 0, record_id, NULL))
       / COUNT(DISTINCT IF(is_success_by_output = 1, record_id, NULL)) AS task_adopt_rate
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 作品成功率（M-CRE-018） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           output_cnt,
           success_output_cnt
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       SUM(success_output_cnt) / SUM(output_cnt) AS output_success_rate
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 作品采纳率（3日）（M-CRE-013） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           success_output_cnt,
           create_date_adopted_output_cnt_3d
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       SUM(create_date_adopted_output_cnt_3d) / SUM(success_output_cnt) AS output_adopt_rate
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 创作用户数（M-CRE-008） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           user_id
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       COUNT(DISTINCT user_id) AS creator_cnt
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 人均创作任务数（M-CRE-010） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           record_id,
           user_id
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       COUNT(DISTINCT record_id) / COUNT(DISTINCT user_id) AS tasks_per_creator
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 积分消耗（M-CRE-007） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           is_success_by_output,
           credit_consume
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       SUM(IF(is_success_by_output = 1, credit_consume, 0)) AS credit_consume  -- 临时口径：只算成功任务
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 人均积分消耗（M-CRE-016） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           user_id,
           is_success_by_output,
           credit_consume
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       SUM(IF(is_success_by_output = 1, credit_consume, 0)) / COUNT(DISTINCT user_id) AS credits_per_creator
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 生成成本（M-CRE-015） =====
-- 有效任务，按任务创建日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           record_id,
           is_success_by_output,
           cost_usd
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
)
-- 各端一行，总体一行（人数跨端去重）
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       SUM(cost_usd) AS cost_usd,
       COUNT(DISTINCT IF(is_success_by_output = 1 AND cost_usd IS NOT NULL, record_id, NULL))
       / COUNT(DISTINCT IF(is_success_by_output = 1, record_id, NULL)) AS success_cost_coverage
FROM task
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 当天采纳任务数（M-CRE-019） =====
-- 采纳发生日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH adopt AS (
    SELECT TO_CHAR(stat_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           adopt_date_task_cnt
    FROM mc_prd.dws_pollo_creation_user_adopt_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND is_valid_task = 1
)
-- 各端一行，总体一行
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       SUM(adopt_date_task_cnt) AS same_day_adopted_task_cnt
FROM adopt
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 当天采纳作品数（M-CRE-022） =====
-- 采纳发生日、任务端（WEB 为 Web，IOS / ANDROID 为 App，其余为未知）
WITH adopt AS (
    SELECT TO_CHAR(stat_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           adopt_date_output_cnt
    FROM mc_prd.dws_pollo_creation_user_adopt_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND is_valid_task = 1
)
-- 各端一行，总体一行
SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
       SUM(adopt_date_output_cnt) AS same_day_adopted_output_cnt
FROM adopt
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date))
ORDER BY stat_date, end_type;

-- ===== 当日作品采纳率（M-CRE-023） =====
-- 1. 每天被采纳的作品数（按采纳发生日、任务端）
WITH adopt AS (
    SELECT TO_CHAR(stat_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           adopt_date_output_cnt
    FROM mc_prd.dws_pollo_creation_user_adopt_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND is_valid_task = 1
),
-- 2. 每天的成功作品数（按任务创建日、任务端）
task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           success_output_cnt
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
),
-- 3. 各端一行，总体一行
adopt_cnt AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type, SUM(adopt_date_output_cnt) AS same_day_adopted_output_cnt
    FROM adopt
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
),
success_cnt AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type, SUM(success_output_cnt) AS success_output_cnt
    FROM task
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
)
-- 4. 同一天同一端相除
SELECT s.stat_date, s.end_type, a.same_day_adopted_output_cnt, s.success_output_cnt,
       a.same_day_adopted_output_cnt / NULLIF(s.success_output_cnt, 0) AS same_day_output_adopt_rate
FROM success_cnt s
LEFT JOIN adopt_cnt a ON a.stat_date = s.stat_date AND a.end_type = s.end_type
ORDER BY s.stat_date, s.end_type;

-- ===== 再创作率（第 N 天点位）（M-CRE-014） =====
-- 参数：${base_date} 基期日 yyyymmdd，${n} 第 n 天；要求 base_date + n <= 昨日
-- 分端时基期和第 n 天在同一端（G-14）；总体只要求同一用户，不限端
-- 1. 基期、第 n 天的创作用户（有效任务，按任务端）
WITH creator AS (
    SELECT DISTINCT p_date AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           user_id
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date IN ('${base_date}', TO_CHAR(DATEADD(TO_DATE('${base_date}','yyyymmdd'), ${n}, 'dd'),'yyyymmdd'))
      AND TO_CHAR(created_time,'yyyymmdd') = p_date
      AND is_valid_task = 1
),
base AS (SELECT end_type, user_id FROM creator WHERE stat_date = '${base_date}'),
day_n AS (SELECT end_type, user_id FROM creator WHERE stat_date <> '${base_date}'),
-- 2. 分端：同一端回来；总体：任一端回来
rate AS (
    SELECT b.end_type, COUNT(DISTINCT b.user_id) AS base_creators, COUNT(DISTINCT d.user_id) AS returned_creators
    FROM base b
    LEFT JOIN day_n d ON d.user_id = b.user_id AND d.end_type = b.end_type
    GROUP BY b.end_type
    UNION ALL
    SELECT '总体' AS end_type, COUNT(DISTINCT b.user_id), COUNT(DISTINCT d.user_id)
    FROM base b
    LEFT JOIN day_n d ON d.user_id = b.user_id
)
SELECT end_type, base_creators, returned_creators,
       returned_creators / NULLIF(base_creators, 0) AS recreation_rate
FROM rate
ORDER BY end_type;

-- ===== 创作渗透率（大盘）（M-CRE-009） =====
-- 1. 当日注册访问用户（埋点登录账号 uid，按端）
WITH visit AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id IS NOT NULL
      AND event_id <> 'mcp_tool_call'
      AND uid IS NOT NULL
      AND uid <> ''
),
-- 2. 当日创作用户（有效任务，按任务端）
creator AS (
    SELECT DISTINCT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(user_id AS STRING) AS user_id
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
),
-- 3. 访问、创作人数：各端一行，总体一行（跨端去重）
visit_cnt AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type, COUNT(DISTINCT user_id) AS registered_visit_uv
    FROM visit
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
),
creator_cnt AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type, COUNT(DISTINCT user_id) AS creator_cnt
    FROM creator
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
)
-- 5. 大盘口径：分子分母各自去重，不要求创作用户出现在访问人群里
SELECT v.stat_date, v.end_type, c.creator_cnt, v.registered_visit_uv,
       c.creator_cnt / NULLIF(v.registered_visit_uv, 0) AS creation_penetration
FROM visit_cnt v
LEFT JOIN creator_cnt c ON c.stat_date = v.stat_date AND c.end_type = v.end_type
ORDER BY v.stat_date, v.end_type;

-- ===== 创作访问匹配用户数（M-CRE-020） =====
-- 1. 当日注册访问用户（埋点登录账号 uid，按端）
WITH visit AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id IS NOT NULL
      AND event_id <> 'mcp_tool_call'
      AND uid IS NOT NULL
      AND uid <> ''
),
-- 2. 当日创作用户（有效任务，按任务端）
creator AS (
    SELECT DISTINCT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(user_id AS STRING) AS user_id
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
),
-- 3. 既访问又创作：分端要求同端，总体只要求同一天同一人
matched_cnt AS (
    SELECT v.stat_date, v.end_type, COUNT(DISTINCT v.user_id) AS matched_creator_cnt
    FROM visit v
    JOIN creator c ON c.stat_date = v.stat_date AND c.end_type = v.end_type AND c.user_id = v.user_id
    GROUP BY v.stat_date, v.end_type
    UNION ALL
    SELECT v.stat_date, '总体' AS end_type, COUNT(DISTINCT v.user_id) AS matched_creator_cnt
    FROM visit v
    JOIN creator c ON c.stat_date = v.stat_date AND c.user_id = v.user_id
    GROUP BY v.stat_date
)
SELECT stat_date, end_type, matched_creator_cnt
FROM matched_cnt
ORDER BY stat_date, end_type;

-- ===== 创作链路匹配渗透率（M-CRE-021） =====
-- 1. 当日注册访问用户（埋点登录账号 uid，按端）
WITH visit AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id IS NOT NULL
      AND event_id <> 'mcp_tool_call'
      AND uid IS NOT NULL
      AND uid <> ''
),
-- 2. 当日创作用户（有效任务，按任务端）
creator AS (
    SELECT DISTINCT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(user_id AS STRING) AS user_id
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
),
-- 3. 访问、创作人数：各端一行，总体一行（跨端去重）
visit_cnt AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type, COUNT(DISTINCT user_id) AS registered_visit_uv
    FROM visit
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
),
-- 4. 既访问又创作：分端要求同端，总体只要求同一天同一人
matched_cnt AS (
    SELECT v.stat_date, v.end_type, COUNT(DISTINCT v.user_id) AS matched_creator_cnt
    FROM visit v
    JOIN creator c ON c.stat_date = v.stat_date AND c.end_type = v.end_type AND c.user_id = v.user_id
    GROUP BY v.stat_date, v.end_type
    UNION ALL
    SELECT v.stat_date, '总体' AS end_type, COUNT(DISTINCT v.user_id) AS matched_creator_cnt
    FROM visit v
    JOIN creator c ON c.stat_date = v.stat_date AND c.user_id = v.user_id
    GROUP BY v.stat_date
)
SELECT v.stat_date, v.end_type, m.matched_creator_cnt, v.registered_visit_uv,
       m.matched_creator_cnt / NULLIF(v.registered_visit_uv, 0) AS matched_creation_penetration
FROM visit_cnt v
LEFT JOIN matched_cnt m ON m.stat_date = v.stat_date AND m.end_type = v.end_type
ORDER BY v.stat_date, v.end_type;

