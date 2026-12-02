-- K-102 创作渗透率：大盘口径与分析链路匹配口径（Web / App / 总体）
-- status: pilot（DS 2026-12-02 评审：同意分端改写，生产重跑总体与指标卡一致）; owner: 数据组; created: 2026-11-26; rewritten: 2026-12-02（DS：所有指标分端）
-- metrics: M-USR-008 注册访问UV、M-CRE-008 创作用户数、M-CRE-009 创作渗透率（大盘）、
--          M-CRE-020 创作访问匹配用户数、M-CRE-021 创作链路匹配渗透率（分析口径）
-- tables: T-007 埋点事件表 ods_pollo_log_event_dip（登录访问）、T-006 创作任务表（有效任务）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径：
--   大盘渗透率 = 当日创作用户 ÷ 当日注册访问UV，分子分母各自去重，不要求创作用户出现在访问人群里。
--   匹配渗透率 = 当天既访问又创作的用户 ÷ 当日注册访问UV；分端时访问和创作必须同端，总体只要求同一天同一人。
--   访问：事件日 = 分区日，event_id 非空且不是 MCP 程序调用，uid 非空（G-19、P-42）。
--   端（G-20）：埋点 platform_type 与任务 platform_type，WEB 为 Web，IOS / ANDROID 为 App，其余为未知；总体跨端去重。
--   多天看按天算，不把跨天用户合并去重当分母。
-- evidence: L5_evals/evidence/section15_template_review_result.json（2026-12-02 生产实跑）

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
SELECT v.stat_date, v.end_type,
       v.registered_visit_uv, c.creator_cnt, m.matched_creator_cnt,
       c.creator_cnt / NULLIF(v.registered_visit_uv, 0)         AS creation_penetration,
       m.matched_creator_cnt / NULLIF(v.registered_visit_uv, 0) AS matched_creation_penetration
FROM visit_cnt v
LEFT JOIN creator_cnt c ON c.stat_date = v.stat_date AND c.end_type = v.end_type
LEFT JOIN matched_cnt m ON m.stat_date = v.stat_date AND m.end_type = v.end_type
ORDER BY v.stat_date, v.end_type;
