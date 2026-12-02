# 用户域指标卡全览

更新：2026-12-02（机器流量、访客注册转化率分母、Web 子端）。首版 2026-12-01。每张卡写明含义、算法、口径、时间、单位、状态、限制、实跑值和一段可运行的 SQL。SQL 都在 2026-12-01 生产实跑（取数日 2026-12-01，统计日 2026-10-31，画像快照 20261130；期间新的期间取 2026-10 整月），结果见 `L5_evals/evidence/section15_user_metric_cards_result.json`。所有指标按 Web、App、总体给。编号只在标题后的括号里。

**结论：用户域 10 个指标全部可试用，实跑值与已有证据全部对上。新增 9 个用户属性维度（擦边、近30日创作分层、近30日付费分层等），全部可试用。**

第二轮（DS 2026-12-01 回复后）改动：登录用户访问留存转为可试用；埋点表统一按“事件日 = 分区日”；注册按注册端分；新老改用你给的参考口径，活跃人群不再取付费墙日表；注册与新老统一用画像表（已校验与用户表逐账号一致）；新增用户属性维度。

## 用到的表

| 表 | 真实表名 | 用来算什么 |
|---|---|---|
| 用户活跃日表 | `ads_pollo_user_active_daily_dip` | 访客UV、滚动30日访客活跃、活跃在订用户、访客留存、访客登录占比 |
| 用户画像表 | `ads_pollo_user_profile_dfp` | 注册用户数、注册日（新老标签）、全部用户属性维度 |
| 埋点事件表 | `ods_pollo_log_event_dip` | 注册访问UV（登录账号 uid 去重）、新客登录DAU、登录用户访问留存 |

付费墙登录DAU（付费墙日表 `ads_pollo_transaction_paywall_user_daily_dip` 的 `is_active`）归支付域，只作付费墙漏斗分母，这里不重复建卡；付费墙日表的核心是支付链路，不用来区分新老。

**画像表与用户表对齐校验**：20261130 快照上，画像表 `is_registered = 1` 与用户表 `dwd_ai_video_pollo_user_dfp` 的 email 非空账号都是 31,329,384 个，逐账号比对注册判定、注册日（`register_date` 与 `date_created`）、注册端（`reg_platform` 与 `reg_source`）差异都是 0。画像表的注册属性本来就取自账号维，还多了内部用户标记和用户属性，并保留 35 天历史（用户表只留 3 天），所以统一用画像表，用户表只作对账。

## 所有指标共用的规则

| 规则 | 内容 |
|---|---|
| 泛称默认 | DAU / 日活 / 活跃用户 = 访客UV；明确要登录用户时用注册访问UV；“留存”先问访问留存还是创作留存，访问留存给访客、登录两种 |
| 用户活跃日表要钉维度 | 三个维度 `client_type`、`country`、`borderline_tag` 都要钉住，总体取 `'汇总'` 行；直接求和会放大约 9 倍 |
| 分端 | 用户活跃日表取 `WEB`、`APP` 两行（APP = iOS ∪ Android 的合并行），不能再加 IOS / ANDROID 或 WEB-PC / WEB-H5 子端行；埋点表按 `platform_type`（web 为 Web，ios / android 为 App）；画像表按注册端 `reg_platform` |
| 新老 | 注册日早于截止日为老用户，否则新用户，画像表里没有为未识别用户；当日新老的截止日 = 行为日，期间新老的截止日 = 期间起 |
| 总体不等于分端相加 | 人数类指标同一人可能两端都来：10/31 访客 Web + App = 146,967，总体 143,308；总体一律跨端去重，不用分端相加 |
| 时间 | 北京时间；分区和业务日期同时限定（`p_date = TO_CHAR(stat_date,'yyyymmdd')`，埋点表 `TO_CHAR(event_time,'yyyymmdd') = p_date`） |
| 跨天 | 日人数跨天相加是人日，不是期间去重人数 |
| 留存成熟 | 统计日 + N ≤ 昨日才出数，未成熟返回空，不填 0 |
| 画像快照 | 画像表是全量快照，日常读昨日分区；历史日期不要猜快照分区 |
| 机器流量 | 流量类指标默认剔机器访客和 MCP 程序调用，跟数仓规则，写法见下一节 |

## 机器流量剔除（DS 2026-12-02）

**原则**：所有流量类指标默认剔除机器流量。规则跟数仓走，知识库不自定。数仓有两条规则，看板、经营日报、留存都按它们处理：

| 类型 | 数仓规则 | 判定条件 | 影响哪些指标 |
|---|---|---|---|
| 机器访客 | R34，只在 `dwd_pollo_behavior_bot_visitor_dip` 判定，一行 = 分区日 × 访客 `anon_id` × 端 | 目前只判 Web。同一访客当天同时满足：① 没有任何登录（带 uid 的）埋点；② 没有提交创作；③ 访客账号是当天新建的；④ 至少一条美国 IP 的埋点命中以下任一特征：模拟手机（屏幕 375×812 且时区 UTC+8）、AWS 机房 IP、无头浏览器（Chrome + Linux + 时区 UTC+0 + 屏幕 800×600 或 1280×1280） | 只影响访客口径（`anon_id`）。机器访客从不登录，登录口径不受影响 |
| MCP 程序调用 | R33 | 事件 `mcp_tool_call`（11-18 起出现，标 web 端，不带 `anon_id`），是程序调用，不算活跃 | 访客口径和登录口径都要剔 |

**哪些表已经剔好了**：用户活跃日表（访客UV、访客留存、访客登录占比、滚动30日访客活跃等）在数仓里已剔除，直接用，不用再处理；11-24 上线，历史回刷到 08-01。

**自己读埋点表时要加**：

```sql
FROM mc_prd.ods_pollo_log_event_dip e
-- 剔机器访客（数仓 R34）：只在按访客 anon_id 计数时需要
LEFT ANTI JOIN mc_prd.dwd_pollo_behavior_bot_visitor_dip b
  ON b.p_date = e.p_date
 AND b.anon_id = TRIM(e.anon_id)
 AND b.platform_type = UPPER(TRIM(e.platform_type))
WHERE e.p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(e.event_time,'yyyymmdd') = e.p_date
  AND e.event_id IS NOT NULL
  -- 剔 MCP 程序调用（数仓 R33）：访客、登录口径都要
  AND e.event_id <> 'mcp_tool_call'
```

本页已按这个写法改好的：访客注册转化率的分母、注册访问UV、新客登录DAU、登录用户访问留存、Web 子端；创作域渗透率的分母同步改了。

**量级**（生产实跑）：

| 日期 | 机器访客 | 占 Web 访客 | 说明 |
|---|---|---|---|
| 10 月 | 每天 290~860 | 约 0.2%~0.7% | 10/31 为 859 |
| 11/01~11/23 | 每天 2,400~6,500 | 11/20 峰值 6,487，约 5.1% | 主要是 AWS 机房 IP，11/19 起模拟手机增多 |
| 11/30 | 2,267 | 约 2.0% | |
| MCP 程序调用 | 11/30 只做了这类调用的登录用户 727 人 | 登录用户约 0.8% | 11-18 前没有，10/31 的数不受影响 |

剔除后，埋点算的 Web 访客与用户活跃日表只差 8 人（10/31 118,621 对 118,629，11/30 108,524 对 108,532），说明口径一致。

## 速览

| 指标 | 状态 | 10/31 实跑 |
|---|---|---|
| 注册用户数 | 可试用 | Web 30,014；App 6,755；总体 36,769 |
| 访客UV（DAU 默认） | 可试用 | Web 118,629；App 28,338；总体 143,308 |
| 访客注册转化率 | 可试用 | Web 25.30%；App 24.00%；总体 25.69% |
| 新客登录DAU（当日新 / 期间新） | 可试用 | 当日新 总体 36,119；10 月期间新 总体 47,472 |
| 滚动30日访客活跃数 | 可试用 | Web 2,578,872；App 474,786；总体 2,991,757 |
| 活跃在订用户数 | 可试用 | Web 8,973；App 3,354；总体 11,244 |
| 访客Dn点位留存率 | 可试用 | 总体 D1 18.71%、D3 15.43%、D7 12.66% |
| 注册访问UV（登录用户活跃） | 可试用 | Web 76,382；App 24,962；总体 96,704 |
| 访客登录占比 | 可试用 | Web 56.92%；App 80.18%；总体 60.50% |
| 登录用户Dn点位访问留存率 | 可试用 | 总体 D1 37.11%、D3 32.69%、D7 28.69% |

## 一、规模

### 注册用户数（M-USR-001）

| 项目 | 内容 |
|---|---|
| 含义 | 注册日落在统计期内的已注册用户，排除内部用户。 |
| 算法 | `COUNT(DISTINCT user_id)` |
| 口径 | 画像表昨日快照；`is_registered = 1`（= 用户表 email 非空，已逐账号校验）；`COALESCE(is_internal_user_da, 0) <> 1`；分端按注册端 `reg_platform`（WEB 为 Web，IOS / ANDROID 为 App），一个用户只有一个注册端，总体 = Web + App |
| 时间 | 注册日 `register_date`（北京时间） |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 10/31 Web 30,014；App 6,755；总体 36,769（与 11-25 证据、活跃日表 `new_register_user_cnt` 一致） |
| 用户这样问也指它 | 注册数、新注册、当日注册、注册量 |

```sql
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
ORDER BY stat_date, end_type
```

### 访客UV（M-USR-002）

| 项目 | 内容 |
|---|---|
| 含义 | 当日访客数，含未登录用户。DAU、日活、活跃用户默认指它。 |
| 算法 | `SUM(dau)`（数仓已按 `anon_id` 去重，App 按 uid） |
| 口径 | 用户活跃日表；三个维度钉住；11-24 起排除美国 Web 机器流量，已回刷到 08-01 |
| 时间 | 统计日 `stat_date` |
| 单位 | 人 |
| 状态 | 可试用 |
| 限制 | 只问当日访客量时用它。访客注册转化率的分母，以及分析访客人群、需要自定义事件过滤时，用埋点表对 `anon_id` 去重，并剔除机器访客。 |
| 实跑 | 10/31 Web 118,629；App 28,338；总体 143,308 |
| 用户这样问也指它 | DAU、日活、活跃用户、活跃人数、访客数、访问UV、全量DAU |

```sql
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
ORDER BY stat_date, end_type
```

### 注册访问UV（M-USR-008）

| 项目 | 内容 |
|---|---|
| 含义 | 当天产生有效埋点的去重登录账号数，所有有效事件都算访问。用户明确要“登录用户活跃 / 登录DAU”时用它。 |
| 算法 | `COUNT(DISTINCT CAST(uid AS STRING))`，按天分组 |
| 口径 | 埋点表；`event_id`、`uid` 非空；分端按 `platform_type`；总体跨端去重 |
| 时间 | 事件时间 `event_time`（北京时间），事件日 = 分区日 |
| 单位 | 人（跨天相加为人日） |
| 状态 | 可试用 |
| 限制 | 与付费墙登录DAU 是同一口径（10/31 为 96,695，差 0.01%），属加工差异。约 0.2% 的事件晚到后续分区，按“事件日 = 分区日”不计入。 |
| 实跑 | 10/31 Web 76,382；App 24,962；总体 96,704 |
| 用户这样问也指它 | 登录DAU、登录活跃UV、登录用户活跃UV、登录用户访问UV、创作渗透分母 |

```sql
-- 1. 每天每端有有效埋点的登录账号
WITH login_day AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN LOWER(platform_type) = 'web' THEN 'Web' ELSE 'App' END AS end_type,
           CAST(uid AS STRING) AS uid
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date          -- 事件日 = 分区日，晚到其他分区的事件不计
      AND event_id IS NOT NULL
      AND event_id <> 'mcp_tool_call'
      AND uid IS NOT NULL AND uid <> ''
)
-- 2. 分端，再加跨端去重的总体（同一人当天两端都来只算 1）
SELECT stat_date, end_type, COUNT(DISTINCT uid) AS login_visit_uv FROM login_day GROUP BY stat_date, end_type
UNION ALL
SELECT stat_date, '总体', COUNT(DISTINCT uid) FROM login_day GROUP BY stat_date
ORDER BY stat_date, end_type
```

### 新客登录DAU（当日新 / 期间新）（M-USR-004）

| 项目 | 内容 |
|---|---|
| 含义 | 登录活跃用户里的新用户。当日新 = 注册日就是行为日；期间新 = 注册日不早于期间起始日。必须写明是哪一种。 |
| 算法 | `COUNT(DISTINCT uid)`，只数新老标签为“新用户”的账号 |
| 口径 | 人群同注册访问UV（埋点表，uid 去重）；注册日取画像表昨日快照；新老按你给的参考口径（注册日早于截止日为老用户，否则新用户，画像表里没有为未识别用户）；分端按 `platform_type`，总体跨端去重 |
| 时间 | 事件时间，事件日 = 分区日；期间新另需给期间起止 |
| 单位 | 人 |
| 状态 | 可试用 |
| 限制 | 用户只说“新用户”时要回问当日新还是期间新。周度按业务周（周日到周六）。付费墙日表只在分析付费墙漏斗时才按新老拆，不作新客活跃的人群来源。 |
| 实跑 | 10/31 当日新 Web 29,578、App 7,141、总体 36,119；期间新（10 月）Web 37,532、App 11,108、总体 47,472；未识别用户 1 人（与原付费墙日表写法结果相同） |
| 用户这样问也指它 | 新客DAU、新用户DAU、当日新客DAU |

```sql
-- 1. 当天有有效埋点的登录账号（同注册访问UV）
WITH login_day AS (
    SELECT DISTINCT TO_CHAR(event_time,'yyyymmdd') AS stat_date,
           CASE WHEN LOWER(platform_type) = 'web' THEN 'Web' ELSE 'App' END AS end_type,
           CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id IS NOT NULL
      AND event_id <> 'mcp_tool_call'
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
       COUNT(DISTINCT IF(period_tag = '新用户', user_id, NULL)) AS period_new_login_uv
FROM tagged GROUP BY stat_date, end_type
UNION ALL
SELECT stat_date, '总体',
       COUNT(DISTINCT IF(day_tag = '新用户', user_id, NULL)),
       COUNT(DISTINCT IF(period_tag = '新用户', user_id, NULL))
FROM tagged GROUP BY stat_date
ORDER BY stat_date, end_type
```

### 滚动30日访客活跃数（M-USR-005）

| 项目 | 内容 |
|---|---|
| 含义 | 统计日及之前 29 天 [t-29, t] 的活跃访客去重数。是访客口径的滚动窗口，不是自然月，也不是登录账号月活。 |
| 算法 | `SUM(mau)` |
| 口径 | 用户活跃日表；三个维度钉住 |
| 时间 | 统计日 `stat_date`（时点值，不能跨天相加） |
| 单位 | 人 |
| 状态 | 可试用 |
| 限制 | 用户只说“月活 / MAU”而没说人群或窗口时先确认，不自动当成自然月登录月活。 |
| 实跑 | 10/31 Web 2,578,872；App 474,786；总体 2,991,757 |
| 用户这样问也指它 | MAU、月活、30日活跃、滚动30日活跃 |

```sql
SELECT p_date AS stat_date,
       CASE client_type WHEN '汇总' THEN '总体' ELSE client_type END AS end_type,
       SUM(mau) AS rolling_30d_visitor_active
FROM mc_prd.ads_pollo_user_active_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(stat_date,'yyyymmdd') = p_date
  AND client_type IN ('汇总', 'WEB', 'APP')
  AND country = '汇总'
  AND borderline_tag = '汇总'
GROUP BY p_date, client_type
ORDER BY stat_date, end_type
```

### 活跃在订用户数（M-USR-006）

| 项目 | 内容 |
|---|---|
| 含义 | 当日有活跃的在订用户。 |
| 算法 | `SUM(subscribed_active_user_cnt)` |
| 口径 | 用户活跃日表；三个维度钉住 |
| 时间 | 统计日 `stat_date` |
| 单位 | 人 |
| 状态 | 可试用 |
| 限制 | 在订用户总数（不论是否活跃）是支付域的在订用户数（`vpu`），两者不要混用。 |
| 实跑 | 10/31 Web 8,973；App 3,354；总体 11,244 |
| 用户这样问也指它 | 活跃订阅用户、当日活跃的在订用户 |

```sql
SELECT p_date AS stat_date,
       CASE client_type WHEN '汇总' THEN '总体' ELSE client_type END AS end_type,
       SUM(subscribed_active_user_cnt) AS subscribed_active_uv
FROM mc_prd.ads_pollo_user_active_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(stat_date,'yyyymmdd') = p_date
  AND client_type IN ('汇总', 'WEB', 'APP')
  AND country = '汇总'
  AND borderline_tag = '汇总'
GROUP BY p_date, client_type
ORDER BY stat_date, end_type
```

## 二、转化

### 访客注册转化率（M-USR-003）

| 项目 | 内容 |
|---|---|
| 含义 | 当日注册用户数 ÷ 当日访客UV。 |
| 算法 | 注册用户数 ÷ 埋点访客UV，同日同端 |
| 口径 | 分子用画像表（同注册用户数），按注册端分端；分母用埋点表对 `anon_id` 去重，事件日 = 分区日，剔除 MCP 程序调用和机器访客（同数仓规则），`platform_type` = web 为 Web、其余为 App，总体跨端去重（DS 2026-12-02） |
| 时间 | 统计日 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 是“当日新注册 ÷ 访客总量”的比率，不是逐个访客关联的注册漏斗。剔机器访客后 Web 分母和用户活跃日表只差约 8 人。历史词“访问注册率”有歧义，要先确认指本指标还是访客登录占比。 |
| 实跑 | 10/31 Web 25.30%（30,014 ÷ 118,621）；App 24.00%（6,755 ÷ 28,142）；总体 25.69%（36,769 ÷ 143,116）。11/30 总体 20.60%（27,073 ÷ 131,447） |
| 用户这样问也指它 | 注册转化率、访客注册率、新注册转化率 |

```sql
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
ORDER BY v.stat_date, v.end_type
```

### 访客登录占比（M-USR-009）

| 项目 | 内容 |
|---|---|
| 含义 | 当天访客中登录过账号的比例，老用户也算。不是新注册转化。 |
| 算法 | `SUM(login_visitor_cnt) / SUM(dau)` |
| 口径 | 用户活跃日表；三个维度钉住；分子是访客口径（带过 uid 的访客），不能换成按 uid 去重的注册访问UV |
| 时间 | 统计日 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 多日合计按访客人日加权，不是期间去重访客的登录比例。 |
| 实跑 | 10/31 Web 56.92%；App 80.18%；总体 60.50%（86,699 ÷ 143,308，与 11-26 证据一致） |
| 用户这样问也指它 | 访客登录比例、已登录访客占比、登录访客占比 |

```sql
SELECT p_date AS stat_date,
       CASE client_type WHEN '汇总' THEN '总体' ELSE client_type END AS end_type,
       SUM(login_visitor_cnt) AS login_visitor_uv,
       SUM(dau) AS visitor_uv,
       SUM(login_visitor_cnt) / NULLIF(SUM(dau), 0) AS visitor_login_share
FROM mc_prd.ads_pollo_user_active_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(stat_date,'yyyymmdd') = p_date
  AND client_type IN ('汇总', 'WEB', 'APP')
  AND country = '汇总'
  AND borderline_tag = '汇总'
GROUP BY p_date, client_type
ORDER BY stat_date, end_type
```

## 三、访问留存

用户说“留存”时先问访问留存还是创作留存（创作留存见创作域的再创作率）。访问留存给两种口径：访客（含未登录，按 `anon_id`）和登录用户（按 `uid`）。两种都是点位留存：恰好第 N 天回来，不是 N 天内回来过。

### 访客Dn点位留存率（M-USR-007）

| 项目 | 内容 |
|---|---|
| 含义 | 统计日当天的访客中，恰好第 N 天回访的比例。N 收 D1 / D3 / D7。 |
| 算法 | `SUM(retain_Nd) / SUM(dau)`，同一行 |
| 口径 | 用户活跃日表；三个维度钉住；分端时基期和回访同端 |
| 时间 | 基期日 `stat_date`；统计日 + N ≤ 昨日才出数 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 不是新注册留存，也不是 N 日内至少回访一次的窗口留存。数仓旧登记表里用 page_view 人群的“访问留存”不是本指标。 |
| 实跑 | 10/31 总体 D1 18.71%、D3 15.43%、D7 12.66%；Web 16.38%、13.34%、11.06%；App 29.38%、25.26%、20.09% |
| 用户这样问也指它 | 访客留存、访客访问留存、访客次日留存、访客 D1 / D3 / D7 留存 |

```sql
-- 留存窗口未满时返回空：统计日 + N 须 <= 昨日
SELECT p_date AS stat_date,
       CASE client_type WHEN '汇总' THEN '总体' ELSE client_type END AS end_type,
       SUM(dau) AS visitor_uv,
       IF(p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd'), SUM(retain_1d) / SUM(dau), NULL) AS d1_retention,
       IF(p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -4, 'dd'),'yyyymmdd'), SUM(retain_3d) / SUM(dau), NULL) AS d3_retention,
       IF(p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -8, 'dd'),'yyyymmdd'), SUM(retain_7d) / SUM(dau), NULL) AS d7_retention
FROM mc_prd.ads_pollo_user_active_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(stat_date,'yyyymmdd') = p_date
  AND client_type IN ('汇总', 'WEB', 'APP')
  AND country = '汇总'
  AND borderline_tag = '汇总'
GROUP BY p_date, client_type
ORDER BY stat_date, end_type
```

### 登录用户Dn点位访问留存率（M-USR-010）

| 项目 | 内容 |
|---|---|
| 含义 | 统计日当天有有效埋点的登录账号中，恰好第 N 天再次产生有效埋点的比例。N 收 D1 / D3 / D7。与访客留存并列。 |
| 算法 | 第 N 天也来了的基期 uid 数 ÷ 基期 uid 数 |
| 口径 | 埋点表；人群同注册访问UV（基期人数与其完全一致）；总体只要求同一账号回来，分端要求同端回来 |
| 时间 | 基期日；统计日 + N ≤ 昨日才出数 |
| 单位 | % |
| 状态 | 可试用（DS 2026-12-01） |
| 限制 | 自算。数仓留存表 `ads_pollo_user_retention_daily_dip` 的 `register` 人群每个访客只取一个代表 uid，10/31 基期 82,768 人、D1 只有 30.39%，不作本指标来源，已记入数仓待办。 |
| 实跑 | 10/31 总体 D1 37.11%、D3 32.69%、D7 28.69%；Web 34.93%、30.34%、26.72%；App 42.72%、38.61%、33.27%（基期 96,704 人） |
| 用户这样问也指它 | 登录访问留存、登录用户留存、登录次日留存、登录 D1 / D3 / D7 留存 |

```sql
-- 1. 每天每端有有效埋点的登录账号（基期日到基期日 + 7）
WITH login_day AS (
    SELECT DISTINCT TO_DATE(TO_CHAR(event_time,'yyyymmdd'),'yyyymmdd') AS stat_date,
           CASE WHEN LOWER(platform_type) = 'web' THEN 'Web' ELSE 'App' END AS end_type,
           CAST(uid AS STRING) AS uid
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND TO_CHAR(DATEADD(TO_DATE('${end_date}','yyyymmdd'), 7, 'dd'),'yyyymmdd')
      AND TO_CHAR(event_time,'yyyymmdd') = p_date          -- 与注册访问UV同一规则，基期人数一致
      AND event_id IS NOT NULL
      AND event_id <> 'mcp_tool_call'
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
-- 4. 留存率；窗口未满返回空
SELECT TO_CHAR(stat_date,'yyyymmdd') AS stat_date, end_type,
       COUNT(1) AS login_uv,
       IF(DATEADD(stat_date, 1, 'dd') <= DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -1, 'dd'), SUM(back_d1) / COUNT(1), NULL) AS d1_retention,
       IF(DATEADD(stat_date, 3, 'dd') <= DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -1, 'dd'), SUM(back_d3) / COUNT(1), NULL) AS d3_retention,
       IF(DATEADD(stat_date, 7, 'dd') <= DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -1, 'dd'), SUM(back_d7) / COUNT(1), NULL) AS d7_retention
FROM cohort
GROUP BY stat_date, end_type
ORDER BY stat_date, end_type
```

## 四、用户属性维度

DS 2026-12-01：常见用户属性作为分析维度加入知识库。全部来自用户画像表 `ads_pollo_user_profile_dfp`，用 `user_id` 关联任何按人的表（埋点 uid、创作任务、订单都可以）。画像表本身不加规则，属性分别取自账号维、生命周期、创作分层计数、擦边标签表。

**取哪天的快照**

| 属性类型 | 取哪天的快照 | 原因 |
|---|---|---|
| 注册类（注册端、国家分层、获客渠道） | 昨日快照 | 注册时就定了；获客渠道的归类规则 11 月中改过，历史快照前后不可比 |
| 随时间变化（擦边、创作分层、生命周期、订阅状态） | 行为日当天的快照 | 表示行为当天的状态；创作分层本身只算行为日之前 30 天、不含当天 |
| 含当天行为的（近30日付费分层、是否付费过） | 行为日前一天的快照 | 这两列含快照日当天的付款，用当天快照会把当天付款算进去 |

画像表只保留 35 天分区。更早的行为日没有当时的快照，只能用最新快照，并注明“属性为当前状态，不是当时状态”。

**维度一览**（10/31 实跑：当天 96,704 个登录活跃用户按行为日当天快照分布，未识别用户 1 人）

| 维度 | 状态 | 取值与 10/31 分布 |
|---|---|---|
| 用户擦边标记 | 可试用 | 擦边用户（累计任务 ≥ 6 且擦边占比 ≥ 30%）30,157；非擦边 66,546 |
| 近30日创作次数分层 | 可试用 | 0 档 58,789；1-10 14,931；11-30 8,944；31-100 7,604；101+ 6,435 |
| 近30日付费分层 | 可试用 | 未付费 88,180；(0,10] 297；(10,50] 3,556；(50,100] 1,356；(100,300] 2,058；(300,1000] 876；1000 以上 380 |
| 注册端 | 可试用 | WEB 83,681；ANDROID 7,486；IOS 5,536 |
| 注册国家分层 | 可试用 | T1 57,710；T2 23,348；T3 15,645 |
| 获客一级渠道 | 可试用 | 10/31 快照全为空（11-02 起才有值）；11/29 快照全量账号 SEM 1,376 万、自然量 1,340 万、UNKNOWN 217 万 |
| 生命周期阶段 | 可试用 | ACTIVE 55,318；NEW 41,385（NEW 按账号创建 7 天内，含游客账号创建） |
| 订阅状态 | 可试用 | 在订 11,641（LITE 2,509、PRO 7,237、ULTRA 1,892；周订 442、月订 6,381、年订 4,810） |
| 是否付费过 | 可试用 | 付费过 14,502；未付费过 82,201 |

几点说明：

- 近30日创作次数分层用的是看板口径（`creation_tier_30d_dashboard`，全端、行为日之前 30 天）。付费墙日表自带的 `creation_cnt_30d_label` 是同一口径，10/31 同一批活跃用户逐人一致。画像表另有 4 套分层（含当天、只算 Web、7 日），只在用户明确要求时用。
- 用户擦边标记与用户活跃日表的 `borderline_tag` 同一来源；任务级擦边仍用任务表 `is_borderline`。
- 订阅状态的“在订”含试用，和支付域的在订用户数、本域的活跃在订用户数来源不同，不要混用。

示例：当天登录活跃用户按近30日创作次数分层 × 擦边拆分。

```sql
-- 1. 当天有有效埋点的登录账号
WITH login_user AS (
    SELECT DISTINCT CAST(uid AS STRING) AS user_id
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date = '${stat_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id IS NOT NULL
      AND event_id <> 'mcp_tool_call'
      AND uid IS NOT NULL AND uid <> ''
),
-- 2. 关联行为日当天的画像快照，取擦边和创作分层
attr AS (
    SELECT l.user_id,
           CASE WHEN p.user_id IS NULL THEN '未识别用户' WHEN p.is_borderline_user = 1 THEN '擦边用户' ELSE '非擦边用户' END AS borderline,
           COALESCE(p.creation_tier_30d_dashboard, '未识别用户') AS creation_tier
    FROM login_user l
    LEFT JOIN mc_prd.ads_pollo_user_profile_dfp p
      ON p.user_id = l.user_id AND p.p_date = '${stat_date}'
)
SELECT creation_tier, borderline, COUNT(1) AS login_uv
FROM attr
GROUP BY creation_tier, borderline
ORDER BY creation_tier, borderline
```

## 现成模板

| 模板 | 用途 | 文件 |
|---|---|---|
| 访客注册转化率与访客登录占比 | 全站逐日 | `L4_verified_queries/K-105.sql` |
| 滚动30日访客活跃与访客留存 | 全站逐日 | `L4_verified_queries/K-106.sql` |

两份模板只出全站，没有分端。K-105 已按新分母改写（12-02 生产实跑 10/31 注册转化率 25.69%、登录占比 60.50%）；K-106 第 5 步复查时再改。

## 已确认（DS 2026-12-01、12-02）

| 问题 | 结论 |
|---|---|
| 登录用户访问留存 | 按自算口径转为可试用；数仓留存表 `register` 人群的问题记入数仓待办 |
| 埋点表日期写法 | 事件日 = 分区日，注册访问UV、新客登录DAU、登录留存、创作渗透率分母统一 |
| 注册用户数分端 | 按注册端 `reg_platform` |
| 新老口径 | 按你给的参考口径（截止日前注册为老用户），活跃人群不用付费墙日表 |
| 注册与新老的表源 | 画像表与用户表逐账号一致，统一用画像表 |
| 近30日付费分层、是否付费过 | 取行为日前一天的快照 |
| 另外 5 个用户属性维度 | 注册国家分层、获客一级渠道、生命周期阶段、订阅状态、是否付费过全部纳入，转为可试用 |
| 访客注册转化率分母（12-02） | 埋点表当日访客UV（`anon_id` 去重，剔机器访客）；只问当日访客量时用用户活跃日表 |
| 流量指标剔机器流量（12-02） | 访客口径剔机器访客（数仓 R34）；访客、登录口径都剔 MCP 程序调用（数仓 R33） |
| Web 子端一人多子端（12-02） | 两种都用过的人 PC、H5 各算一次，Web 和总体去重一次 |

## Web 子端（PC / H5）

**口径（DS 2026-12-02）**：只拆 Web。逐个事件看埋点字段 `client_type`：web 是桌面浏览器，记 PC；h5 是手机或平板浏览器，记 H5。一个人当天两种都用过，活跃类指标 PC、H5 各算一次，Web 合计和总体按人去重只算一次。取数片段在维度文件的 `shared_cte.web_client`（维度卡“Web 子端”，D-024），已剔除机器访客和 MCP 程序调用。

| 11/30 | PC | H5 | Web 合计 |
|---|---|---|---|
| 访客（`anon_id`） | 45,203 | 64,447 | 108,524 |
| 登录用户（uid） | 29,420 | 38,705 | 67,270 |

Web 登录合计里还有 713 人当天只有 MCP 小组件事件，不算 PC / H5。

- **数仓现成字段不能直接用于活跃。** 用户活跃日表、付费墙日表里的 `web_client_type` 是一个人一天只归一种（取当天最后一个事件），和“两边各算”不同，11/30 有 1,181 个登录用户两种都用过，已记数仓待办（DW-16）。
- **11-05 之前没有 `client_type`。** 更早的日期按设备系统近似：手机系统和 iPad 记 H5，桌面系统记 PC。

## App 内嵌网页（DS 2026-12-02：属于 App）

App 里嵌的网页（例如安卓 App 的 Agent 对话页）属于 App，不算 Web，也不算 H5。现在的问题出在数据上：

- 这些页面的埋点由网页代码发出，上报 `platform_type` = web、`client_type` = h5。数仓接入埋点时原样透传，没有改写。
- 但“h5 包含 App 内网页”这句是数仓自己写的：埋点表 `client_type` 字段说明、公共枚举表、枚举映射表三处都这样写，等于把 App 内嵌网页定义成了 Web-H5。
- 11/30 全站有 5,463 个访客 ID 同一天在 Web 和 App 都有事件（占 Web 访客 4.9%）；两端都访问 Agent 的 2,040 人里，1,902 人两边是同一个访客 ID。

已记数仓待办（DW-17）：请数仓和前端确认 App 内嵌网页的识别方式（上报 App 端或加内嵌标记），并改掉三处说明。修好之前，知识库不自行改判，现有 Web 数里含这部分 App 流量，涉及分端的结论注明。

## 创作、付费的子端归属（DS 2026-12-02 选 A）

活跃“用过就算”，创作和付费按行为发生的子端：每个任务、每笔订单只落一个子端，PC + H5 + UNKNOWN 加起来等于 Web。

| 场景 | 归属 | 取数 |
|---|---|---|
| 创作 | 任务所属表单提交的子端（数仓现成，同表单多次提交取最早一次）；没走表单的 API、Agent 任务记 UNKNOWN | 任务子端桥接表 `dwd_pollo_creation_task_web_client_dip`，按 `task_id` 关联 |
| 付费 | 支付前当天最后一次 Web 付费墙提交的子端；没有提交时，用户当天只用过一种子端就取它，否则记 UNKNOWN | 维度文件 `shared_cte.order_web_client` |

11/30 实跑：

| 11/30 | PC | H5 | UNKNOWN | Web 合计 |
|---|---|---|---|---|
| 生成任务数（全部任务，含无效） | 108,517 | 113,345 | 24,361 | 246,223 |
| 有效订单数 | 675 | 623 | 587 | 1,885 |
| 订单金额（USD） | 53,309.90 | 37,779.87 | 21,971.72 | 113,061.49 |

付费 UNKNOWN 主要是当天没访问的自动续订。付费墙日表里的子端是按人当天归一种，和这里不同，按子端看付费时用上面的写法（DW-16）。

## 已确认（DS 2026-12-02，Web 子端）

| 问题 | 结论 |
|---|---|
| 子端怎么判 | 埋点 `client_type`：web 记 PC，h5 记 H5；11-05 前按系统近似 |
| 一人两种子端 | 活跃两边各算，Web 和总体去重一次；创作、付费按行为发生的子端 |
| App 内嵌网页 | 属于 App，不算 H5；数据问题交数仓（DW-17），知识库不自行改判 |
| 流量指标 | 默认剔机器访客和 MCP 程序调用，跟数仓规则 |

本页已无待确认事项。
