# 创作域指标卡全览

更新：2026-12-02（全部指标分端，DS G-20；采纳两种口径一并给，G-21）。首版 2026-12-01。每张卡写明含义、算法、用表、过滤、时间口径、单位、状态、限制、样本值和一段可直接运行的 SQL。样本值都是 2026-12-02 用下方分端 SQL 在生产上实跑 2026-10-31（再创作率为基期 10-30）的结果，总体与 12-01 版逐张一致。编号只在卡片标题后的括号里，供维护者对照。

**结论：创作域 23 个指标全部可试用（含 2 个分析口径）。积分消耗、请求任务数、成功任务数仍是临时口径，等数仓历史回刷。**

## 用到的表

| 表 | 真实表名 | 用来算什么 |
|---|---|---|
| 创作任务表 | `dwd_pollo_creation_task_dip` | 任务、作品、用户、3 日采纳、积分、成本（按任务创建日） |
| 用户采纳日汇总表 | `dws_pollo_creation_user_adopt_daily_dip` | 当天采纳任务数、作品数（按采纳发生日） |
| 埋点事件表 | `ods_pollo_log_event_dip` | 渗透率的分母：当日注册访问UV（登录账号 `uid` 去重） |

## 所有指标共用的规则

| 规则 | 内容 |
|---|---|
| 有效任务 | 只算 `is_valid_task = 1`：只排除内部账号和内部 IP。被风控/审核拦截、失败的任务都算一次创作 |
| API | 创作大盘含 API 任务；专项分析才剔除 |
| 擦边 | 擦边任务算有效任务，只作分析维度，默认不剔除 |
| 时间 | 北京时间；任务类指标按任务创建日，当天采纳按采纳发生日；分区和业务日期同时限定 |
| 端别 | 每张卡都按 Web、App、总体给（DS 2026-12-02）：任务的 `platform_type`，WEB 为 Web，IOS / ANDROID 为 App，其余为未知（只计入总体）；用户问哪个端给哪个端。人数类总体跨端去重，各端相加不等于总体 |
| 采纳 | 问采纳类指标时，采纳日口径（当天采纳任务、作品）和 3 日口径（按任务创建日）一起给，写明日期含义；3 日口径最近 3 天还没走完，数会偏低（DS 2026-12-02） |
| 维度 | 创作端、擦边标记、积分类型三个维度可试用（DS 2026-12-01） |

## 速览

| 指标 | 状态 | 10/31 实跑 |
|---|---|---|
| 创作任务数 | 可试用 | Web 230,257；App 17,928；总体 248,185 |
| 请求任务数 | 可试用（临时口径） | Web 219,151；App 15,212；总体 234,363 |
| 成功任务数 | 可试用（临时口径） | Web 210,453；App 13,588；总体 224,041 |
| 采纳任务数（3日） | 可试用 | Web 84,197；App 5,004；总体 89,201 |
| 当天采纳任务数 | 可试用 | Web 95,436；App 5,420；总体 100,856 |
| 产出作品数 | 可试用 | Web 314,836；App 20,185；总体 335,021 |
| 成功作品数 | 可试用 | Web 281,383；App 15,240；总体 296,623 |
| 3日采纳作品数 | 可试用 | Web 94,111；App 5,241；总体 99,352 |
| 当天采纳作品数 | 可试用 | Web 106,406；App 5,775；总体 112,181 |
| 任务成功率 | 可试用 | Web 91.40%；App 75.79%；总体 90.27% |
| 任务采纳率 | 可试用 | Web 40.01%；App 36.83%；总体 39.81% |
| 作品成功率 | 可试用 | Web 89.37%；App 75.50%；总体 88.54% |
| 作品采纳率（3日） | 可试用 | Web 33.45%；App 34.39%；总体 33.49% |
| 当日作品采纳率 | 可试用 | Web 37.82%；App 37.89%；总体 37.82% |
| 创作用户数 | 可试用 | Web 25,662；App 3,399；总体 28,827 |
| 人均创作任务数 | 可试用 | Web 8.97；App 5.27；总体 8.61 |
| 再创作率（第 N 天点位） | 可试用 | Web 26.63%；App 22.80%；总体 26.45% |
| 创作渗透率（大盘） | 可试用 | Web 33.60%；App 13.62%；总体 29.81% |
| 创作访问匹配用户数 | 可试用（分析口径） | Web 25,121；App 3,380；总体 28,328 |
| 创作链路匹配渗透率 | 可试用（分析口径） | Web 32.89%；App 13.54%；总体 29.29% |
| 积分消耗 | 可试用（临时口径） | Web 3,400,614；App 468,567；总体 3,869,182 |
| 人均积分消耗 | 可试用（临时口径） | Web 132.5；App 137.9；总体 134.2 |
| 生成成本 | 可试用 | Web $42,392.32；App $4,188.48；总体 $46,580.80 |

## 一、任务漏斗

### 创作任务数（M-CRE-001）

| 项目 | 内容 |
|---|---|
| 含义 | 用户发起的创作任务数。只要发起就算一次创作，含被风控或审核拦截、扣费失败、生成失败的任务。 |
| 算法 | 按任务 ID `record_id` 去重计数 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | 个 |
| 状态 | 可试用 |
| 10/31 实跑 | Web 230,257；App 17,928；总体 248,185 |
| 用户这样问也指它 | 任务数、生成任务数、有效任务数、生成次数 |

```sql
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
ORDER BY stat_date, end_type
```

### 请求任务数（M-CRE-002）

| 项目 | 内容 |
|---|---|
| 含义 | 已经提交给生成厂商的任务。被拦截的任务没有提交，不算请求。 |
| 算法 | 提交时间 `submit_time` 非空的任务，按任务 ID 去重 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | 个 |
| 状态 | 可试用（临时口径） |
| 限制 | 语音转写已发给厂商但提交时间恒为空，会漏算；数仓新标志列回刷前沿用此口径（数仓待办：提交厂商标志）。 |
| 10/31 实跑 | Web 219,151；App 15,212；总体 234,363 |
| 用户这样问也指它 | 提交任务数、请求数 |

```sql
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
ORDER BY stat_date, end_type
```

### 成功任务数（M-CRE-003）

| 项目 | 内容 |
|---|---|
| 含义 | 有成功产出作品的任务。 |
| 算法 | `is_success_by_output = 1` 的任务，按任务 ID 去重 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | 个 |
| 状态 | 可试用（临时口径） |
| 限制 | 语音转写成功但没有作品的任务被判成失败，约每天 250 个；数仓已改代码，历史回刷待确认。 |
| 10/31 实跑 | Web 210,453；App 13,588；总体 224,041 |
| 用户这样问也指它 | 成功创作任务数、生成成功数 |

```sql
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
ORDER BY stat_date, end_type
```

### 采纳任务数（3日）（M-CRE-004）

| 项目 | 内容 |
|---|---|
| 含义 | 任务创建后 3 天内，至少有一个作品被下载、分享或复用的任务。按任务创建日归属，不要求创建满 3 天。 |
| 算法 | 3日采纳作品数 `create_date_adopted_output_cnt_3d > 0` 的任务，按任务 ID 去重 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | 个 |
| 状态 | 可试用 |
| 限制 | 最近 3 天的数还会上涨；和“当天采纳”是两个指标，不能互相替代。 |
| 10/31 实跑 | Web 84,197；App 5,004；总体 89,201 |
| 用户这样问也指它 | 被采纳任务数 |

```sql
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
ORDER BY stat_date, end_type
```

### 当天采纳任务数（M-CRE-019）

| 项目 | 内容 |
|---|---|
| 含义 | 某一天发生了下载、分享或复用的任务数，不管任务是哪天创建的。同一任务当天多次采纳只算 1 个。 |
| 算法 | 用户采纳日汇总表按采纳日求和 `adopt_date_task_cnt` |
| 用表 | 用户采纳日汇总表 `dws_pollo_creation_user_adopt_daily_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`；分区 `p_date` 与采纳日同时限定 |
| 时间 | 采纳发生日（UTC+8） |
| 单位 | 个 |
| 状态 | 可试用 |
| 限制 | 汇总表每天重写最近 3 天，近 3 天的数还会变；跨日相加是“任务·天”。 |
| 10/31 实跑 | Web 95,436；App 5,420；总体 100,856 |
| 用户这样问也指它 | 当日采纳任务数、当天采纳 |

```sql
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
ORDER BY stat_date, end_type
```

## 二、作品

### 产出作品数（M-CRE-017）

| 项目 | 内容 |
|---|---|
| 含义 | 任务的全部产出，含失败的产出。只用来做作品成功率的分母，不是“作品数”。 |
| 算法 | 汇总 `output_cnt` |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | 个 |
| 状态 | 可试用 |
| 10/31 实跑 | Web 314,836；App 20,185；总体 335,021 |
| 用户这样问也指它 | 产出数、输出作品数 |

```sql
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
ORDER BY stat_date, end_type
```

### 成功作品数（M-CRE-005）

| 项目 | 内容 |
|---|---|
| 含义 | 成功任务产出的作品。“作品数”默认指它：只有大模型任务成功才有作品。 |
| 算法 | 汇总 `success_output_cnt` |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | 个 |
| 状态 | 可试用 |
| 10/31 实跑 | Web 281,383；App 15,240；总体 296,623 |
| 用户这样问也指它 | 作品数、产物数、成功输出作品数 |

```sql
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
ORDER BY stat_date, end_type
```

### 3日采纳作品数（M-CRE-006）

| 项目 | 内容 |
|---|---|
| 含义 | 任务创建后 3 天内被下载、分享或复用的作品数，按任务创建日归属。 |
| 算法 | 汇总 `create_date_adopted_output_cnt_3d` |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | 个 |
| 状态 | 可试用 |
| 限制 | 下载、分享、复用三者有重叠，这里已去重为“被采纳的作品”。 |
| 10/31 实跑 | Web 94,111；App 5,241；总体 99,352 |
| 用户这样问也指它 | 采纳作品数 |

```sql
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
ORDER BY stat_date, end_type
```

### 当天采纳作品数（M-CRE-022）

| 项目 | 内容 |
|---|---|
| 含义 | 某一天被下载、分享或复用的作品数，不管作品所属任务是哪天创建的。同一作品当天多次采纳只算 1 个。 |
| 算法 | 用户采纳日汇总表按采纳日求和 `adopt_date_output_cnt`（表内已按作品 `video_id` 去重） |
| 用表 | 用户采纳日汇总表 `dws_pollo_creation_user_adopt_daily_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`；分区 `p_date` 与采纳日同时限定 |
| 时间 | 采纳发生日（UTC+8） |
| 单位 | 个 |
| 状态 | 可试用 |
| 限制 | 汇总表每天重写最近 3 天，近 3 天的数还会变；跨日相加是“作品·天”。和 3日采纳作品数是两个指标。 |
| 10/31 实跑 | Web 106,406；App 5,775；总体 112,181 |
| 用户这样问也指它 | 当日采纳作品数、当天被采纳作品数 |

```sql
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
ORDER BY stat_date, end_type
```

## 三、成功率与采纳率

### 任务成功率（M-CRE-011）

| 项目 | 内容 |
|---|---|
| 含义 | “成功率”默认指它。分母含被拦截、失败的任务。 |
| 算法 | 成功任务数 ÷ 创作任务数 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 沿用成功任务数的临时口径。 |
| 10/31 实跑 | Web 91.40%；App 75.79%；总体 90.27% |
| 用户这样问也指它 | 成功率、生成成功率 |

```sql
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
ORDER BY stat_date, end_type
```

### 任务采纳率（M-CRE-012）

| 项目 | 内容 |
|---|---|
| 含义 | “采纳率”默认指它。 |
| 算法 | 3日采纳任务数 ÷ 成功任务数 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | % |
| 状态 | 可试用 |
| 10/31 实跑 | Web 40.01%；App 36.83%；总体 39.81% |
| 用户这样问也指它 | 采纳率 |

```sql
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
ORDER BY stat_date, end_type
```

### 作品成功率（M-CRE-018）

| 项目 | 内容 |
|---|---|
| 含义 | 产出里成功的比例。 |
| 算法 | 成功作品数 ÷ 产出作品数 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | % |
| 状态 | 可试用 |
| 10/31 实跑 | Web 89.37%；App 75.50%；总体 88.54% |
| 用户这样问也指它 | 产物成功率、输出成功率 |

```sql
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
ORDER BY stat_date, end_type
```

### 作品采纳率（3日）（M-CRE-013）

| 项目 | 内容 |
|---|---|
| 含义 | 成功作品里 3 天内被采纳的比例。 |
| 算法 | 3日采纳作品数 ÷ 成功作品数 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 数仓旧登记表的分母是“生成作品”，本库是“成功作品”，两者数值不同。 |
| 10/31 实跑 | Web 33.45%；App 34.39%；总体 33.49% |
| 用户这样问也指它 | 产物采纳率 |

```sql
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
ORDER BY stat_date, end_type
```

### 当日作品采纳率（M-CRE-023）

| 项目 | 内容 |
|---|---|
| 含义 | 当天被采纳的作品占当天成功作品的比例。“作品采纳率”不说明时仍指 3日口径。 |
| 算法 | 当天采纳作品数 ÷ 当天成功作品数 |
| 用表 | 用户采纳日汇总表 `dws_pollo_creation_user_adopt_daily_dip`（分子）、创作任务表 `dwd_pollo_creation_task_dip`（分母） |
| 过滤 | 两边都只算有效任务；分区与各自日期同时限定 |
| 时间 | 统计日：分子按采纳发生日，分母按任务创建日 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 分子分母不是同一批作品，比率可能超过 100%；近 3 天分子还会变。 |
| 10/31 实跑 | Web 37.82%；App 37.89%；总体 37.82%（总体 112,181 / 296,623） |
| 用户这样问也指它 | 当天作品采纳率、当日产物采纳率 |

```sql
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
ORDER BY s.stat_date, s.end_type
```

## 四、创作用户

### 创作用户数（M-CRE-008）

| 项目 | 内容 |
|---|---|
| 含义 | 至少发起过 1 个创作任务的人。只发起了被拦截或失败的任务也算。 |
| 算法 | 按用户 `user_id` 去重；全站同一人只算 1 次 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | 人 |
| 状态 | 可试用 |
| 限制 | 多天相加是“人·天”；期间去重人数要整段重新去重。各端占比不能相加。 |
| 10/31 实跑 | Web 25,662；App 3,399；总体 28,827 |
| 用户这样问也指它 | 创作者数、创作UV、创作人数 |

```sql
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
ORDER BY stat_date, end_type
```

### 人均创作任务数（M-CRE-010）

| 项目 | 内容 |
|---|---|
| 含义 | 每个创作用户平均发起多少任务。 |
| 算法 | 创作任务数 ÷ 创作用户数（同一统计期） |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | 个/人 |
| 状态 | 可试用 |
| 10/31 实跑 | Web 8.97；App 5.27；总体 8.61 |
| 用户这样问也指它 | 人均任务、人均生成次数 |

```sql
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
ORDER BY stat_date, end_type
```

### 再创作率（第 N 天点位）（M-CRE-014）

| 项目 | 内容 |
|---|---|
| 含义 | 某天创作的人里，恰好第 N 天又创作的比例。“创作留存”指它，只看登录用户。 |
| 算法 | 基期日创作用户中第 N 天也创作的人数 ÷ 基期日创作用户数 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务；基期日和第 N 天各自限定分区；要求基期日 + N ≤ 昨日 |
| 时间 | 基期日（UTC+8） |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 点位口径，不是 N 天内至少一次的窗口口径；分端时基期和第 N 天要同端。 |
| 10/31 实跑 | Web 26.63%；App 22.80%；总体 26.45%（基期 10/30、N=1；总体 7,631 / 28,852） |
| 用户这样问也指它 | 创作留存、创作留存率、再创作率、次日再创作 |

```sql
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
ORDER BY end_type
```

## 五、创作渗透率

### 创作渗透率（大盘）（M-CRE-009）

| 项目 | 内容 |
|---|---|
| 含义 | 当天创作的人占当天登录访问人数的比例。“渗透率”默认指它。分子分母各自去重，不要求创作用户出现在访问人群里。 |
| 算法 | 当日创作用户数 ÷ 当日注册访问UV（埋点 `uid` 去重） |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip`、埋点事件表 `ods_pollo_log_event_dip` |
| 过滤 | 创作：有效任务；访问：`event_id` 非空且不是 MCP 程序调用、`uid` 非空且非空串；两表分区与业务日同时限定 |
| 时间 | 业务日（UTC+8） |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 多天看要按天算再汇总，不把跨日用户合并去重当分母。 |
| 10/31 实跑 | Web 33.60%；App 13.62%；总体 29.81%（总体 28,827 / 96,704） |
| 用户这样问也指它 | 渗透率、创作率、活跃创作率 |

```sql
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
ORDER BY v.stat_date, v.end_type
```

### 创作访问匹配用户数（M-CRE-020）

| 项目 | 内容 |
|---|---|
| 含义 | 分析用。当天既有登录访问、又发起了创作的人。 |
| 算法 | 埋点访问用户与创作用户按“同一天、同一用户”关联后去重 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip`、埋点事件表 `ods_pollo_log_event_dip` |
| 过滤 | 同上；分端分析时两边必须同端 |
| 时间 | 业务日（UTC+8） |
| 单位 | 人 |
| 状态 | 可试用（分析口径） |
| 限制 | 分析链路用；分端时访问和创作必须同端。 |
| 10/31 实跑 | Web 25,121；App 3,380；总体 28,328 |
| 用户这样问也指它 | 匹配创作UV、创作链路匹配UV |

```sql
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
ORDER BY stat_date, end_type
```

### 创作链路匹配渗透率（M-CRE-021）

| 项目 | 内容 |
|---|---|
| 含义 | 分析用。访问用户里当天也创作的比例。 |
| 算法 | 创作访问匹配用户数 ÷ 当日注册访问UV |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip`、埋点事件表 `ods_pollo_log_event_dip` |
| 过滤 | 同上 |
| 时间 | 业务日（UTC+8） |
| 单位 | % |
| 状态 | 可试用（分析口径） |
| 限制 | 分析链路用；分端时访问和创作必须同端。 |
| 10/31 实跑 | Web 32.89%；App 13.54%；总体 29.29%（总体 28,328 / 96,704） |
| 用户这样问也指它 | 匹配创作渗透率、分析创作渗透率 |

```sql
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
ORDER BY v.stat_date, v.end_type
```

## 六、积分与成本

### 积分消耗（M-CRE-007）

| 项目 | 内容 |
|---|---|
| 含义 | 创作消耗的积分。目标口径是“消耗 − 返还”；数仓回刷完成前，临时只算成功任务的消耗。 |
| 算法 | 成功任务的 `credit_consume` 求和（临时口径） |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | 积分 |
| 状态 | 可试用（临时口径） |
| 限制 | 失败任务的积分已返还，但任务表的返还字段历史数据还没回刷，直接对全部任务求和会多算约 28%。交付必须注明临时口径。 |
| 10/31 实跑 | Web 3,400,614；App 468,567；总体 3,869,182 |
| 用户这样问也指它 | 创作消耗积分、消耗积分、credits 消耗 |

```sql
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
ORDER BY stat_date, end_type
```

### 人均积分消耗（M-CRE-016）

| 项目 | 内容 |
|---|---|
| 含义 | 每个创作用户平均消耗多少积分。 |
| 算法 | 积分消耗（临时口径）÷ 创作用户数 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | 积分/人 |
| 状态 | 可试用（临时口径） |
| 限制 | 沿用积分消耗的临时口径。 |
| 10/31 实跑 | Web 132.5；App 137.9；总体 134.2 |
| 用户这样问也指它 | 人均消耗 |

```sql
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
ORDER BY stat_date, end_type
```

### 生成成本（M-CRE-015）

| 项目 | 内容 |
|---|---|
| 含义 | 生成任务花掉的成本（USD）。成本为空的任务几乎都是没执行的失败任务。 |
| 算法 | 汇总 `cost_usd`；另给成功任务的成本覆盖率 |
| 用表 | 创作任务表 `dwd_pollo_creation_task_dip` |
| 过滤 | 有效任务 `is_valid_task = 1`（只排除内部账号和内部 IP，被拦截、失败的任务都算）；分区 `p_date` 与任务创建日同时限定 |
| 时间 | 任务创建日（UTC+8） |
| 单位 | USD |
| 状态 | 可试用 |
| 限制 | 交付时附成功任务的成本覆盖率；缺口主要是一个图片模型（seedream-5-0-flash）。 |
| 10/31 实跑 | Web $42,392.32；App $4,188.48；总体 $46,580.80（总体成功任务成本覆盖率 99.68%） |
| 用户这样问也指它 | 成本、生成费用、算力成本 |

```sql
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
ORDER BY stat_date, end_type
```

## 一次出全部指标的模板

日常看创作日报不用逐个跑，用 `L4_verified_queries/K-117.sql`：一次输出任务漏斗、作品、创作用户（期间去重）、积分、成本和各比率。当天采纳用 `K-104.sql`，渗透率两种口径用 `K-102.sql`。

## 还没完成的

| 事项 | 说明 |
|---|---|
| 三个临时口径 | 请求任务数、成功任务数、积分消耗等数仓历史回刷（已在数仓待办清单里） |
