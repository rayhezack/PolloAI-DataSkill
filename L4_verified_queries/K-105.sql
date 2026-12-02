-- K-105 访客注册转化率与访客登录占比（全站逐日）
-- status: pending_review
-- owner: 数据组
-- created: 2026-11-26；updated: 2026-12-02（DS：访客注册转化率分母改为埋点表当日访客UV）
-- definitions: M-USR-003（分子 T-009，分母 T-007 anon_id 去重）、M-USR-009（T-005）。
-- parameters: ${start_date}, ${end_date}, ${snapshot_date}，均为 yyyymmdd。
-- snapshot_date 为画像快照日，日常使用昨日；画像表只留 35 天，不能用历史行为日猜测快照分区存在。
-- scope: UTC+8，自然日，全站；输出比率为 0~1，展示百分比时乘 100。
-- 两个比率分母不同：注册转化率用埋点访客UV（已剔机器访客），登录占比用用户活跃日表 dau。
-- 原“访问注册率”裸词须先确认含义。signup_uv 为 NULL 时须检查画像快照，不当作 0。
WITH
-- 1. 当日访客（埋点表，anon_id 去重；事件日 = 分区日；剔除 MCP 程序调用和机器访客，同数仓 R33、R34）
visitor AS (
    SELECT TO_CHAR(e.event_time, 'yyyymmdd') AS stat_date,
           COUNT(DISTINCT CAST(e.anon_id AS STRING)) AS visitor_uv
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
    GROUP BY TO_CHAR(e.event_time, 'yyyymmdd')
),
-- 2. 当日访客与登录访客（用户活跃日表汇总行）
active AS (
    SELECT p_date AS stat_date,
           SUM(dau) AS dau,
           SUM(login_visitor_cnt) AS login_visitor_uv
    FROM mc_prd.ads_pollo_user_active_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date, 'yyyymmdd') = p_date
      AND client_type = '汇总'
      AND country = '汇总'
      AND borderline_tag = '汇总'
    GROUP BY p_date
),
-- 3. 当日注册用户（画像快照，排除内部用户）
signup AS (
    SELECT TO_CHAR(register_date, 'yyyymmdd') AS stat_date,
           COUNT(DISTINCT user_id) AS signup_uv
    FROM mc_prd.ads_pollo_user_profile_dfp
    WHERE p_date = '${snapshot_date}'
      AND is_registered = 1
      AND COALESCE(is_internal_user_da, 0) <> 1
      AND TO_CHAR(register_date, 'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
    GROUP BY TO_CHAR(register_date, 'yyyymmdd')
)
-- 4. 同日相除
SELECT v.stat_date,
       s.signup_uv,
       v.visitor_uv,
       s.signup_uv / NULLIF(v.visitor_uv, 0) AS visitor_signup_rate,
       a.login_visitor_uv,
       a.dau,
       a.login_visitor_uv / NULLIF(a.dau, 0) AS visitor_login_share
FROM visitor v
LEFT JOIN active a ON a.stat_date = v.stat_date
LEFT JOIN signup s ON s.stat_date = v.stat_date
ORDER BY v.stat_date;
