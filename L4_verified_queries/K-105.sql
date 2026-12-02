-- K-105 访客注册转化率与访客登录占比（Web / App / 总体，逐日）
-- status: pilot（DS 2026-12-02 评审：同意分端改写，生产重跑总体与指标卡一致）; owner: 数据组; created: 2026-11-26; rewritten: 2026-12-02（DS：分母改埋点访客UV、剔机器流量；所有指标分端）
-- metrics: M-USR-003 访客注册转化率（分子 T-009 注册用户，分母 T-007 埋点访客UV）、M-USR-009 访客登录占比（T-005）
-- parameters: ${start_date}, ${end_date}, ${snapshot_date}，均为 yyyymmdd；snapshot_date 为画像快照日，日常用昨日（画像表只留 35 天）
-- 口径：
--   访客注册转化率 = 当日注册用户 ÷ 当日访客UV。分母：埋点 anon_id 去重，事件日 = 分区日，剔 MCP 程序调用与机器访客（G-19）；
--     分子：画像表已注册、排除内部用户，按注册端分端。是当日账号与访客的比率，不是逐访客注册漏斗。
--   访客登录占比 = 登录访客 ÷ 访客，用户活跃日表（已剔机器流量），三个维度钉住，取 WEB、APP、汇总三行。
--   端（G-20）：埋点 platform_type 为 web 记 Web，其余记 App（访客没有未知端）；总体跨端去重。
--   原“访问注册率”裸词须先确认指哪一个。signup_uv 为 NULL 时检查画像快照，不当作 0。
-- evidence: L5_evals/evidence/section15_k105_result.json（2026-12-02 生产实跑）
WITH
-- 1. 当日访客（埋点 anon_id；剔 MCP 程序调用和机器访客）
visitor AS (
    SELECT DISTINCT TO_CHAR(e.event_time, 'yyyymmdd') AS stat_date,
           CASE WHEN LOWER(e.platform_type) = 'web' THEN 'Web' ELSE 'App' END AS end_type,
           CAST(e.anon_id AS STRING) AS anon_id
    FROM mc_prd.ods_pollo_log_event_dip e
    LEFT ANTI JOIN mc_prd.dwd_pollo_behavior_bot_visitor_dip b
      ON b.p_date = e.p_date
     AND b.anon_id = TRIM(e.anon_id)
     AND b.platform_type = UPPER(TRIM(e.platform_type))
    WHERE e.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(e.event_time, 'yyyymmdd') = e.p_date
      AND e.event_id IS NOT NULL
      AND e.event_id <> 'mcp_tool_call'
      AND e.anon_id IS NOT NULL
      AND e.anon_id <> ''
),
visitor_cnt AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type, COUNT(DISTINCT anon_id) AS visitor_uv
    FROM visitor
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
),
-- 2. 当日注册用户（画像快照，排除内部用户，按注册端）
signup_cnt AS (
    SELECT TO_CHAR(register_date, 'yyyymmdd') AS stat_date,
           COALESCE(IF(reg_platform = 'WEB', 'Web', 'App'), '总体') AS end_type,
           COUNT(DISTINCT user_id) AS signup_uv
    FROM mc_prd.ads_pollo_user_profile_dfp
    WHERE p_date = '${snapshot_date}'
      AND is_registered = 1
      AND COALESCE(is_internal_user_da, 0) <> 1
      AND TO_CHAR(register_date, 'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
    GROUP BY TO_CHAR(register_date, 'yyyymmdd'), IF(reg_platform = 'WEB', 'Web', 'App')
    GROUPING SETS ((TO_CHAR(register_date, 'yyyymmdd'), IF(reg_platform = 'WEB', 'Web', 'App')), (TO_CHAR(register_date, 'yyyymmdd')))
),
-- 3. 登录访客与访客（用户活跃日表）
active AS (
    SELECT p_date AS stat_date,
           CASE client_type WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' ELSE '总体' END AS end_type,
           SUM(login_visitor_cnt) AS login_visitor_uv,
           SUM(dau) AS dau
    FROM mc_prd.ads_pollo_user_active_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date, 'yyyymmdd') = p_date
      AND client_type IN ('汇总', 'WEB', 'APP')
      AND country = '汇总'
      AND borderline_tag = '汇总'
    GROUP BY p_date, client_type
)
-- 4. 同日同端相除
SELECT v.stat_date, v.end_type,
       s.signup_uv, v.visitor_uv,
       s.signup_uv / NULLIF(v.visitor_uv, 0) AS visitor_signup_rate,
       a.login_visitor_uv, a.dau,
       a.login_visitor_uv / NULLIF(a.dau, 0) AS visitor_login_share
FROM visitor_cnt v
LEFT JOIN signup_cnt s ON s.stat_date = v.stat_date AND s.end_type = v.end_type
LEFT JOIN active a ON a.stat_date = v.stat_date AND a.end_type = v.end_type
ORDER BY v.stat_date, v.end_type;
