-- Section 15 用户域指标卡全览：每张卡一段 SQL（2026-12-01 生产实跑）
-- 参数：start_date = end_date = 20261031；snapshot_date = 20261130（画像快照）；as_of_date = 20261201；
--       period_start / period_end = 20261001 / 20261031（新客登录DAU的期间新）
-- 第二轮（DS 2026-12-01 回复后）：M-USR-004 改为埋点人群 + 参考新老口径；DIM-USER-ATTR 为用户属性维度分布（同日快照）
-- 结果：section15_user_metric_cards_result.json；CHK 段为对照，不是指标口径

-- ===== M-USR-001 =====
-- 1. 画像快照里注册日落在统计期的已注册用户，排除内部用户，按注册端分 Web / App
WITH signup AS (
    SELECT TO_CHAR(register_date,'yyyymmdd') AS stat_date,
           CASE WHEN reg_platform = 'WEB' THEN 'Web' ELSE 'App' END AS end_type,
           user_id
    FROM mc_prd.ads_pollo_user_profile_dfp
    WHERE p_date = '${snapshot_date}'                      -- 画像快照：日常用昨日
      AND is_registered = 1
      AND COALESCE(is_internal_user_da, 0) <> 1
      AND TO_CHAR(register_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
)
-- 2. 分端与总体（一个用户只有一个注册端，总体 = Web + App）
SELECT stat_date, end_type, COUNT(DISTINCT user_id) AS signup_uv FROM signup GROUP BY stat_date, end_type
UNION ALL
SELECT stat_date, '总体', COUNT(DISTINCT user_id) FROM signup GROUP BY stat_date
ORDER BY stat_date, end_type;

-- ===== M-USR-002 =====
SELECT p_date AS stat_date,
       CASE client_type WHEN '汇总' THEN '总体' ELSE client_type END AS end_type,
       SUM(dau) AS visitor_uv
    FROM mc_prd.ads_pollo_user_active_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND client_type IN ('汇总', 'WEB', 'APP')            -- 不重叠的一组端；总体取汇总行
      AND country = '汇总'
      AND borderline_tag = '汇总'
GROUP BY p_date, client_type
ORDER BY stat_date, end_type;

-- ===== M-USR-003 =====
-- DS 2026-12-02：分母改为埋点表当日访客UV，剔 MCP 程序调用和机器访客
WITH
-- 1. 当日访客（埋点表，anon_id 去重；事件日 = 分区日；剔除 MCP 程序调用和机器访客）
visitor AS (
    SELECT DISTINCT TO_CHAR(e.event_time,'yyyymmdd') AS stat_date,
           CASE WHEN LOWER(e.platform_type) = 'web' THEN 'Web' ELSE 'App' END AS end_type,
           CAST(e.anon_id AS STRING) AS anon_id
    FROM mc_prd.ods_pollo_log_event_dip e
    LEFT ANTI JOIN mc_prd.dwd_pollo_behavior_bot_visitor_dip b
      ON b.p_date = e.p_date
     AND b.anon_id = TRIM(e.anon_id)
     AND b.platform_type = UPPER(TRIM(e.platform_type))
    WHERE e.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(e.event_time,'yyyymmdd') = e.p_date
      AND e.event_id IS NOT NULL
      AND e.event_id <> 'mcp_tool_call'
      AND e.anon_id IS NOT NULL
      AND e.anon_id <> ''
),
visitor_cnt AS (
    SELECT stat_date, end_type, COUNT(DISTINCT anon_id) AS visitor_uv FROM visitor GROUP BY stat_date, end_type
    UNION ALL
    SELECT stat_date, '总体' AS end_type, COUNT(DISTINCT anon_id) AS visitor_uv FROM visitor GROUP BY stat_date
),
-- 2. 当日注册用户（画像快照，排除内部用户）
signup AS (
    SELECT TO_CHAR(register_date,'yyyymmdd') AS stat_date,
           CASE WHEN reg_platform = 'WEB' THEN 'Web' ELSE 'App' END AS end_type,
           user_id
    FROM mc_prd.ads_pollo_user_profile_dfp
    WHERE p_date = '${snapshot_date}'
      AND is_registered = 1
      AND COALESCE(is_internal_user_da, 0) <> 1
      AND TO_CHAR(register_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
),
signup_cnt AS (
    SELECT stat_date, end_type, COUNT(DISTINCT user_id) AS signup_uv FROM signup GROUP BY stat_date, end_type
    UNION ALL
    SELECT stat_date, '总体' AS end_type, COUNT(DISTINCT user_id) AS signup_uv FROM signup GROUP BY stat_date
)
-- 3. 同日同端相除
SELECT v.stat_date, v.end_type, s.signup_uv, v.visitor_uv,
       s.signup_uv / NULLIF(v.visitor_uv, 0) AS visitor_signup_rate
FROM visitor_cnt v
LEFT JOIN signup_cnt s ON s.stat_date = v.stat_date AND s.end_type = v.end_type
ORDER BY v.stat_date, v.end_type;

-- ===== M-USR-004 =====
-- 1. 当天有有效埋点的登录账号（同注册访问UV）
WITH login_day AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN LOWER(platform_type) = 'web' THEN 'Web' ELSE 'App' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id IS NOT NULL
      AND uid IS NOT NULL AND uid <> ''
),
-- 2. 注册日（画像快照；已注册 = 有 email）
signup AS (
    SELECT user_id, TO_CHAR(register_date,'yyyymmdd') AS signup_date
    FROM mc_prd.ads_pollo_user_profile_dfp
    WHERE p_date = '${snapshot_date}'
      AND is_registered = 1
),
-- 3. 新老标签：注册日 >= 截止日为新用户；当日新的截止日 = 行为日，期间新的截止日 = 期间起
tagged AS (
    SELECT a.stat_date, a.end_type, a.user_id,
           CASE WHEN s.signup_date IS NULL THEN '未识别用户'
                WHEN s.signup_date < a.stat_date THEN '老用户' ELSE '新用户' END AS day_tag,
           CASE WHEN s.signup_date IS NULL THEN '未识别用户'
                WHEN s.signup_date < '${period_start}' THEN '老用户' ELSE '新用户' END AS period_tag
    FROM login_day a
    LEFT JOIN signup s ON s.user_id = a.user_id
)
-- 4. 分端，再加跨端去重的总体
SELECT stat_date, end_type,
       COUNT(DISTINCT IF(day_tag = '新用户', user_id, NULL)) AS day_new_login_uv,
       COUNT(DISTINCT IF(period_tag = '新用户', user_id, NULL)) AS period_new_login_uv,
       COUNT(DISTINCT IF(day_tag = '未识别用户', user_id, NULL)) AS unidentified_uv
FROM tagged GROUP BY stat_date, end_type
UNION ALL
SELECT stat_date, '总体',
       COUNT(DISTINCT IF(day_tag = '新用户', user_id, NULL)),
       COUNT(DISTINCT IF(period_tag = '新用户', user_id, NULL)),
       COUNT(DISTINCT IF(day_tag = '未识别用户', user_id, NULL))
FROM tagged GROUP BY stat_date
ORDER BY stat_date, end_type;

-- ===== M-USR-005 =====
SELECT p_date AS stat_date,
       CASE client_type WHEN '汇总' THEN '总体' ELSE client_type END AS end_type,
       SUM(mau) AS rolling_30d_visitor_active
    FROM mc_prd.ads_pollo_user_active_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND client_type IN ('汇总', 'WEB', 'APP')            -- 不重叠的一组端；总体取汇总行
      AND country = '汇总'
      AND borderline_tag = '汇总'
GROUP BY p_date, client_type
ORDER BY stat_date, end_type;

-- ===== M-USR-006 =====
SELECT p_date AS stat_date,
       CASE client_type WHEN '汇总' THEN '总体' ELSE client_type END AS end_type,
       SUM(subscribed_active_user_cnt) AS subscribed_active_uv
    FROM mc_prd.ads_pollo_user_active_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND client_type IN ('汇总', 'WEB', 'APP')            -- 不重叠的一组端；总体取汇总行
      AND country = '汇总'
      AND borderline_tag = '汇总'
GROUP BY p_date, client_type
ORDER BY stat_date, end_type;

-- ===== M-USR-007 =====
-- 留存窗口未满时返回 NULL：统计日 + N 须 <= 昨日
SELECT p_date AS stat_date,
       CASE client_type WHEN '汇总' THEN '总体' ELSE client_type END AS end_type,
       SUM(dau) AS visitor_uv,
       IF(p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd'), SUM(retain_1d) / SUM(dau), NULL) AS d1_retention,
       IF(p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -4, 'dd'),'yyyymmdd'), SUM(retain_3d) / SUM(dau), NULL) AS d3_retention,
       IF(p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -8, 'dd'),'yyyymmdd'), SUM(retain_7d) / SUM(dau), NULL) AS d7_retention
    FROM mc_prd.ads_pollo_user_active_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND client_type IN ('汇总', 'WEB', 'APP')            -- 不重叠的一组端；总体取汇总行
      AND country = '汇总'
      AND borderline_tag = '汇总'
GROUP BY p_date, client_type
ORDER BY stat_date, end_type;

-- ===== M-USR-008 =====
-- 1. 每天每端有有效埋点的登录账号
WITH login_day AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN LOWER(platform_type) = 'web' THEN 'Web' ELSE 'App' END AS end_type,
           CAST(uid AS STRING) AS uid
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date          -- 事件日 = 分区日，晚到其他分区的事件不计
      AND event_id IS NOT NULL
      AND uid IS NOT NULL AND uid <> ''
)
-- 2. 分端，再加跨端去重的总体（同一人当天两端都来只算 1）
SELECT stat_date, end_type, COUNT(DISTINCT uid) AS login_visit_uv FROM login_day GROUP BY stat_date, end_type
UNION ALL
SELECT stat_date, '总体', COUNT(DISTINCT uid) FROM login_day GROUP BY stat_date
ORDER BY stat_date, end_type;

-- ===== M-USR-009 =====
SELECT p_date AS stat_date,
       CASE client_type WHEN '汇总' THEN '总体' ELSE client_type END AS end_type,
       SUM(login_visitor_cnt) AS login_visitor_uv,
       SUM(dau) AS visitor_uv,
       SUM(login_visitor_cnt) / NULLIF(SUM(dau), 0) AS visitor_login_share
    FROM mc_prd.ads_pollo_user_active_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND client_type IN ('汇总', 'WEB', 'APP')            -- 不重叠的一组端；总体取汇总行
      AND country = '汇总'
      AND borderline_tag = '汇总'
GROUP BY p_date, client_type
ORDER BY stat_date, end_type;

-- ===== M-USR-010 =====
-- 1. 每天每端有有效埋点的登录账号（基期日到基期日 + 7）
WITH login_day AS (
    SELECT DISTINCT TO_DATE(TO_CHAR(event_time,'yyyymmdd'),'yyyymmdd') AS stat_date,
           CASE WHEN LOWER(platform_type) = 'web' THEN 'Web' ELSE 'App' END AS end_type,
           CAST(uid AS STRING) AS uid
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND TO_CHAR(DATEADD(TO_DATE('${end_date}','yyyymmdd'), 7, 'dd'),'yyyymmdd')
      AND TO_CHAR(event_time,'yyyymmdd') = p_date          -- 与注册访问UV同一规则，基期人数一致
      AND event_id IS NOT NULL
      AND uid IS NOT NULL AND uid <> ''
),
-- 2. 分端行 + 总体行（总体不拆端，只要求同一账号）
by_end AS (
    SELECT stat_date, end_type, uid FROM login_day
    UNION
    SELECT stat_date, '总体', uid FROM login_day
),
-- 3. 基期账号第 1/3/7 天是否同端再来
cohort AS (
    SELECT b.stat_date, b.end_type, b.uid,
           MAX(IF(DATEDIFF(r.stat_date, b.stat_date, 'dd') = 1, 1, 0)) AS back_d1,
           MAX(IF(DATEDIFF(r.stat_date, b.stat_date, 'dd') = 3, 1, 0)) AS back_d3,
           MAX(IF(DATEDIFF(r.stat_date, b.stat_date, 'dd') = 7, 1, 0)) AS back_d7
    FROM by_end b
    LEFT JOIN by_end r
      ON r.uid = b.uid AND r.end_type = b.end_type
     AND DATEDIFF(r.stat_date, b.stat_date, 'dd') IN (1, 3, 7)
    WHERE TO_CHAR(b.stat_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
    GROUP BY b.stat_date, b.end_type, b.uid
)
-- 4. 留存率；窗口未满返回 NULL
SELECT TO_CHAR(stat_date,'yyyymmdd') AS stat_date, end_type,
       COUNT(1) AS login_uv,
       IF(DATEADD(stat_date, 1, 'dd') <= DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -1, 'dd'), SUM(back_d1) / COUNT(1), NULL) AS d1_retention,
       IF(DATEADD(stat_date, 3, 'dd') <= DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -1, 'dd'), SUM(back_d3) / COUNT(1), NULL) AS d3_retention,
       IF(DATEADD(stat_date, 7, 'dd') <= DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -1, 'dd'), SUM(back_d7) / COUNT(1), NULL) AS d7_retention
FROM cohort
GROUP BY stat_date, end_type
ORDER BY stat_date, end_type;

-- ===== CHK-USR-010-retention-table =====
SELECT p_date AS stat_date, client_type, SUM(active_cnt) AS active_cnt,
       SUM(retain_1d) / SUM(active_cnt) AS d1, SUM(retain_3d) / SUM(active_cnt) AS d3, SUM(retain_7d) / SUM(active_cnt) AS d7
FROM mc_prd.ads_pollo_user_retention_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND user_group = 'register' AND retain_type = 'point'
  AND client_type IN ('汇总', 'WEB', 'APP') AND country = '汇总' AND borderline_tag = '汇总'
GROUP BY p_date, client_type
ORDER BY stat_date, client_type;

-- ===== DIM-USER-ATTR =====
-- 1. 当天有有效埋点的登录账号
WITH login_user AS (
    SELECT DISTINCT CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date = '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id IS NOT NULL
      AND uid IS NOT NULL AND uid <> ''
),
-- 2. 关联行为日当天的画像快照，把每个属性转成标签（没关联上的记未识别用户）
attr AS (
    SELECT l.user_id,
           CASE WHEN p.user_id IS NULL THEN '未识别用户' WHEN p.is_borderline_user = 1 THEN '擦边用户' ELSE '非擦边用户' END AS borderline,
           COALESCE(p.creation_tier_30d_dashboard, IF(p.user_id IS NULL, '未识别用户', '空')) AS creation_tier,
           COALESCE(p.pay_gmv_30d_label, IF(p.user_id IS NULL, '未识别用户', '空')) AS pay_tier,
           COALESCE(p.country_tier, IF(p.user_id IS NULL, '未识别用户', '空')) AS country_tier,
           COALESCE(p.acquisition_channel_class, IF(p.user_id IS NULL, '未识别用户', '空')) AS channel_class,
           COALESCE(p.lifecycle_stage, IF(p.user_id IS NULL, '未识别用户', '空')) AS lifecycle,
           CASE WHEN p.user_id IS NULL THEN '未识别用户' WHEN p.is_subscribed_now = 1 THEN '在订' ELSE '未在订' END AS subscribed,
           COALESCE(p.current_plan_tier, IF(p.user_id IS NULL, '未识别用户', '空')) AS plan_tier,
           COALESCE(p.current_billing_period, IF(p.user_id IS NULL, '未识别用户', '空')) AS billing_period,
           CASE WHEN p.user_id IS NULL THEN '未识别用户' WHEN p.lifetime_pay_cnt > 0 THEN '付费过' ELSE '未付费过' END AS ever_paid,
           COALESCE(p.reg_platform, IF(p.user_id IS NULL, '未识别用户', '空')) AS reg_platform
    FROM login_user l
    LEFT JOIN mc_prd.ads_pollo_user_profile_dfp p
      ON p.user_id = l.user_id AND p.p_date = '${end_date}'
)
-- 3. 每个属性各自分组计数
SELECT '用户擦边标记' AS dim, borderline AS v, COUNT(1) AS login_uv FROM attr GROUP BY borderline
UNION ALL SELECT '近30日创作次数分层', creation_tier, COUNT(1) FROM attr GROUP BY creation_tier
UNION ALL SELECT '近30日付费分层', pay_tier, COUNT(1) FROM attr GROUP BY pay_tier
UNION ALL SELECT '注册国家分层', country_tier, COUNT(1) FROM attr GROUP BY country_tier
UNION ALL SELECT '获客一级渠道', channel_class, COUNT(1) FROM attr GROUP BY channel_class
UNION ALL SELECT '生命周期阶段', lifecycle, COUNT(1) FROM attr GROUP BY lifecycle
UNION ALL SELECT '是否在订', subscribed, COUNT(1) FROM attr GROUP BY subscribed
UNION ALL SELECT '当前订阅档位', plan_tier, COUNT(1) FROM attr GROUP BY plan_tier
UNION ALL SELECT '当前计费周期', billing_period, COUNT(1) FROM attr GROUP BY billing_period
UNION ALL SELECT '是否付费过', ever_paid, COUNT(1) FROM attr GROUP BY ever_paid
UNION ALL SELECT '注册端', reg_platform, COUNT(1) FROM attr GROUP BY reg_platform;

-- ===== CHK-DIM-tier-vs-paywall =====
-- 对照：付费墙日表自带的近30日创作分层 vs 画像表同日快照（同一批活跃用户）
SELECT w.creation_cnt_30d_label, p.creation_tier_30d_dashboard, COUNT(DISTINCT w.user_id) AS n
FROM mc_prd.ads_pollo_transaction_paywall_user_daily_dip w
LEFT JOIN mc_prd.ads_pollo_user_profile_dfp p ON p.user_id = w.user_id AND p.p_date = '${end_date}'
WHERE w.p_date = '${end_date}' AND w.is_active = 1
GROUP BY w.creation_cnt_30d_label, p.creation_tier_30d_dashboard
ORDER BY n DESC;

-- ===== DIM-WEB-CLIENT =====
-- DS 2026-12-02：Web 子端两边各算（shared_cte.web_client）
WITH
-- Web 子端（D-024，DS 2026-12-02）：逐事件判 PC / H5，一人当天用过哪种就记哪种，两种都用过两边各算一次；Web、总体按人去重只算一次
-- client_type：web 记 PC，h5 记 H5，mcp（小组件）不算子端；2026-11-05 中午前为空，按映射表用机型、系统近似（移动系统和 iPad 记 H5，桌面系统记 PC）
web_client AS (
  SELECT DISTINCT TO_CHAR(e.event_time,'yyyymmdd') AS stat_date,
         e.uid, e.anon_id,
         COALESCE(mc.code, mm.code, mo.code, 'UNKNOWN') AS web_client_type
  FROM mc_prd.ods_pollo_log_event_dip e
  LEFT JOIN mc_prd.dim_pollo_common_enum_map_nfn mc
    ON mc.source_system = 'TRACKING_CLIENT_TYPE' AND mc.source_value = NULLIF(LOWER(TRIM(e.client_type)),'')
  LEFT JOIN mc_prd.dim_pollo_common_enum_map_nfn mm
    ON NULLIF(LOWER(TRIM(e.client_type)),'') IS NULL AND mm.source_system = 'TRACKING_MODEL' AND mm.source_value = NULLIF(LOWER(TRIM(e.model)),'')
  LEFT JOIN mc_prd.dim_pollo_common_enum_map_nfn mo
    ON NULLIF(LOWER(TRIM(e.client_type)),'') IS NULL AND mo.source_system = 'TRACKING_OS' AND mo.source_value = NULLIF(LOWER(TRIM(e.os)),'')
  WHERE e.p_date BETWEEN '${start_date}' AND '${end_date}'
    AND TO_CHAR(e.event_time,'yyyymmdd') = e.p_date
    AND UPPER(TRIM(e.platform_type)) = 'WEB'
    AND e.event_id IS NOT NULL
    AND e.event_id <> 'mcp_tool_call'
),
-- 按子端统计：两种都用过的人两边各算；Web 合计按人去重
by_type AS (
    SELECT stat_date, web_client_type,
           COUNT(DISTINCT anon_id) AS visitor_uv,
           COUNT(DISTINCT NULLIF(TRIM(uid),'')) AS login_uv
    FROM web_client
    GROUP BY stat_date, web_client_type
    UNION ALL
    SELECT stat_date, 'Web合计' AS web_client_type,
           COUNT(DISTINCT anon_id) AS visitor_uv,
           COUNT(DISTINCT NULLIF(TRIM(uid),'')) AS login_uv
    FROM web_client
    GROUP BY stat_date
)
SELECT * FROM by_type ORDER BY stat_date, web_client_type
;

-- ===== DIM-WEB-CLIENT（12-02 定稿：剔机器访客与 MCP 程序调用）=====
WITH
-- Web 子端（D-024，DS 2026-12-02）：逐事件判 PC / H5，一人当天用过哪种就记哪种，两种都用过两边各算一次；Web、总体按人去重只算一次
-- client_type：web 记 PC，h5 记 H5，mcp（小组件）不算子端；2026-11-05 中午前为空，按映射表用机型、系统近似（移动系统和 iPad 记 H5，桌面系统记 PC）
web_client AS (
  SELECT DISTINCT TO_CHAR(e.event_time,'yyyymmdd') AS stat_date,
         e.uid, e.anon_id,
         COALESCE(mc.code, mm.code, mo.code, 'UNKNOWN') AS web_client_type
  FROM mc_prd.ods_pollo_log_event_dip e
  LEFT ANTI JOIN mc_prd.dwd_pollo_behavior_bot_visitor_dip b   -- 剔机器访客（数仓 R34）
    ON b.p_date = e.p_date AND b.anon_id = TRIM(e.anon_id) AND b.platform_type = 'WEB'
  LEFT JOIN mc_prd.dim_pollo_common_enum_map_nfn mc
    ON mc.enum_type = 'WEB_CLIENT_TYPE' AND mc.source_system = 'TRACKING_CLIENT_TYPE' AND mc.source_value = NULLIF(LOWER(TRIM(e.client_type)),'')
  LEFT JOIN mc_prd.dim_pollo_common_enum_map_nfn mm
    ON NULLIF(LOWER(TRIM(e.client_type)),'') IS NULL AND mm.enum_type = 'WEB_CLIENT_TYPE' AND mm.source_system = 'TRACKING_MODEL' AND mm.source_value = NULLIF(LOWER(TRIM(e.model)),'')
  LEFT JOIN mc_prd.dim_pollo_common_enum_map_nfn mo
    ON NULLIF(LOWER(TRIM(e.client_type)),'') IS NULL AND mo.enum_type = 'WEB_CLIENT_TYPE' AND mo.source_system = 'TRACKING_OS' AND mo.source_value = NULLIF(LOWER(TRIM(e.os)),'')
  WHERE e.p_date BETWEEN '${start_date}' AND '${end_date}'
    AND TO_CHAR(e.event_time,'yyyymmdd') = e.p_date
    AND UPPER(TRIM(e.platform_type)) = 'WEB'
    AND e.event_id IS NOT NULL
    AND e.event_id <> 'mcp_tool_call'
),
-- 按子端统计：两种都用过的人两边各算；Web 合计按人去重
by_type AS (
    SELECT stat_date, web_client_type,
           COUNT(DISTINCT anon_id) AS visitor_uv,
           COUNT(DISTINCT NULLIF(TRIM(uid),'')) AS login_uv
    FROM web_client
    GROUP BY stat_date, web_client_type
    UNION ALL
    SELECT stat_date, 'Web合计' AS web_client_type,
           COUNT(DISTINCT anon_id) AS visitor_uv,
           COUNT(DISTINCT NULLIF(TRIM(uid),'')) AS login_uv
    FROM web_client
    GROUP BY stat_date
)
SELECT * FROM by_type ORDER BY stat_date, web_client_type
;

-- ===== CHK-SUBEND-ATTR 创作任务子端 =====
SELECT web_client_type, COUNT(DISTINCT task_id) AS task_cnt
FROM mc_prd.dwd_pollo_creation_task_web_client_dip
WHERE p_date = '20261130' AND platform_type = 'WEB'
GROUP BY web_client_type
;

-- ===== CHK-SUBEND-ATTR 创作者子端数 =====
-- 11/30 Web 创作用户：当天任务分布在几种子端
WITH t AS (
    SELECT k.user_id, w.web_client_type
    FROM mc_prd.dwd_pollo_creation_task_dip k
    JOIN mc_prd.dwd_pollo_creation_task_web_client_dip w ON w.task_id = k.record_id AND w.p_date = '20261130'
    WHERE k.p_date = '20261130' AND k.platform_type = 'WEB' AND k.is_valid_task = 1 AND w.web_client_type IN ('PC','H5')
)
SELECT n, COUNT(*) AS user_cnt FROM (SELECT user_id, COUNT(DISTINCT web_client_type) AS n FROM t GROUP BY user_id) x GROUP BY n
;

-- ===== CHK-SUBEND-ATTR 订单子端 =====
-- 11/30 Web 有效订单：数仓按人当天子端 vs 支付前当天最后一次付费墙提交的子端
WITH o AS (
    SELECT payment_id, CAST(user_id AS STRING) AS user_id, pay_time, amount_received_usd
    FROM mc_prd.dwd_pollo_transaction_order_dip
    WHERE p_date = '20261130' AND is_valid_order = 1 AND pay_time IS NOT NULL AND UPPER(pay_platform) = 'WEB'
),
sub AS (
    SELECT o.payment_id, MAX_BY(e.web_client_type, e.event_time) AS submit_client
    FROM o
    JOIN mc_prd.dwd_pollo_behavior_paywall_event_dip e
      ON e.uid = o.user_id AND e.p_date = '20261130' AND e.event_date = '20261130'
     AND e.platform_type = 'WEB' AND e.event_step IN ('SUBMIT','BILLING') AND e.event_time <= o.pay_time
    GROUP BY o.payment_id
),
uday AS (
    SELECT uid, web_client_type AS user_client
    FROM mc_prd.dwd_pollo_behavior_user_active_dip
    WHERE p_date = '20261130' AND platform_type = 'WEB'
),
both_users AS (
    SELECT uid FROM (
        SELECT TRIM(uid) AS uid, COUNT(DISTINCT LOWER(TRIM(client_type))) AS n
        FROM mc_prd.ods_pollo_log_event_dip
        WHERE p_date = '20261130' AND TO_CHAR(event_time,'yyyymmdd') = p_date AND UPPER(TRIM(platform_type)) = 'WEB'
          AND NULLIF(TRIM(uid),'') IS NOT NULL AND LOWER(TRIM(client_type)) IN ('web','h5')
        GROUP BY TRIM(uid)
    ) x WHERE n = 2
)
SELECT COALESCE(u.user_client,'无访问') AS user_client,
       COALESCE(s.submit_client,'无提交') AS submit_client,
       IF(b.uid IS NULL, 0, 1) AS used_both,
       COUNT(*) AS order_cnt, SUM(o.amount_received_usd) AS gmv_usd
FROM o
LEFT JOIN sub s ON s.payment_id = o.payment_id
LEFT JOIN uday u ON u.uid = o.user_id
LEFT JOIN both_users b ON b.uid = o.user_id
GROUP BY COALESCE(u.user_client,'无访问'), COALESCE(s.submit_client,'无提交'), IF(b.uid IS NULL, 0, 1)
ORDER BY order_cnt DESC
;

-- ===== DIM-WEB-CLIENT-ORDER（DS 12-02 选 A）=====
WITH
-- Web 子端（D-024，DS 2026-12-02）：逐事件判 PC / H5，一人当天用过哪种就记哪种，两种都用过两边各算一次；Web、总体按人去重只算一次
-- client_type：web 记 PC，h5 记 H5，mcp（小组件）不算子端；2026-11-05 中午前为空，按映射表用机型、系统近似（移动系统和 iPad 记 H5，桌面系统记 PC）
web_client AS (
  SELECT DISTINCT TO_CHAR(e.event_time,'yyyymmdd') AS stat_date,
         e.uid, e.anon_id,
         COALESCE(mc.code, mm.code, mo.code, 'UNKNOWN') AS web_client_type
  FROM mc_prd.ods_pollo_log_event_dip e
  LEFT ANTI JOIN mc_prd.dwd_pollo_behavior_bot_visitor_dip b   -- 剔机器访客（数仓 R34）
    ON b.p_date = e.p_date AND b.anon_id = TRIM(e.anon_id) AND b.platform_type = 'WEB'
  LEFT JOIN mc_prd.dim_pollo_common_enum_map_nfn mc
    ON mc.enum_type = 'WEB_CLIENT_TYPE' AND mc.source_system = 'TRACKING_CLIENT_TYPE' AND mc.source_value = NULLIF(LOWER(TRIM(e.client_type)),'')
  LEFT JOIN mc_prd.dim_pollo_common_enum_map_nfn mm
    ON NULLIF(LOWER(TRIM(e.client_type)),'') IS NULL AND mm.enum_type = 'WEB_CLIENT_TYPE' AND mm.source_system = 'TRACKING_MODEL' AND mm.source_value = NULLIF(LOWER(TRIM(e.model)),'')
  LEFT JOIN mc_prd.dim_pollo_common_enum_map_nfn mo
    ON NULLIF(LOWER(TRIM(e.client_type)),'') IS NULL AND mo.enum_type = 'WEB_CLIENT_TYPE' AND mo.source_system = 'TRACKING_OS' AND mo.source_value = NULLIF(LOWER(TRIM(e.os)),'')
  WHERE e.p_date BETWEEN '${start_date}' AND '${end_date}'
    AND TO_CHAR(e.event_time,'yyyymmdd') = e.p_date
    AND UPPER(TRIM(e.platform_type)) = 'WEB'
    AND e.event_id IS NOT NULL
    AND e.event_id <> 'mcp_tool_call'
),
-- 订单 Web 子端（D-024，DS 2026-12-02 选 A）：每笔 Web 订单只落一个子端，PC + H5 + UNKNOWN = Web
-- 先看支付前、同一天最后一次 Web 付费墙提交（sub_submit / refresh_billing_click）的子端；
-- 没有提交时，用户当天在 Web 只用过一种子端就取它，否则记 UNKNOWN（当天无访问的自动续订等也记 UNKNOWN）
-- 依赖 shared_cte.web_client（同一 start_date ~ end_date）
order_web_client AS (
  SELECT o.payment_id,
         COALESCE(s.submit_client, IF(u.n_client = 1, u.only_client, NULL), 'UNKNOWN') AS web_client_type
  FROM (
    SELECT payment_id, CAST(user_id AS STRING) AS user_id, pay_time, TO_CHAR(pay_date,'yyyymmdd') AS pay_ymd
    FROM mc_prd.dwd_pollo_transaction_order_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_order = 1
      AND pay_time IS NOT NULL
      AND UPPER(pay_platform) = 'WEB'
  ) o
  LEFT JOIN (
    SELECT o2.payment_id, MAX_BY(e.web_client_type, e.event_time) AS submit_client
    FROM mc_prd.dwd_pollo_transaction_order_dip o2
    JOIN mc_prd.dwd_pollo_behavior_paywall_event_dip e
      ON e.uid = CAST(o2.user_id AS STRING)
     AND e.event_date = TO_CHAR(o2.pay_date,'yyyymmdd')
     AND e.event_time <= o2.pay_time
    WHERE o2.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND o2.is_valid_order = 1 AND UPPER(o2.pay_platform) = 'WEB'
      AND e.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND e.platform_type = 'WEB'
      AND e.event_step IN ('SUBMIT','BILLING')
      AND e.web_client_type IN ('PC','H5')
    GROUP BY o2.payment_id
  ) s ON s.payment_id = o.payment_id
  LEFT JOIN (
    SELECT stat_date, uid, COUNT(DISTINCT web_client_type) AS n_client, MAX(web_client_type) AS only_client
    FROM web_client
    WHERE web_client_type IN ('PC','H5') AND NULLIF(TRIM(uid),'') IS NOT NULL
    GROUP BY stat_date, uid
  ) u ON u.uid = o.user_id AND u.stat_date = o.pay_ymd
),
-- 按子端汇总 Web 订单与 GMV
order_amt AS (
  SELECT payment_id, amount_received_usd
  FROM mc_prd.dwd_pollo_transaction_order_dip
  WHERE p_date BETWEEN '${start_date}' AND '${end_date}' AND is_valid_order = 1 AND pay_time IS NOT NULL AND UPPER(pay_platform) = 'WEB'
)
SELECT c.web_client_type, COUNT(DISTINCT c.payment_id) AS order_cnt, SUM(a.amount_received_usd) AS gmv_usd
FROM order_web_client c
JOIN order_amt a ON a.payment_id = c.payment_id
GROUP BY c.web_client_type;

-- ===== CHK-BOT-DAILY =====
SELECT p_date,
       COUNT(DISTINCT anon_id) AS bot_uv,
       COUNT(DISTINCT IF(is_mobile_emulator_hit = 1, anon_id, NULL)) AS emulator_uv,
       COUNT(DISTINCT IF(is_aws_ip_hit = 1, anon_id, NULL)) AS aws_ip_uv,
       COUNT(DISTINCT IF(is_headless_fingerprint_hit = 1, anon_id, NULL)) AS headless_uv
FROM mc_prd.dwd_pollo_behavior_bot_visitor_dip
WHERE p_date BETWEEN '20261001' AND '20261201'
GROUP BY p_date
ORDER BY p_date;

-- ===== CHK-BOT-DAILY Web 访客 20261120 =====
SELECT COUNT(DISTINCT anon_id) AS web_visitor_uv
FROM mc_prd.ods_pollo_log_event_dip
WHERE p_date = '20261120' AND TO_CHAR(event_time,'yyyymmdd') = p_date
  AND event_id IS NOT NULL AND event_id <> 'mcp_tool_call'
  AND anon_id IS NOT NULL AND anon_id <> '' AND LOWER(platform_type) = 'web';
