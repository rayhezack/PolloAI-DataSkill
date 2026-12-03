-- 题库用户域补充题证据：10/31 注册访问UV（登录用户活跃）与登录用户 D1 点位访问留存率，全站（uid 跨端去重）；2026-12-03，UTC+8
-- 口径：注册访问UV / 登录用户Dn点位访问留存率（M-USR-008 / M-USR-010）；埋点事件日 = 分区日，剔 MCP 程序调用
WITH
-- 1. 基期日与第 1 日的登录活跃账号
login_active AS (
    SELECT DISTINCT p_date, CAST(uid AS STRING) AS uid
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date IN ('20261031', '20261101')
      AND TO_CHAR(event_time, 'yyyymmdd') = p_date
      AND event_id IS NOT NULL
      AND event_id <> 'mcp_tool_call'
      AND uid IS NOT NULL
      AND CAST(uid AS STRING) <> ''
),
-- 2. 基期日账号是否在第 1 日回访
base AS (
    SELECT b.uid, MAX(CASE WHEN n.uid IS NOT NULL THEN 1 ELSE 0 END) AS retained_d1
    FROM login_active b
    LEFT JOIN login_active n ON n.uid = b.uid AND n.p_date = '20261101'
    WHERE b.p_date = '20261031'
    GROUP BY b.uid
)
SELECT '20261031' AS stat_date,
       COUNT(*) AS login_active_uv,
       SUM(retained_d1) AS retained_d1,
       CAST(SUM(retained_d1) AS DOUBLE) / NULLIF(COUNT(*), 0) AS login_d1_retention
FROM base
