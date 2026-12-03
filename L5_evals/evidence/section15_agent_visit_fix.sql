-- ===== ref =====
SELECT
    cast(event_time as date) event_dt,
    CASE WHEN UPPER(platform_type) = 'WEB' THEN 'WEB'
        WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'APP' ELSE 'UNKNOWN'
    END as platform_type,
    count(distinct case when event_id = 'page_view' and lower(page_name) in ('marketing-studio','agent','motion') then uid end) agent_visit_uv,
    count(distinct case when event_id is not null then uid end) site_visit_uv
FROM mc_prd.ods_pollo_log_event_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
    AND TO_CHAR(event_time, 'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
    AND uid IS NOT NULL
    AND uid <> ''
group BY
    CASE WHEN UPPER(platform_type) = 'WEB' THEN 'WEB'
        WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'APP' ELSE 'UNKNOWN'
    END,
    cast(event_time as date)
order by
    cast(event_time as date) asc;

-- ===== pages =====
-- 11/30 各端各 Agent 相关页面的访问用户
SELECT CASE WHEN UPPER(platform_type) = 'WEB' THEN 'WEB' WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'APP' ELSE 'UNKNOWN' END AS platform_group,
       page_name, COUNT(DISTINCT uid) AS uv
FROM mc_prd.ods_pollo_log_event_dip
WHERE p_date = '20261130' AND TO_CHAR(event_time,'yyyymmdd') = p_date
  AND event_id = 'page_view' AND NULLIF(TRIM(uid),'') IS NOT NULL
  AND LOWER(page_name) IN ('marketing-studio','agent','motion','agentv2chat','aiagentchat')
GROUP BY CASE WHEN UPPER(platform_type) = 'WEB' THEN 'WEB' WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'APP' ELSE 'UNKNOWN' END, page_name
ORDER BY platform_group, uv DESC;

-- ===== m001 =====
-- Agent 访问用户数（DS 2026-12-03）：数仓日报的 agent_visit_uv 只认 Web 的 agent 页，暂按本 SQL 自算（数仓待办 DW-35）
WITH
-- 1. 当日访问过 Agent 页面的登录用户：Web 为 agent / motion / marketing-studio；App 为 agentV2Chat（新版）/ aiAgentChat（旧版）
agent_visit AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id = 'page_view'
      AND NULLIF(TRIM(uid),'') IS NOT NULL
      AND (   (UPPER(platform_type) = 'WEB' AND LOWER(page_name) IN ('agent','motion','marketing-studio'))
           OR (COALESCE(UPPER(platform_type),'') <> 'WEB' AND page_name IN ('agentV2Chat','aiAgentChat')))
),
-- 2. 内部账号（任一规则命中即剔除，同 Agent 日报）
internal AS (
    SELECT user_id
    FROM mc_prd.dim_pollo_user_account_dfp
    WHERE p_date = '${end_date}'
      AND (is_internal_account = 1 OR is_internal_user_da = 1)
)
-- 3. 各端一行，总体一行（跨端去重）
SELECT v.stat_date, COALESCE(v.end_type, '总体') AS end_type, COUNT(DISTINCT v.user_id) AS agent_visit_uv
FROM agent_visit v
LEFT ANTI JOIN internal i ON i.user_id = v.user_id
GROUP BY v.stat_date, v.end_type
GROUPING SETS ((v.stat_date, v.end_type), (v.stat_date))
ORDER BY v.stat_date, end_type;

-- ===== q028 =====
-- Agent 访问用户按 DS 2026-12-03 口径自算（数仓日报 agent_visit_uv 只认 Web 的 agent 页，数仓待办 DW-35）
WITH
-- 1. 当日访问过 Agent 页面的登录用户：Web 为 agent / motion / marketing-studio；App 为 agentV2Chat（新版）/ aiAgentChat（旧版）
agent_visit AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id = 'page_view'
      AND NULLIF(TRIM(uid),'') IS NOT NULL
      AND (   (UPPER(platform_type) = 'WEB' AND LOWER(page_name) IN ('agent','motion','marketing-studio'))
           OR (COALESCE(UPPER(platform_type),'') <> 'WEB' AND page_name IN ('agentV2Chat','aiAgentChat')))
),
-- 2. 内部账号（任一规则命中即剔除，同 Agent 日报）
internal AS (
    SELECT user_id
    FROM mc_prd.dim_pollo_user_account_dfp
    WHERE p_date = '${end_date}'
      AND (is_internal_account = 1 OR is_internal_user_da = 1)
),
-- 3. Agent 访问用户：各端一行，总体一行（跨端去重）
visit_cnt AS (
    SELECT v.stat_date, COALESCE(v.end_type, '总体') AS end_type, COUNT(DISTINCT v.user_id) AS agent_visit_uv
    FROM agent_visit v
    LEFT ANTI JOIN internal i ON i.user_id = v.user_id
    GROUP BY v.stat_date, v.end_type
    GROUPING SETS ((v.stat_date, v.end_type), (v.stat_date))
),
-- 4. 全站注册访问UV：埋点登录账号 uid 去重，剔除 MCP 程序调用（同用户域注册访问UV）
site_user AS (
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
      AND NULLIF(TRIM(uid),'') IS NOT NULL
),
site_cnt AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type, COUNT(DISTINCT user_id) AS site_uv
    FROM site_user
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
)
-- 5. 同日同端相除
SELECT s.stat_date, s.end_type, v.agent_visit_uv, s.site_uv,
       v.agent_visit_uv / NULLIF(s.site_uv, 0) AS agent_visit_rate
FROM site_cnt s
LEFT JOIN visit_cnt v ON v.stat_date = s.stat_date AND v.end_type = s.end_type
ORDER BY s.stat_date, s.end_type;

-- ===== q015 =====
-- Agent 访问用户按 DS 2026-12-03 口径自算（数仓日报 agent_visit_uv 只认 Web 的 agent 页，数仓待办 DW-35）
WITH
-- 1. 当日访问过 Agent 页面的登录用户：Web 为 agent / motion / marketing-studio；App 为 agentV2Chat（新版）/ aiAgentChat（旧版）
agent_visit AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id = 'page_view'
      AND NULLIF(TRIM(uid),'') IS NOT NULL
      AND (   (UPPER(platform_type) = 'WEB' AND LOWER(page_name) IN ('agent','motion','marketing-studio'))
           OR (COALESCE(UPPER(platform_type),'') <> 'WEB' AND page_name IN ('agentV2Chat','aiAgentChat')))
),
-- 2. 内部账号（任一规则命中即剔除，同 Agent 日报）
internal AS (
    SELECT user_id
    FROM mc_prd.dim_pollo_user_account_dfp
    WHERE p_date = '${end_date}'
      AND (is_internal_account = 1 OR is_internal_user_da = 1)
),
-- 3. Agent 访问用户：各端一行，总体一行（跨端去重）
visit_cnt AS (
    SELECT v.stat_date, COALESCE(v.end_type, '总体') AS end_type, COUNT(DISTINCT v.user_id) AS agent_visit_uv
    FROM agent_visit v
    LEFT ANTI JOIN internal i ON i.user_id = v.user_id
    GROUP BY v.stat_date, v.end_type
    GROUPING SETS ((v.stat_date, v.end_type), (v.stat_date))
),
-- 4. Agent 付费墙曝光用户（Agent 支付漏斗日报；本表 App 含未知端，DW-10）
expose AS (
    SELECT p_date AS stat_date,
           CASE platform_group WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' WHEN 'UNKNOWN' THEN '未知' ELSE '总体' END AS end_type,
           paywall_expose_uv
    FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND agent_user_type = '汇总' AND sub_status = '汇总'
)
-- 5. 同日同端相除（多天看时先合计分子分母再相除）
SELECT e.stat_date, e.end_type, e.paywall_expose_uv, v.agent_visit_uv,
       e.paywall_expose_uv / NULLIF(v.agent_visit_uv, 0) AS paywall_reach_rate
FROM expose e
LEFT JOIN visit_cnt v ON v.stat_date = e.stat_date AND v.end_type = e.end_type
ORDER BY e.stat_date, e.end_type;

-- ===== q005 =====
-- Agent 访问用户按 DS 2026-12-03 口径自算（数仓日报 agent_visit_uv 只认 Web 的 agent 页，数仓待办 DW-35）
WITH
-- 1. 当日访问过 Agent 页面的登录用户：Web 为 agent / motion / marketing-studio；App 为 agentV2Chat（新版）/ aiAgentChat（旧版）
agent_visit AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id = 'page_view'
      AND NULLIF(TRIM(uid),'') IS NOT NULL
      AND (   (UPPER(platform_type) = 'WEB' AND LOWER(page_name) IN ('agent','motion','marketing-studio'))
           OR (COALESCE(UPPER(platform_type),'') <> 'WEB' AND page_name IN ('agentV2Chat','aiAgentChat')))
),
-- 2. 内部账号（任一规则命中即剔除，同 Agent 日报）
internal AS (
    SELECT user_id
    FROM mc_prd.dim_pollo_user_account_dfp
    WHERE p_date = '${end_date}'
      AND (is_internal_account = 1 OR is_internal_user_da = 1)
),
-- 3. Agent 访问用户：各端一行，总体一行（跨端去重）
visit_cnt AS (
    SELECT v.stat_date, COALESCE(v.end_type, '总体') AS end_type, COUNT(DISTINCT v.user_id) AS agent_visit_uv
    FROM agent_visit v
    LEFT ANTI JOIN internal i ON i.user_id = v.user_id
    GROUP BY v.stat_date, v.end_type
    GROUPING SETS ((v.stat_date, v.end_type), (v.stat_date))
),
-- 4. Agent 使用用户（发过消息，Agent 创作漏斗日报，新旧两版都算）
msg AS (
    SELECT p_date AS stat_date,
           CASE platform_group WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' WHEN 'UNKNOWN' THEN '未知' ELSE '总体' END AS end_type,
           msg_uv
    FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'
)
-- 5. 同日同端相除（多天看时先合计分子分母再相除）
SELECT m.stat_date, m.end_type, m.msg_uv, v.agent_visit_uv,
       m.msg_uv / NULLIF(v.agent_visit_uv, 0) AS msg_rate
FROM msg m
LEFT JOIN visit_cnt v ON v.stat_date = m.stat_date AND v.end_type = m.end_type
ORDER BY m.stat_date, m.end_type;

-- ===== m001（含导航栏点击）=====
-- Agent 访问用户数（DS 2026-12-03）：数仓日报的 agent_visit_uv 只认 Web 的 agent 页，暂按本 SQL 自算（数仓待办 DW-35）
WITH
-- 1. 当日访问 Agent 的登录用户：Web 浏览 agent / motion / marketing-studio；App 浏览 agentV2Chat（新版）/ aiAgentChat（旧版），或导航栏点 Agent 标签
agent_visit AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND NULLIF(TRIM(uid),'') IS NOT NULL
      AND (   (event_id = 'page_view' AND UPPER(platform_type) = 'WEB'
               AND LOWER(page_name) IN ('agent','motion','marketing-studio'))
           OR (event_id = 'page_view' AND COALESCE(UPPER(platform_type),'') <> 'WEB'
               AND page_name IN ('agentV2Chat','aiAgentChat'))
           -- 导航栏点 Agent 标签（DS 2026-12-03；11 月只在 App 出现）
           OR (event_id = 'navigation_bar_click' AND GET_JSON_OBJECT(properties,'$.button_name') = 'tab_agent'))
),
-- 2. 内部账号（任一规则命中即剔除，同 Agent 日报）
internal AS (
    SELECT user_id
    FROM mc_prd.dim_pollo_user_account_dfp
    WHERE p_date = '${end_date}'
      AND (is_internal_account = 1 OR is_internal_user_da = 1)
)
-- 3. 各端一行，总体一行（跨端去重）
SELECT v.stat_date, COALESCE(v.end_type, '总体') AS end_type, COUNT(DISTINCT v.user_id) AS agent_visit_uv
FROM agent_visit v
LEFT ANTI JOIN internal i ON i.user_id = v.user_id
GROUP BY v.stat_date, v.end_type
GROUPING SETS ((v.stat_date, v.end_type), (v.stat_date))
ORDER BY v.stat_date, end_type;

-- ===== q028（含导航栏点击）=====
-- Agent 访问用户按 DS 2026-12-03 口径自算（数仓日报 agent_visit_uv 只认 Web 的 agent 页，数仓待办 DW-35）
WITH
-- 1. 当日访问 Agent 的登录用户：Web 浏览 agent / motion / marketing-studio；App 浏览 agentV2Chat（新版）/ aiAgentChat（旧版），或导航栏点 Agent 标签
agent_visit AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND NULLIF(TRIM(uid),'') IS NOT NULL
      AND (   (event_id = 'page_view' AND UPPER(platform_type) = 'WEB'
               AND LOWER(page_name) IN ('agent','motion','marketing-studio'))
           OR (event_id = 'page_view' AND COALESCE(UPPER(platform_type),'') <> 'WEB'
               AND page_name IN ('agentV2Chat','aiAgentChat'))
           -- 导航栏点 Agent 标签（DS 2026-12-03；11 月只在 App 出现）
           OR (event_id = 'navigation_bar_click' AND GET_JSON_OBJECT(properties,'$.button_name') = 'tab_agent'))
),
-- 2. 内部账号（任一规则命中即剔除，同 Agent 日报）
internal AS (
    SELECT user_id
    FROM mc_prd.dim_pollo_user_account_dfp
    WHERE p_date = '${end_date}'
      AND (is_internal_account = 1 OR is_internal_user_da = 1)
),
-- 3. Agent 访问用户：各端一行，总体一行（跨端去重）
visit_cnt AS (
    SELECT v.stat_date, COALESCE(v.end_type, '总体') AS end_type, COUNT(DISTINCT v.user_id) AS agent_visit_uv
    FROM agent_visit v
    LEFT ANTI JOIN internal i ON i.user_id = v.user_id
    GROUP BY v.stat_date, v.end_type
    GROUPING SETS ((v.stat_date, v.end_type), (v.stat_date))
),
-- 4. 全站注册访问UV：埋点登录账号 uid 去重，剔除 MCP 程序调用（同用户域注册访问UV）
site_user AS (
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
      AND NULLIF(TRIM(uid),'') IS NOT NULL
),
site_cnt AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type, COUNT(DISTINCT user_id) AS site_uv
    FROM site_user
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
)
-- 5. 同日同端相除
SELECT s.stat_date, s.end_type, v.agent_visit_uv, s.site_uv,
       v.agent_visit_uv / NULLIF(s.site_uv, 0) AS agent_visit_rate
FROM site_cnt s
LEFT JOIN visit_cnt v ON v.stat_date = s.stat_date AND v.end_type = s.end_type
ORDER BY s.stat_date, s.end_type;

-- ===== q015（含导航栏点击）=====
-- Agent 访问用户按 DS 2026-12-03 口径自算（数仓日报 agent_visit_uv 只认 Web 的 agent 页，数仓待办 DW-35）
WITH
-- 1. 当日访问 Agent 的登录用户：Web 浏览 agent / motion / marketing-studio；App 浏览 agentV2Chat（新版）/ aiAgentChat（旧版），或导航栏点 Agent 标签
agent_visit AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND NULLIF(TRIM(uid),'') IS NOT NULL
      AND (   (event_id = 'page_view' AND UPPER(platform_type) = 'WEB'
               AND LOWER(page_name) IN ('agent','motion','marketing-studio'))
           OR (event_id = 'page_view' AND COALESCE(UPPER(platform_type),'') <> 'WEB'
               AND page_name IN ('agentV2Chat','aiAgentChat'))
           -- 导航栏点 Agent 标签（DS 2026-12-03；11 月只在 App 出现）
           OR (event_id = 'navigation_bar_click' AND GET_JSON_OBJECT(properties,'$.button_name') = 'tab_agent'))
),
-- 2. 内部账号（任一规则命中即剔除，同 Agent 日报）
internal AS (
    SELECT user_id
    FROM mc_prd.dim_pollo_user_account_dfp
    WHERE p_date = '${end_date}'
      AND (is_internal_account = 1 OR is_internal_user_da = 1)
),
-- 3. Agent 访问用户：各端一行，总体一行（跨端去重）
visit_cnt AS (
    SELECT v.stat_date, COALESCE(v.end_type, '总体') AS end_type, COUNT(DISTINCT v.user_id) AS agent_visit_uv
    FROM agent_visit v
    LEFT ANTI JOIN internal i ON i.user_id = v.user_id
    GROUP BY v.stat_date, v.end_type
    GROUPING SETS ((v.stat_date, v.end_type), (v.stat_date))
),
-- 4. Agent 付费墙曝光用户（Agent 支付漏斗日报；本表 App 含未知端，DW-10）
expose AS (
    SELECT p_date AS stat_date,
           CASE platform_group WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' WHEN 'UNKNOWN' THEN '未知' ELSE '总体' END AS end_type,
           paywall_expose_uv
    FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND agent_user_type = '汇总' AND sub_status = '汇总'
)
-- 5. 同日同端相除（多天看时先合计分子分母再相除）
SELECT e.stat_date, e.end_type, e.paywall_expose_uv, v.agent_visit_uv,
       e.paywall_expose_uv / NULLIF(v.agent_visit_uv, 0) AS paywall_reach_rate
FROM expose e
LEFT JOIN visit_cnt v ON v.stat_date = e.stat_date AND v.end_type = e.end_type
ORDER BY e.stat_date, e.end_type;

-- ===== q005（含导航栏点击）=====
-- Agent 访问用户按 DS 2026-12-03 口径自算（数仓日报 agent_visit_uv 只认 Web 的 agent 页，数仓待办 DW-35）
WITH
-- 1. 当日访问 Agent 的登录用户：Web 浏览 agent / motion / marketing-studio；App 浏览 agentV2Chat（新版）/ aiAgentChat（旧版），或导航栏点 Agent 标签
agent_visit AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND NULLIF(TRIM(uid),'') IS NOT NULL
      AND (   (event_id = 'page_view' AND UPPER(platform_type) = 'WEB'
               AND LOWER(page_name) IN ('agent','motion','marketing-studio'))
           OR (event_id = 'page_view' AND COALESCE(UPPER(platform_type),'') <> 'WEB'
               AND page_name IN ('agentV2Chat','aiAgentChat'))
           -- 导航栏点 Agent 标签（DS 2026-12-03；11 月只在 App 出现）
           OR (event_id = 'navigation_bar_click' AND GET_JSON_OBJECT(properties,'$.button_name') = 'tab_agent'))
),
-- 2. 内部账号（任一规则命中即剔除，同 Agent 日报）
internal AS (
    SELECT user_id
    FROM mc_prd.dim_pollo_user_account_dfp
    WHERE p_date = '${end_date}'
      AND (is_internal_account = 1 OR is_internal_user_da = 1)
),
-- 3. Agent 访问用户：各端一行，总体一行（跨端去重）
visit_cnt AS (
    SELECT v.stat_date, COALESCE(v.end_type, '总体') AS end_type, COUNT(DISTINCT v.user_id) AS agent_visit_uv
    FROM agent_visit v
    LEFT ANTI JOIN internal i ON i.user_id = v.user_id
    GROUP BY v.stat_date, v.end_type
    GROUPING SETS ((v.stat_date, v.end_type), (v.stat_date))
),
-- 4. Agent 使用用户（发过消息，Agent 创作漏斗日报，新旧两版都算）
msg AS (
    SELECT p_date AS stat_date,
           CASE platform_group WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' WHEN 'UNKNOWN' THEN '未知' ELSE '总体' END AS end_type,
           msg_uv
    FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'
)
-- 5. 同日同端相除（多天看时先合计分子分母再相除）
SELECT m.stat_date, m.end_type, m.msg_uv, v.agent_visit_uv,
       m.msg_uv / NULLIF(v.agent_visit_uv, 0) AS msg_rate
FROM msg m
LEFT JOIN visit_cnt v ON v.stat_date = m.stat_date AND v.end_type = m.end_type
ORDER BY m.stat_date, m.end_type;

-- ===== 导航栏点击分布 =====
-- 11/30 导航栏 Agent 标签点击：各端人数，以及其中当天没有 Agent 页面浏览的人
WITH nav AS (
    SELECT DISTINCT CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web' WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App' ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id, page_name
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date = '20261130' AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id = 'navigation_bar_click' AND GET_JSON_OBJECT(properties,'$.button_name') = 'tab_agent'
      AND NULLIF(TRIM(uid),'') IS NOT NULL
),
pv AS (
    SELECT DISTINCT CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web' WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App' ELSE '未知' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date = '20261130' AND TO_CHAR(event_time,'yyyymmdd') = p_date AND event_id = 'page_view'
      AND NULLIF(TRIM(uid),'') IS NOT NULL
      AND (   (UPPER(platform_type) = 'WEB' AND LOWER(page_name) IN ('agent','motion','marketing-studio'))
           OR (COALESCE(UPPER(platform_type),'') <> 'WEB' AND page_name IN ('agentV2Chat','aiAgentChat')))
)
SELECT n.end_type, COUNT(DISTINCT n.user_id) AS nav_uv,
       COUNT(DISTINCT IF(p.user_id IS NULL, n.user_id, NULL)) AS nav_only_uv
FROM nav n LEFT JOIN pv p ON p.end_type = n.end_type AND p.user_id = n.user_id
GROUP BY n.end_type;
