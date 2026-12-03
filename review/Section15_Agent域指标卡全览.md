# Agent 域指标卡全览

更新：2026-12-01。口径依据你提供的《Agent创作链路口径》《Agent付费链路》；数据来自数仓已上线的 Agent 创作漏斗日报、支付漏斗日报、留存日报和运行明细（生产数据从 2026-11-01 起）。每张卡写明含义、算法、用表、口径、时间、单位、状态、限制、实跑值和一段可运行的 SQL；SQL 都在 2026-12-01 生产实跑（日指标取 2026-11-30，留存取首次使用日 2026-11-20）。编号只在标题后的括号里。

更新（2026-12-01 第 4 步）：与大盘同名的 Agent 卡都加了“Agent”前缀；Agent 支付率改名 Agent 曝光支付率，提交后支付率改名 Agent 提交支付率（转化须写明环节）。

**结论：Agent 域 52 个指标，46 个可试用、6 个草稿（积分不足、发起生成 session、session 生成耗时、下载作品数，等数仓补齐）。用户视角为主，任务和 session 视角并列。**

## 多人评审怎么看（2026-12-02）

- **已由 DS 定的**：口径来源（两份 Agent 链路文档）、同名卡加“Agent”前缀、转化率写明环节、所有指标按 Web / App / 总体给。这些不用再讨论。
- **请评审的**：每张卡的含义和算法是否符合业务理解、名称和“用户这样问也指它”是否顺口、6 个草稿要不要等数仓补齐后上线、下面“数仓待办”的优先级。
- **生产口径**：Agent 支付漏斗日报每个原子指标在数仓代码里怎么算，逐层写在 [Agent 支付日报生产口径](Section15_Agent支付日报生产口径.md)，末节列了 8 个需要评审判断的口径选择。
- **怎么提意见**：直接写在对应卡片后面，或在文末“审阅意见”里按卡片名列出。
- 每张卡的 SQL 都读数仓 Agent 日报，11-30 已在生产实跑，数据从 2026-11-01 起；Agent 归因 GMV 已和 DS 参考 SQL 逐日对账（Web 11 月 29 天一分不差）。

## 审阅提示（2026-12-01 复核）

全览 52 张卡与指标卡逐张核对，名称、状态一致。

**Agent 访问怎么算。** 只在 Agent 页面访问事实 `dwd_pollo_behavior_agent_visit_dip` 一处识别（数仓 R40），创作、支付两张日报都读它。端只看埋点 `platform_type`：

| 端 | 条件 |
|---|---|
| Web | `platform_type` = WEB，`page_view` 且 `page_name` = agent |
| App | `platform_type` 不是 WEB，`page_view` 且 `page_name` 为 agentV2Chat（新版）或 aiAgentChat（旧版） |

用户按登录 uid 去重，事件日 = 分区日。

**Agent 归因 GMV 与你的参考 SQL 对账（Web，11/01~11/30 逐日）。** 归因 GMV 30 天里 29 天一分不差；支付用户 30 天全部一致；提交用户只有 2 天差 1 人；曝光用户每天差 0~4 人（数仓剔内部账号）。差异只有两笔订单：

| 日期 | 差异 | 原因 |
|---|---|---|
| 11/15 | 参考 SQL 多 1 笔 $29 | 自动续订；数仓订单来源证据只收主动付费 |
| 11/27 | 参考 SQL 多 1 笔 $0 | 升级单实付为 0；数仓只收实付大于 0 的订单 |

参考 SQL 只算 Web（事件、订单都限 web）。日报的 App 和总体还含 App 付费墙（`sub_start_expose` 且 `sub_feature_code` = ai_agent）归因的订单：11/30 Web $1,666.51、App $9,006.97、总体 $10,673.48。拿参考 SQL 和总体或 App 数比，差距来自这里。

**两端相加不等于总体。** 11/30 Agent 访问 Web 6,875 + App 7,216 = 14,091，总体 12,053：有 2,040 人同日两端都有访问，其中 1,902 人两边是同一个访客 ID，基本是安卓 App 里嵌的 Agent 网页被上报成了 Web。DS 2026-12-02 定：App 内嵌网页属于 App，已交数仓（DW-17）；修好前 Agent 的 Web 分端含这部分 App 用户。总体一律取汇总行，不把两端相加。

其他请留意：

- 6 个草稿指标（积分不足、发起生成 session、session 生成耗时、下载作品数）在等数仓补列，问到时说明暂不提供。
- 留存只含新版且偏低（11/20 首次使用 7,361 人，D7 只有 13 人），已在数仓待办，结论前需核实。
- 支付漏斗日报把未知端并入 App，已在数仓待办。

## 两条北极星怎么拆

| 北极星 | 拆解 |
|---|---|
| Agent 成功创作用户数 | Agent 访问用户 × 发消息率 × 生成发起率 × 生成成功率（用户） |
| Agent 归因 GMV | 全站注册访问用户 × Agent 访问率 × 付费墙触达率 × Agent 付费墙提交率 × Agent 提交支付率 × Agent ARPPU |

## 用到的表

| 表 | 真实表名 | 用来算什么 |
|---|---|---|
| Agent 创作漏斗日报 | `ads_pollo_creation_agent_funnel_daily_dip` | 访问、使用、发起生成、成功创作，任务，session，下载，积分，等待时长 |
| Agent 支付漏斗日报 | `ads_pollo_transaction_agent_pay_funnel_daily_dip` | 曝光、提交、支付、归因订单、归因 GMV、全站 GMV |
| Agent 留存日报 | `ads_pollo_creation_agent_retention_daily_dip` | 首次使用用户、D1/D7/D30 与 7 天内留存 |
| Agent 运行明细 | `dwd_pollo_creation_agent_run_dip` | 对话轮次、对话耗时 |
| 埋点事件表 | `ods_pollo_log_event_dip` | Agent 访问率、使用渗透率的分母：全站注册访问UV |

## 所有指标共用的规则

| 规则 | 内容 |
|---|---|
| 端 | Web、App（iOS + Android）、未知、总体；支付漏斗日报目前把未知端并入 App，已记数仓待办 |
| 新旧版 | App 含新版（agentV2Chat）和旧版（aiAgentChat），取 agent_arch = 汇总 |
| 内部账号 | is_internal_account 或 is_internal_user_da 任一命中即剔除（漏斗日报内已剔除） |
| 维度钉住 | 漏斗日报的新老用户、订阅状态、新旧版都要钉成“汇总”，否则重复计数 |
| 多天汇总 | 用户数跨日相加是“人·天”；比率先合计原子列再相除，不平均每天的比率 |
| 采纳 | 下载只追踪 Agent 页面内下载，主页下载缺失，会低估采纳；当日数次日定型 |

## 速览

| 指标 | 状态 | 实跑 |
|---|---|---|
| Agent 归因 GMV | 可试用 | 11/30 Web $1,666.51；App $9,006.97；总体 $10,673.48 |
| Agent 访问率 | 可试用 | 11/30 Web 10.11%；App 27.94%；总体 13.85% |
| 付费墙触达率 | 可试用 | 11/30 Web 47.39%；App 69.53%；总体 68.36% |
| Agent 付费墙提交率 | 可试用 | 11/30 Web 6.97%；App 15.87%；总体 12.39% |
| Agent 提交支付率 | 可试用 | 11/30 Web 17.62%；App 43.09%；总体 37.51% |
| Agent ARPPU | 可试用 | 11/30 Web $41.66；App $26.26；总体 $27.87 |
| Agent 曝光支付率 | 可试用 | 11/30 Web 1.23%；App 6.84%；总体 4.65% |
| Agent 收入占比 | 可试用 | 11/30 Web 1.47%；App 24.12%；总体 7.10% |
| Agent 访问用户数 | 可试用 | 11/30 Web 6,875；App 7,216；总体 12,053 |
| 付费墙曝光用户数 | 可试用 | 11/30 Web 3,258；App 5,017；总体 8,240 |
| 付费墙提交用户数 | 可试用 | 11/30 Web 227；App 796；总体 1,021 |
| Agent 支付用户数 | 可试用 | 11/30 Web 40；App 343；总体 383 |
| Agent 归因订单数 | 可试用 | 11/30 Web 47；App 415；总体 462 |
| Agent 成功创作用户数 | 可试用 | 11/30 Web 902；App 1,207；总体 2,107 |
| Agent 使用用户数 | 可试用 | 11/30 Web 4,315；App 6,776；总体 11,022 |
| Agent 使用渗透率 | 可试用 | 11/30 Web 6.34%；App 26.23%；总体 12.66% |
| 发消息率 | 可试用 | 11/30 Web 62.76%；App 93.90%；总体 91.45% |
| 发起生成用户数 | 可试用 | 11/30 Web 939；App 1,251；总体 2,188 |
| 生成发起率 | 可试用 | 11/30 Web 21.76%；App 18.46%；总体 19.85% |
| Agent 生成成功率（用户） | 可试用 | 11/30 Web 96.06%；App 96.48%；总体 96.30% |
| Agent 生成任务数 | 可试用 | 11/30 Web 6,927；App 5,841；总体 12,776 |
| Agent 成功任务数 | 可试用 | 11/30 Web 6,451；App 5,194；总体 11,653 |
| Agent 任务成功率 | 可试用 | 11/30 Web 93.13%；App 88.92%；总体 91.21% |
| 失败任务数 | 可试用 | 11/30 Web 476；App 647；总体 1,123 |
| 生成任务失败率 | 可试用 | 11/30 Web 6.87%；App 11.08%；总体 8.79% |
| 生成等待时长 P50 / P90 | 可试用 | 11/30 Web P50 32 秒 / P90 118 秒；App P50 35 秒 / P90 373 秒；总体 P50 33 秒 / P90 149.80 秒 |
| 发起生成 session 数 | 草稿（待数仓补齐） | — |
| 成功生成 session 数 | 可试用 | 11/30 Web 1,047；App 1,451；总体 2,499 |
| session 生成成功率 | 草稿（待数仓补齐） | — |
| 采纳 session 数 | 可试用 | 11/30 Web 277；App 553；总体 831 |
| session 采纳率 | 可试用 | 11/30 Web 26.46%；App 38.11%；总体 33.25% |
| 产出最终作品 session 数 | 可试用 | 11/30 Web 829；App 471；总体 1,300 |
| 最终作品采纳 session 数 | 可试用 | 11/30 Web 179；App 110；总体 289 |
| 最终作品采纳率 | 可试用 | 11/30 Web 21.59%；App 23.35%；总体 22.23% |
| 仅中间作品下载 session 数 | 可试用 | 11/30 Web 12；App 11；总体 23 |
| 仅中间作品下载占比 | 可试用 | 11/30 Web 4.33%；App 1.99%；总体 2.77% |
| 下载用户数 | 可试用 | 11/30 Web 251；App 459；总体 711 |
| 用户采纳率 | 可试用 | 11/30 Web 27.83%；App 38.03%；总体 33.74% |
| 人均成功生成 session 数 | 可试用 | 11/30 Web 1.16 个/人；App 1.20；总体 1.19 |
| 下载用户人均采纳 session 数 | 可试用 | 11/30 Web 1.10 个/人；App 1.20；总体 1.17 |
| 下载作品数 / 下载次数 | 草稿（待数仓补齐） | — |
| 积分不足用户数 | 草稿（待数仓补齐） | — |
| 积分不足用户占比 | 草稿（待数仓补齐） | — |
| Agent 生成积分消耗 | 可试用 | 11/30 Web 19,831.21 积分；App 7,767.52；总体 27,598.73 |
| 单成功创作用户积分消耗 | 可试用 | 11/30 Web 21.99 积分/人；App 6.44；总体 13.10 |
| 对话轮次数 | 可试用 | 11/30 Web 17,390 轮；App 33,147；总体 50,537 |
| 对话总耗时 | 可试用 | 11/30 Web 628,479 秒；App 694,479；总体 1,322,958 |
| 对话均生成耗时 | 可试用 | 11/30 Web 36.14 秒/轮；App 20.95；总体 26.18 |
| session 生成耗时 P50 / P90 | 草稿（待数仓补齐） | — |
| 首次使用用户数 | 可试用 | 首次使用日 11/20：总体 7,361 人（Web 5,874，App 1,501） |
| Agent 首次使用留存（D1 / D7 / D30） | 可试用 | 首次使用日 11/20（总体）：D1 2.95%（217 人），D7 0.18%（13 人），D30 未满为空 |
| Agent 7 天内留存 | 可试用 | 首次使用日 11/20（总体）：7 天内 5.05%（372 人） |

## 一、支付链路：北极星与拆解

### Agent 归因 GMV（M-AGT-010）

| 项目 | 内容 |
|---|---|
| 含义 | 商业化北极星。归因给 Agent 的有效订单实收金额（不扣退款）：同端、同用户、同支付日、支付前最近一次订阅提交来自 Agent 曝光；最近一次提交同一时刻混有非 Agent 来源时不归因。拆解：注册访问用户 × Agent 访问率 × 付费墙触达率 × Agent 付费墙提交率 × Agent 提交支付率 × Agent ARPPU。 |
| 算法 | `SUM(agent_gmv_usd)` |
| 用表 | Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | USD |
| 状态 | 可试用 |
| 实跑 | 11/30 Web $1,666.51；App $9,006.97；总体 $10,673.48 |
| 用户这样问也指它 | Agent归因GMV、Agent支付GMV、Agent收入、Agent GMV |

```sql
SELECT p_date AS stat_date, platform_group,
       agent_gmv_usd
FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### Agent 访问率（M-AGT-028）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 访问用户数 ÷ 全站注册访问UV（埋点登录账号去重）。商业化北极星拆解的第一个比率。 |
| 算法 | `M-AGT-001 / M-USR-008` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 行为发生日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 10.11%；App 27.94%；总体 13.85% |
| 用户这样问也指它 | Agent访问率 |

```sql
-- 1. 全站注册访问UV：埋点登录账号 uid 去重（同用户域注册访问UV），按端组 WEB / APP / UNKNOWN 及汇总
WITH site_user AS (
    SELECT p_date AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'WEB'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'APP' ELSE 'UNKNOWN' END AS platform_group,
           CAST(uid AS STRING) AS uid
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id IS NOT NULL AND uid IS NOT NULL AND uid <> ''
    GROUP BY p_date, CASE WHEN UPPER(platform_type) = 'WEB' THEN 'WEB'
                          WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'APP' ELSE 'UNKNOWN' END, CAST(uid AS STRING)
),
site_uv AS (
    SELECT stat_date, platform_group, COUNT(DISTINCT uid) AS site_uv FROM site_user GROUP BY stat_date, platform_group
    UNION ALL
    SELECT stat_date, '汇总', COUNT(DISTINCT uid) FROM site_user GROUP BY stat_date
),
-- 2. Agent 侧用户数（创作漏斗日报）
agent AS (
    SELECT p_date AS stat_date, platform_group, agent_visit_uv AS agent_uv
    FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
)
-- 3. 同日同端相除
SELECT s.stat_date, s.platform_group, a.agent_uv, s.site_uv, a.agent_uv / NULLIF(s.site_uv, 0) AS agent_visit_rate
FROM site_uv s
LEFT JOIN agent a ON s.stat_date = a.stat_date AND s.platform_group = a.platform_group
ORDER BY s.stat_date, s.platform_group
```

### 付费墙触达率（M-AGT-015）

| 项目 | 内容 |
|---|---|
| 含义 | 付费墙曝光用户数 ÷ Agent 访问用户数。 |
| 算法 | `M-AGT-011 / M-AGT-001` |
| 用表 | Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 行为发生日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 47.39%；App 69.53%；总体 68.36% |
| 用户这样问也指它 | Agent付费墙触达率、Agent曝光率 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(paywall_expose_uv) AS num, SUM(agent_visit_uv) AS den,
       SUM(paywall_expose_uv) / NULLIF(SUM(agent_visit_uv), 0) AS paywall_reach_rate
FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### Agent 付费墙提交率（M-AGT-026）

| 项目 | 内容 |
|---|---|
| 含义 | 付费墙提交用户数 ÷ 付费墙曝光用户数。 |
| 算法 | `M-AGT-012 / M-AGT-011` |
| 用表 | Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 行为发生日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 6.97%；App 15.87%；总体 12.39% |
| 用户这样问也指它 | Agent付费墙提交率、Agent提交率 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(paywall_submit_uv) AS num, SUM(paywall_expose_uv) AS den,
       SUM(paywall_submit_uv) / NULLIF(SUM(paywall_expose_uv), 0) AS submit_rate
FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### Agent 提交支付率（M-AGT-016）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 支付用户数 ÷ 付费墙提交用户数，即提交后的支付转化。DS 2026-12-01：转化要写明环节，提交后叫提交支付率，付费墙曝光后叫曝光支付率；只说“支付转化率”时先回问。 |
| 算法 | `M-AGT-013 / M-AGT-012` |
| 用表 | Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 17.62%；App 43.09%；总体 37.51% |
| 用户这样问也指它 | Agent提交支付率、Agent提交后支付率 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(agent_pay_uv) AS num, SUM(paywall_submit_uv) AS den,
       SUM(agent_pay_uv) / NULLIF(SUM(paywall_submit_uv), 0) AS submit_to_pay_rate
FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### Agent ARPPU（M-AGT-017）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 归因 GMV ÷ Agent 支付用户数。 |
| 算法 | `M-AGT-010 / M-AGT-013` |
| 用表 | Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | USD/人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web $41.66；App $26.26；总体 $27.87 |
| 用户这样问也指它 | Agent付费用户ARPPU |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(agent_gmv_usd) AS num, SUM(agent_pay_uv) AS den,
       SUM(agent_gmv_usd) / NULLIF(SUM(agent_pay_uv), 0) AS arppu_usd
FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### Agent 曝光支付率（M-AGT-027）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 支付用户数 ÷ 付费墙曝光用户数，即付费墙曝光后的支付转化（曝光支付率）。 |
| 算法 | `M-AGT-013 / M-AGT-011` |
| 用表 | Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 1.23%；App 6.84%；总体 4.65% |
| 用户这样问也指它 | Agent曝光支付率、Agent支付率 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(agent_pay_uv) AS num, SUM(paywall_expose_uv) AS den,
       SUM(agent_pay_uv) / NULLIF(SUM(paywall_expose_uv), 0) AS pay_rate
FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### Agent 收入占比（M-AGT-018）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 归因 GMV ÷ 全站支付 GMV（同端同日有效订单实收）。是收入贡献，不等于因果增量。 |
| 算法 | `M-AGT-010 / 全站GMV` |
| 用表 | Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 是收入贡献，不等于因果增量。 |
| 实跑 | 11/30 Web 1.47%；App 24.12%；总体 7.10% |
| 用户这样问也指它 | Agent收入占比 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(agent_gmv_usd) AS num, SUM(site_gmv_usd) AS den,
       SUM(agent_gmv_usd) / NULLIF(SUM(site_gmv_usd), 0) AS agent_gmv_share
FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

## 二、支付链路：原子指标

### Agent 访问用户数（M-AGT-001）

| 项目 | 内容 |
|---|---|
| 含义 | 当日进入 Agent 对话页的去重登录用户，创作和支付链路共用。Web：page_name = agent；App：agentV2Chat（新版）或 aiAgentChat（旧版），新旧都算。 |
| 算法 | `SUM(agent_visit_uv)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 行为发生日 |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 6,875；App 7,216；总体 12,053 |
| 用户这样问也指它 | Agent访问用户数、Agent访问UV、Agent活跃用户、Agent DAU |

```sql
SELECT p_date AS stat_date, platform_group,
       agent_visit_uv
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### 付费墙曝光用户数（M-AGT-011）

| 项目 | 内容 |
|---|---|
| 含义 | 当日看到 Agent 订阅弹窗的去重用户。Web：agent 页面的 sub_start，或从 agent 页面跳转的 pricing / billing 访问；App：sub_start_expose 且 sub_feature_code = ai_agent。 |
| 算法 | `SUM(paywall_expose_uv)` |
| 用表 | Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 行为发生日 |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 3,258；App 5,017；总体 8,240 |
| 用户这样问也指它 | Agent付费墙曝光用户数、Agent付费墙触达用户数、Agent曝光UV |

```sql
SELECT p_date AS stat_date, platform_group,
       paywall_expose_uv
FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### 付费墙提交用户数（M-AGT-012）

| 项目 | 内容 |
|---|---|
| 含义 | 当日订阅提交能通过同一 sub_start_id 关联到更早 Agent 曝光的去重用户。 |
| 算法 | `SUM(paywall_submit_uv)` |
| 用表 | Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 行为发生日 |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 227；App 796；总体 1,021 |
| 用户这样问也指它 | Agent付费墙提交用户数、Agent订阅提交UV |

```sql
SELECT p_date AS stat_date, platform_group,
       paywall_submit_uv
FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### Agent 支付用户数（M-AGT-013）

| 项目 | 内容 |
|---|---|
| 含义 | 当日至少有 1 笔 Agent 归因订单的去重用户。 |
| 算法 | `SUM(agent_pay_uv)` |
| 用表 | Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 40；App 343；总体 383 |
| 用户这样问也指它 | Agent支付用户数、Agent付费UV、Agent支付UV |

```sql
SELECT p_date AS stat_date, platform_group,
       agent_pay_uv
FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### Agent 归因订单数（M-AGT-014）

| 项目 | 内容 |
|---|---|
| 含义 | 支付前同日最近一次订阅提交来自 Agent 的有效订单数（订单视角）。 |
| 算法 | `SUM(agent_pay_order_cnt)` |
| 用表 | Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | 单 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 47；App 415；总体 462 |
| 用户这样问也指它 | Agent支付订单数、Agent归因订单数 |

```sql
SELECT p_date AS stat_date, platform_group,
       agent_pay_order_cnt
FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

## 三、创作链路：北极星与漏斗（用户视角）

### Agent 成功创作用户数（M-AGT-004）

| 项目 | 内容 |
|---|---|
| 含义 | 创作北极星。当日至少有 1 个 Agent 生成任务最终成功的去重用户。拆解：访问用户 × 发消息率 × 生成发起率 × 生成成功率。 |
| 算法 | `SUM(success_uv)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 902；App 1,207；总体 2,107 |
| 用户这样问也指它 | Agent成功创作用户数、成功创作用户、Agent北极星 |

```sql
SELECT p_date AS stat_date, platform_group,
       success_uv
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### Agent 使用用户数（M-AGT-002）

| 项目 | 内容 |
|---|---|
| 含义 | 当日在 Agent 发送至少 1 条消息的去重用户，含新建会话和续聊。 |
| 算法 | `SUM(msg_uv)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 消息发送日 |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 4,315；App 6,776；总体 11,022 |
| 用户这样问也指它 | Agent使用用户数、Agent发消息用户数、Agent使用UV |

```sql
SELECT p_date AS stat_date, platform_group,
       msg_uv
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### Agent 使用渗透率（M-AGT-029）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 使用用户数 ÷ 全站注册访问UV（埋点登录账号去重）。 |
| 算法 | `M-AGT-002 / M-USR-008` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 行为发生日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 6.34%；App 26.23%；总体 12.66% |
| 用户这样问也指它 | Agent使用渗透率、Agent渗透率 |

```sql
-- 1. 全站注册访问UV：埋点登录账号 uid 去重（同用户域注册访问UV），按端组 WEB / APP / UNKNOWN 及汇总
WITH site_user AS (
    SELECT p_date AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'WEB'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'APP' ELSE 'UNKNOWN' END AS platform_group,
           CAST(uid AS STRING) AS uid
    FROM mc_prd.ods_pollo_log_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_time,'yyyymmdd') = p_date
      AND event_id IS NOT NULL AND uid IS NOT NULL AND uid <> ''
    GROUP BY p_date, CASE WHEN UPPER(platform_type) = 'WEB' THEN 'WEB'
                          WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'APP' ELSE 'UNKNOWN' END, CAST(uid AS STRING)
),
site_uv AS (
    SELECT stat_date, platform_group, COUNT(DISTINCT uid) AS site_uv FROM site_user GROUP BY stat_date, platform_group
    UNION ALL
    SELECT stat_date, '汇总', COUNT(DISTINCT uid) FROM site_user GROUP BY stat_date
),
-- 2. Agent 侧用户数（创作漏斗日报）
agent AS (
    SELECT p_date AS stat_date, platform_group, msg_uv AS agent_uv
    FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
)
-- 3. 同日同端相除
SELECT s.stat_date, s.platform_group, a.agent_uv, s.site_uv, a.agent_uv / NULLIF(s.site_uv, 0) AS agent_use_penetration
FROM site_uv s
LEFT JOIN agent a ON s.stat_date = a.stat_date AND s.platform_group = a.platform_group
ORDER BY s.stat_date, s.platform_group
```

### 发消息率（M-AGT-005）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 使用用户数 ÷ Agent 访问用户数。 |
| 算法 | `M-AGT-002 / M-AGT-001` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 行为发生日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 62.76%；App 93.90%；总体 91.45% |
| 用户这样问也指它 | Agent发消息率 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(msg_uv) AS num, SUM(agent_visit_uv) AS den,
       SUM(msg_uv) / NULLIF(SUM(agent_visit_uv), 0) AS msg_rate
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### 发起生成用户数（M-AGT-003）

| 项目 | 内容 |
|---|---|
| 含义 | 创建会话后 Agent 成功发起生成工具调用的去重用户。 |
| 算法 | `SUM(gen_uv)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 939；App 1,251；总体 2,188 |
| 用户这样问也指它 | Agent发起生成用户数、Agent生成发起用户数 |

```sql
SELECT p_date AS stat_date, platform_group,
       gen_uv
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### 生成发起率（M-AGT-006）

| 项目 | 内容 |
|---|---|
| 含义 | 发起生成用户数 ÷ Agent 使用用户数。 |
| 算法 | `M-AGT-003 / M-AGT-002` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 行为发生日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 21.76%；App 18.46%；总体 19.85% |
| 用户这样问也指它 | Agent生成发起率 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(gen_uv) AS num, SUM(msg_uv) AS den,
       SUM(gen_uv) / NULLIF(SUM(msg_uv), 0) AS gen_rate
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### Agent 生成成功率（用户）（M-AGT-007）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 成功创作用户数 ÷ 发起生成用户数（用户视角，北极星拆解用）。任务视角另见 Agent 任务成功率。 |
| 算法 | `M-AGT-004 / M-AGT-003` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 96.06%；App 96.48%；总体 96.30% |
| 用户这样问也指它 | Agent生成成功率、Agent用户生成成功率 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(success_uv) AS num, SUM(gen_uv) AS den,
       SUM(success_uv) / NULLIF(SUM(gen_uv), 0) AS success_rate
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

## 四、创作链路：任务视角

### Agent 生成任务数（M-AGT-008）

| 项目 | 内容 |
|---|---|
| 含义 | 当日创建的 Agent 生成任务数，按任务 ID 去重（任务视角）。 |
| 算法 | `SUM(gen_task_cnt)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | 个 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 6,927；App 5,841；总体 12,776 |
| 用户这样问也指它 | Agent生成任务数、Agent生成工具调用任务数 |

```sql
SELECT p_date AS stat_date, platform_group,
       gen_task_cnt
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### Agent 成功任务数（M-AGT-009）

| 项目 | 内容 |
|---|---|
| 含义 | 当日创建且最终成功的生成任务数（任务视角）。 |
| 算法 | `SUM(success_task_cnt)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | 个 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 6,451；App 5,194；总体 11,653 |
| 用户这样问也指它 | Agent成功任务数、Agent生成成功任务数 |

```sql
SELECT p_date AS stat_date, platform_group,
       success_task_cnt
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### Agent 任务成功率（M-AGT-024）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 成功任务数 ÷ Agent 生成任务数（任务视角，与用户视角的 Agent 生成成功率并列，DS 2026-12-01）。 |
| 算法 | `M-AGT-009 / M-AGT-008` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 93.13%；App 88.92%；总体 91.21% |
| 用户这样问也指它 | Agent任务成功率、Agent生成任务成功率 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(success_task_cnt) AS num, SUM(gen_task_cnt) AS den,
       SUM(success_task_cnt) / NULLIF(SUM(gen_task_cnt), 0) AS task_success_rate
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### 失败任务数（M-AGT-020）

| 项目 | 内容 |
|---|---|
| 含义 | 生成任务中最终状态为失败的任务数。 |
| 算法 | `SUM(failed_task_cnt)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | 个 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 476；App 647；总体 1,123 |
| 用户这样问也指它 | Agent失败任务数、Agent生成失败任务数 |

```sql
SELECT p_date AS stat_date, platform_group,
       failed_task_cnt
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### 生成任务失败率（M-AGT-025）

| 项目 | 内容 |
|---|---|
| 含义 | 失败任务数 ÷ 生成任务数；按失败原因拆分时另查明细。 |
| 算法 | `M-AGT-020 / M-AGT-008` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 6.87%；App 11.08%；总体 8.79% |
| 用户这样问也指它 | Agent生成任务失败率、Agent任务失败率 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(failed_task_cnt) AS num, SUM(gen_task_cnt) AS den,
       SUM(failed_task_cnt) / NULLIF(SUM(gen_task_cnt), 0) AS task_fail_rate
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### 生成等待时长 P50 / P90（M-AGT-022）

| 项目 | 内容 |
|---|---|
| 含义 | 单个成功任务的完成时间减去创建时间，取 P50 / P90（秒）；护栏指标。 |
| 算法 | `wait_p50_sec / wait_p90_sec` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | 秒 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web P50 32 秒 / P90 118 秒；App P50 35 秒 / P90 373 秒；总体 P50 33 秒 / P90 149.80 秒 |
| 用户这样问也指它 | Agent生成等待时长、生成等待P90 |

```sql
SELECT p_date AS stat_date, platform_group,
       wait_avg_sec, wait_p50_sec, wait_p90_sec
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

## 五、创作链路：session 视角与价值验证

### 发起生成 session 数（M-AGT-030）

| 项目 | 内容 |
|---|---|
| 含义 | 当日 Agent 成功发起生成工具调用、创建了生成任务的去重 session；跨天续聊按天分别计。 |
| 算法 | `COUNT(DISTINCT thread_id) WHERE 当日有生成任务` |
| 用表 | 待数仓提供 |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；来源表与字段待数仓提供 |
| 时间 | 生成任务创建日 |
| 单位 | 个 |
| 状态 | 草稿（待数仓补齐） |
| 限制 | 暂不可出数：创作漏斗日报没有这一列，已记数仓待办。问到时说明当前不提供，不自行拼算。 |
| 实跑 | — |
| 用户这样问也指它 | Agent发起生成会话数 |

暂无 SQL：数仓未提供所需字段。

### 成功生成 session 数（M-AGT-032）

| 项目 | 内容 |
|---|---|
| 含义 | 当日至少有 1 个生成任务最终成功的去重 session；跨天续聊按天分别计。 |
| 算法 | `SUM(success_session_cnt)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | 个 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 1,047；App 1,451；总体 2,499 |
| 用户这样问也指它 | Agent成功生成会话数 |

```sql
SELECT p_date AS stat_date, platform_group,
       success_session_cnt
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### session 生成成功率（M-AGT-031）

| 项目 | 内容 |
|---|---|
| 含义 | 成功生成 session 数 ÷ 发起生成 session 数（session 视角）。 |
| 算法 | `M-AGT-032 / M-AGT-030` |
| 用表 | 待数仓提供 |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；来源表与字段待数仓提供 |
| 时间 | 生成任务创建日 |
| 单位 | % |
| 状态 | 草稿（待数仓补齐） |
| 限制 | 暂不可出数：分母“发起生成 session 数”数仓未出。问到时说明当前不提供，不自行拼算。 |
| 实跑 | — |
| 用户这样问也指它 | Agent会话生成成功率 |

暂无 SQL：数仓未提供所需字段。

### 采纳 session 数（M-AGT-033）

| 项目 | 内容 |
|---|---|
| 含义 | 成功生成 session 中，当日产出的任意作品（含中间作品）在生成后 24 小时内被下载过的 session 数。 |
| 算法 | `SUM(adopted_session_cnt)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 作品生成日 |
| 单位 | 个 |
| 状态 | 可试用 |
| 限制 | 下载只能追踪 Agent 页面内下载，Pollo 主页下载缺失，会低估采纳（DS 2026-12-01）；当日数在次日定型。 |
| 实跑 | 11/30 Web 277；App 553；总体 831 |
| 用户这样问也指它 | Agent采纳会话数 |

```sql
SELECT p_date AS stat_date, platform_group,
       adopted_session_cnt
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### session 采纳率（M-AGT-019）

| 项目 | 内容 |
|---|---|
| 含义 | 采纳 session 数 ÷ 成功生成 session 数，衡量单次交付的命中率。 |
| 算法 | `M-AGT-033 / M-AGT-032` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 作品生成日 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 下载只能追踪 Agent 页面内下载，Pollo 主页下载缺失，会低估采纳（DS 2026-12-01）；当日数在次日定型。 |
| 实跑 | 11/30 Web 26.46%；App 38.11%；总体 33.25% |
| 用户这样问也指它 | Agent会话采纳率、Session采纳率 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(adopted_session_cnt) AS num, SUM(success_session_cnt) AS den,
       SUM(adopted_session_cnt) / NULLIF(SUM(success_session_cnt), 0) AS session_adoption_rate
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### 产出最终作品 session 数（M-AGT-034）

| 项目 | 内容 |
|---|---|
| 含义 | 当日产出最终作品（Agent 交付给用户的结果，通常是视频）的 session 数。 |
| 算法 | `SUM(final_session_cnt)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 作品生成日 |
| 单位 | 个 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 829；App 471；总体 1,300 |
| 用户这样问也指它 | Agent最终作品会话数 |

```sql
SELECT p_date AS stat_date, platform_group,
       final_session_cnt
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### 最终作品采纳 session 数（M-AGT-035）

| 项目 | 内容 |
|---|---|
| 含义 | 产出最终作品的 session 中，最终作品在生成后 24 小时内被下载过的 session 数。 |
| 算法 | `SUM(final_adopted_session_cnt)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 作品生成日 |
| 单位 | 个 |
| 状态 | 可试用 |
| 限制 | 下载只能追踪 Agent 页面内下载，Pollo 主页下载缺失，会低估采纳（DS 2026-12-01）；当日数在次日定型。 |
| 实跑 | 11/30 Web 179；App 110；总体 289 |
| 用户这样问也指它 | Agent最终作品采纳会话数 |

```sql
SELECT p_date AS stat_date, platform_group,
       final_adopted_session_cnt
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### 最终作品采纳率（M-AGT-036）

| 项目 | 内容 |
|---|---|
| 含义 | 最终作品采纳 session 数 ÷ 产出最终作品 session 数。 |
| 算法 | `M-AGT-035 / M-AGT-034` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 作品生成日 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 下载只能追踪 Agent 页面内下载，Pollo 主页下载缺失，会低估采纳（DS 2026-12-01）；当日数在次日定型。 |
| 实跑 | 11/30 Web 21.59%；App 23.35%；总体 22.23% |
| 用户这样问也指它 | Agent最终作品采纳率 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(final_adopted_session_cnt) AS num, SUM(final_session_cnt) AS den,
       SUM(final_adopted_session_cnt) / NULLIF(SUM(final_session_cnt), 0) AS final_adoption_rate
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### 仅中间作品下载 session 数（M-AGT-037）

| 项目 | 内容 |
|---|---|
| 含义 | 采纳 session 中，只下载过中间作品、没有下载最终作品的 session 数。 |
| 算法 | `SUM(mid_only_download_session_cnt)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 作品生成日 |
| 单位 | 个 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 12；App 11；总体 23 |
| 用户这样问也指它 | Agent仅中间作品下载会话数 |

```sql
SELECT p_date AS stat_date, platform_group,
       mid_only_download_session_cnt
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### 仅中间作品下载占比（M-AGT-038）

| 项目 | 内容 |
|---|---|
| 含义 | 仅中间作品下载 session 数 ÷ 采纳 session 数；上升说明用户拿了半成品就离开。 |
| 算法 | `M-AGT-037 / M-AGT-033` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 作品生成日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 4.33%；App 1.99%；总体 2.77% |
| 用户这样问也指它 | Agent仅中间作品下载占比 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(mid_only_download_session_cnt) AS num, SUM(adopted_session_cnt) AS den,
       SUM(mid_only_download_session_cnt) / NULLIF(SUM(adopted_session_cnt), 0) AS mid_only_download_share
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### 下载用户数（M-AGT-039）

| 项目 | 内容 |
|---|---|
| 含义 | 成功创作用户中，当日产出的任意作品在生成后 24 小时内被下载过的去重用户。 |
| 算法 | `SUM(download_uv)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 作品生成日 |
| 单位 | 人 |
| 状态 | 可试用 |
| 限制 | 下载只能追踪 Agent 页面内下载，Pollo 主页下载缺失，会低估采纳（DS 2026-12-01）；当日数在次日定型。 |
| 实跑 | 11/30 Web 251；App 459；总体 711 |
| 用户这样问也指它 | Agent下载用户数 |

```sql
SELECT p_date AS stat_date, platform_group,
       download_uv
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### 用户采纳率（M-AGT-040）

| 项目 | 内容 |
|---|---|
| 含义 | 下载用户数 ÷ Agent 成功创作用户数；与 session 采纳率方向不一致时，按“用户采纳率 = session 采纳率 × 人均成功生成 session 数 ÷ 下载用户人均采纳 session 数”拆解。 |
| 算法 | `M-AGT-039 / M-AGT-004` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 作品生成日 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 下载只能追踪 Agent 页面内下载，Pollo 主页下载缺失，会低估采纳（DS 2026-12-01）；当日数在次日定型。 |
| 实跑 | 11/30 Web 27.83%；App 38.03%；总体 33.74% |
| 用户这样问也指它 | Agent用户采纳率 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(download_uv) AS num, SUM(success_uv) AS den,
       SUM(download_uv) / NULLIF(SUM(success_uv), 0) AS user_adoption_rate
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### 人均成功生成 session 数（M-AGT-041）

| 项目 | 内容 |
|---|---|
| 含义 | 成功生成 session 数 ÷ Agent 成功创作用户数。 |
| 算法 | `M-AGT-032 / M-AGT-004` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | 个/人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 1.16；App 1.20；总体 1.19 |
| 用户这样问也指它 | Agent人均成功生成会话数 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(success_session_cnt) AS num, SUM(success_uv) AS den,
       SUM(success_session_cnt) / NULLIF(SUM(success_uv), 0) AS sessions_per_success_user
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### 下载用户人均采纳 session 数（M-AGT-042）

| 项目 | 内容 |
|---|---|
| 含义 | 采纳 session 数 ÷ 下载用户数。 |
| 算法 | `M-AGT-033 / M-AGT-039` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 作品生成日 |
| 单位 | 个/人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 1.10；App 1.20；总体 1.17 |
| 用户这样问也指它 | Agent下载用户人均采纳会话数 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(adopted_session_cnt) AS num, SUM(download_uv) AS den,
       SUM(adopted_session_cnt) / NULLIF(SUM(download_uv), 0) AS adopted_sessions_per_download_user
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### 下载作品数 / 下载次数（M-AGT-043）

| 项目 | 内容 |
|---|---|
| 含义 | 按作品去重的下载数 / 按下载事件计的次数；只看规模，不用于计算比率。 |
| 算法 | `按下载日统计` |
| 用表 | 待数仓提供 |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；来源表与字段待数仓提供 |
| 时间 | 下载发生日 |
| 单位 | 个 / 次 |
| 状态 | 草稿（待数仓补齐） |
| 限制 | 暂不可出数：创作漏斗日报本期不出，已记数仓待办。问到时说明当前不提供，不自行拼算。 |
| 实跑 | — |
| 用户这样问也指它 | Agent下载作品数、Agent下载次数 |

暂无 SQL：数仓未提供所需字段。

## 六、诊断、护栏与体验

### 积分不足用户数（M-AGT-044）

| 项目 | 内容 |
|---|---|
| 含义 | 当日在 Agent 中至少 1 次因积分不足无法发起生成的去重用户。Web 可用订阅弹窗 sub_start 的 page_name='agent' 且 sub_passive_reason='insufficient_credits' 识别。 |
| 算法 | `COUNT(DISTINCT user_id) WHERE 积分不足` |
| 用表 | 待数仓提供 |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；来源表与字段待数仓提供 |
| 时间 | 行为发生日 |
| 单位 | 人 |
| 状态 | 草稿（待数仓补齐） |
| 限制 | 暂不可出数：创作漏斗日报该列恒为空，已记数仓待办（接入 sub_start 结构化原因）。问到时说明当前不提供，不自行拼算。 |
| 实跑 | — |
| 用户这样问也指它 | Agent积分不足用户数 |

暂无 SQL：数仓未提供所需字段。

### 积分不足用户占比（M-AGT-021）

| 项目 | 内容 |
|---|---|
| 含义 | 积分不足用户数 ÷ Agent 使用用户数；生成发起率下降时区分是积分拦截还是 Agent 没推进到生成。 |
| 算法 | `M-AGT-044 / M-AGT-002` |
| 用表 | 待数仓提供 |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；来源表与字段待数仓提供 |
| 时间 | 行为发生日 |
| 单位 | % |
| 状态 | 草稿（待数仓补齐） |
| 限制 | 暂不可出数：分子数仓未出。问到时说明当前不提供，不自行拼算。 |
| 实跑 | — |
| 用户这样问也指它 | Agent积分不足用户占比、积分不足率 |

暂无 SQL：数仓未提供所需字段。

### Agent 生成积分消耗（M-AGT-045）

| 项目 | 内容 |
|---|---|
| 含义 | 当日创建的 Agent 生成消耗的计费积分总数。 |
| 算法 | `SUM(credit_cost)` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | 积分 |
| 状态 | 可试用 |
| 限制 | 积分只含新版（V2）计费积分，旧版为空。 |
| 实跑 | 11/30 Web 19,831.21；App 7,767.52；总体 27,598.73 |
| 用户这样问也指它 | Agent积分消耗、Agent生成积分消耗 |

```sql
SELECT p_date AS stat_date, platform_group,
       credit_cost
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
ORDER BY stat_date, platform_group
```

### 单成功创作用户积分消耗（M-AGT-023）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 生成积分消耗 ÷ Agent 成功创作用户数；护栏指标。 |
| 算法 | `M-AGT-045 / M-AGT-004` |
| 用表 | Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；四个维度全部钉住：agent_arch、agent_user_type、sub_status 取“汇总”（App 含新老两版），端看 platform_group；内部账号已在表内剔除（任一规则命中） |
| 时间 | 生成任务创建日 |
| 单位 | 积分/人 |
| 状态 | 可试用 |
| 限制 | 积分只含新版（V2）计费积分，旧版为空。 |
| 实跑 | 11/30 Web 21.99；App 6.44；总体 13.10 |
| 用户这样问也指它 | Agent单成功创作用户积分消耗 |

```sql
-- 由原子列相除；看多天时去掉 stat_date 分组，先合计分子分母再相除
SELECT p_date AS stat_date, platform_group,
       SUM(credit_cost) AS num, SUM(success_uv) AS den,
       SUM(credit_cost) / NULLIF(SUM(success_uv), 0) AS credit_per_success_user
FROM mc_prd.ads_pollo_creation_agent_funnel_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND agent_arch = '汇总' AND agent_user_type = '汇总' AND sub_status = '汇总'   -- 其他维度全部钉住；端看 platform_group
GROUP BY p_date, platform_group
ORDER BY stat_date, platform_group
```

### 对话轮次数（M-AGT-046）

| 项目 | 内容 |
|---|---|
| 含义 | 当日 Agent 中的对话轮次总数；用户每发送一条消息触发一轮，按 run_id 去重。 |
| 算法 | `COUNT(DISTINCT run_id) WHERE submit_type='MESSAGE'` |
| 用表 | Agent 运行明细 `dwd_pollo_creation_agent_run_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；只算用户发消息触发的轮次 submit_type = 'MESSAGE'；关联用户画像表剔除内部账号（任一规则命中）；耗时 = 运行最后更新时间 − 创建时间（近似单轮耗时） |
| 时间 | 消息发送日 |
| 单位 | 轮 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 17,390；App 33,147；总体 50,537 |
| 用户这样问也指它 | Agent对话轮次数 |

```sql
-- 1. 有效用户的对话轮次（用户发消息触发的 run；剔除内部账号）
WITH internal AS (
    SELECT user_id FROM mc_prd.ads_pollo_user_profile_dfp
    WHERE p_date = TO_CHAR(DATEADD(GETDATE(), -1, 'dd'),'yyyymmdd')
      AND (COALESCE(is_internal_user_da,0) = 1 OR COALESCE(is_internal_account,0) = 1)
),
runs AS (
    SELECT r.p_date AS stat_date,
           CASE WHEN r.platform_type = 'WEB' THEN 'WEB' WHEN r.platform_type IN ('IOS','ANDROID') THEN 'APP' ELSE 'UNKNOWN' END AS platform_group,
           r.run_id, r.duration_sec
    FROM mc_prd.dwd_pollo_creation_agent_run_dip r
    LEFT ANTI JOIN internal i ON r.user_id = i.user_id
    WHERE r.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(r.created_time,'yyyymmdd') = r.p_date
      AND r.submit_type = 'MESSAGE'
),
-- 2. 按端组汇总，再加汇总行
by_group AS (
    SELECT stat_date, platform_group, COUNT(DISTINCT run_id) AS turn_cnt, SUM(duration_sec) AS duration_sec
    FROM runs GROUP BY stat_date, platform_group
    UNION ALL
    SELECT stat_date, '汇总', COUNT(DISTINCT run_id), SUM(duration_sec) FROM runs GROUP BY stat_date
)
SELECT stat_date, platform_group, turn_cnt FROM by_group ORDER BY stat_date, platform_group
```

### 对话总耗时（M-AGT-047）

| 项目 | 内容 |
|---|---|
| 含义 | 当日每一轮对话的耗时之和（秒）。 |
| 算法 | `SUM(duration_sec)` |
| 用表 | Agent 运行明细 `dwd_pollo_creation_agent_run_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；只算用户发消息触发的轮次 submit_type = 'MESSAGE'；关联用户画像表剔除内部账号（任一规则命中）；耗时 = 运行最后更新时间 − 创建时间（近似单轮耗时） |
| 时间 | run 开始日 |
| 单位 | 秒 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 628,479；App 694,479；总体 1,322,958 |
| 用户这样问也指它 | Agent对话总耗时 |

```sql
-- 1. 有效用户的对话轮次（用户发消息触发的 run；剔除内部账号）
WITH internal AS (
    SELECT user_id FROM mc_prd.ads_pollo_user_profile_dfp
    WHERE p_date = TO_CHAR(DATEADD(GETDATE(), -1, 'dd'),'yyyymmdd')
      AND (COALESCE(is_internal_user_da,0) = 1 OR COALESCE(is_internal_account,0) = 1)
),
runs AS (
    SELECT r.p_date AS stat_date,
           CASE WHEN r.platform_type = 'WEB' THEN 'WEB' WHEN r.platform_type IN ('IOS','ANDROID') THEN 'APP' ELSE 'UNKNOWN' END AS platform_group,
           r.run_id, r.duration_sec
    FROM mc_prd.dwd_pollo_creation_agent_run_dip r
    LEFT ANTI JOIN internal i ON r.user_id = i.user_id
    WHERE r.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(r.created_time,'yyyymmdd') = r.p_date
      AND r.submit_type = 'MESSAGE'
),
-- 2. 按端组汇总，再加汇总行
by_group AS (
    SELECT stat_date, platform_group, COUNT(DISTINCT run_id) AS turn_cnt, SUM(duration_sec) AS duration_sec
    FROM runs GROUP BY stat_date, platform_group
    UNION ALL
    SELECT stat_date, '汇总', COUNT(DISTINCT run_id), SUM(duration_sec) FROM runs GROUP BY stat_date
)
SELECT stat_date, platform_group, duration_sec FROM by_group ORDER BY stat_date, platform_group
```

### 对话均生成耗时（M-AGT-048）

| 项目 | 内容 |
|---|---|
| 含义 | 对话总耗时 ÷ 对话轮次数（秒/轮）。 |
| 算法 | `M-AGT-047 / M-AGT-046` |
| 用表 | Agent 运行明细 `dwd_pollo_creation_agent_run_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；只算用户发消息触发的轮次 submit_type = 'MESSAGE'；关联用户画像表剔除内部账号（任一规则命中）；耗时 = 运行最后更新时间 − 创建时间（近似单轮耗时） |
| 时间 | run 开始日 |
| 单位 | 秒/轮 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 36.14；App 20.95；总体 26.18 |
| 用户这样问也指它 | Agent对话均耗时、平均每轮对话耗时 |

```sql
-- 1. 有效用户的对话轮次（用户发消息触发的 run；剔除内部账号）
WITH internal AS (
    SELECT user_id FROM mc_prd.ads_pollo_user_profile_dfp
    WHERE p_date = TO_CHAR(DATEADD(GETDATE(), -1, 'dd'),'yyyymmdd')
      AND (COALESCE(is_internal_user_da,0) = 1 OR COALESCE(is_internal_account,0) = 1)
),
runs AS (
    SELECT r.p_date AS stat_date,
           CASE WHEN r.platform_type = 'WEB' THEN 'WEB' WHEN r.platform_type IN ('IOS','ANDROID') THEN 'APP' ELSE 'UNKNOWN' END AS platform_group,
           r.run_id, r.duration_sec
    FROM mc_prd.dwd_pollo_creation_agent_run_dip r
    LEFT ANTI JOIN internal i ON r.user_id = i.user_id
    WHERE r.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(r.created_time,'yyyymmdd') = r.p_date
      AND r.submit_type = 'MESSAGE'
),
-- 2. 按端组汇总，再加汇总行
by_group AS (
    SELECT stat_date, platform_group, COUNT(DISTINCT run_id) AS turn_cnt, SUM(duration_sec) AS duration_sec
    FROM runs GROUP BY stat_date, platform_group
    UNION ALL
    SELECT stat_date, '汇总', COUNT(DISTINCT run_id), SUM(duration_sec) FROM runs GROUP BY stat_date
)
SELECT stat_date, platform_group, turn_cnt, duration_sec, duration_sec / NULLIF(turn_cnt, 0) AS avg_sec_per_turn FROM by_group ORDER BY stat_date, platform_group
```

### session 生成耗时 P50 / P90（M-AGT-049）

| 项目 | 内容 |
|---|---|
| 含义 | 当日发起过生成的 session，其当日所有对话轮次耗时之和，取 P50 / P90；按生成成功 / 失败拆分，失败的等待也计入。 |
| 算法 | `PERCENTILE(单 session 对话耗时)` |
| 用表 | 待数仓提供 |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；来源表与字段待数仓提供 |
| 时间 | run 开始日 |
| 单位 | 秒 |
| 状态 | 草稿（待数仓补齐） |
| 限制 | 暂不可出数：需要“发起生成 session”标记，数仓未出。问到时说明当前不提供，不自行拼算。 |
| 实跑 | — |
| 用户这样问也指它 | Agent会话生成耗时 |

暂无 SQL：数仓未提供所需字段。

## 七、留存

### 首次使用用户数（M-AGT-050）

| 项目 | 内容 |
|---|---|
| 含义 | 当日第一次在 Agent 发送消息的去重用户。 |
| 算法 | `SUM(first_use_uv)` |
| 用表 | Agent 留存日报 `ads_pollo_creation_agent_retention_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；分区即首次使用日；端看 platform_group；观察期未满的回访与留存为空，不填 0；只按新版（V2）首次发消息定义 cohort，数仓待办 |
| 时间 | 首次使用日 |
| 单位 | 人 |
| 状态 | 可试用 |
| 限制 | 2026-11 留存数值明显偏低（11/20 首次使用 7,361 人，D7 仅 0.18%），建议与数仓核对 cohort 与回访口径后再用于结论。 |
| 实跑 | 首次使用日 11/20：总体 7,361 人（Web 5,874，App 1,501） |
| 用户这样问也指它 | Agent首次使用用户数、Agent新用户 |

```sql
-- 观察期未满的回访人数与留存率为空，不填 0
SELECT cohort_date, platform_group, first_use_uv,
       d1_retained_uv, d7_retained_uv, d30_retained_uv, within_7d_retained_uv,
       d1_retention_rate, d7_retention_rate, d30_retention_rate, within_7d_retention_rate
FROM mc_prd.ads_pollo_creation_agent_retention_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'   -- 分区即首次使用日；每天重写近 30 天，D30 在首次使用 + 30 天定型
ORDER BY cohort_date, platform_group
```

### Agent 首次使用留存（D1 / D7 / D30）（M-AGT-051）

| 项目 | 内容 |
|---|---|
| 含义 | 首次使用用户中，第 1 / 7 / 30 天又在 Agent 发消息的比例（点位）；观察期未满为空，不填 0。 |
| 算法 | `d{N}_retained_uv / first_use_uv` |
| 用表 | Agent 留存日报 `ads_pollo_creation_agent_retention_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；分区即首次使用日；端看 platform_group；观察期未满的回访与留存为空，不填 0；只按新版（V2）首次发消息定义 cohort，数仓待办 |
| 时间 | 首次使用日 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 2026-11 留存数值明显偏低（11/20 首次使用 7,361 人，D7 仅 0.18%），建议与数仓核对 cohort 与回访口径后再用于结论。 |
| 实跑 | 首次使用日 11/20（总体）：D1 2.95%（217 人），D7 0.18%（13 人），D30 未满为空 |
| 用户这样问也指它 | Agent留存、Agent D1留存、Agent D7留存、Agent D30留存 |

```sql
-- 观察期未满的回访人数与留存率为空，不填 0
SELECT cohort_date, platform_group, first_use_uv,
       d1_retained_uv, d7_retained_uv, d30_retained_uv, within_7d_retained_uv,
       d1_retention_rate, d7_retention_rate, d30_retention_rate, within_7d_retention_rate
FROM mc_prd.ads_pollo_creation_agent_retention_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'   -- 分区即首次使用日；每天重写近 30 天，D30 在首次使用 + 30 天定型
ORDER BY cohort_date, platform_group
```

### Agent 7 天内留存（M-AGT-052）

| 项目 | 内容 |
|---|---|
| 含义 | 首次使用用户中，首次使用后 7 天内任意一天又在 Agent 发消息的比例；“1 天内留存”与 D1 相同。 |
| 算法 | `within_7d_retained_uv / first_use_uv` |
| 用表 | Agent 留存日报 `ads_pollo_creation_agent_retention_daily_dip` |
| 口径 | 按端组给：Web、App（iOS + Android）、未知、总体；分区即首次使用日；端看 platform_group；观察期未满的回访与留存为空，不填 0；只按新版（V2）首次发消息定义 cohort，数仓待办 |
| 时间 | 首次使用日 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 2026-11 留存数值明显偏低（11/20 首次使用 7,361 人，D7 仅 0.18%），建议与数仓核对 cohort 与回访口径后再用于结论。 |
| 实跑 | 首次使用日 11/20（总体）：7 天内 5.05%（372 人） |
| 用户这样问也指它 | Agent 7日内留存、Agent 1天内留存 |

```sql
-- 观察期未满的回访人数与留存率为空，不填 0
SELECT cohort_date, platform_group, first_use_uv,
       d1_retained_uv, d7_retained_uv, d30_retained_uv, within_7d_retained_uv,
       d1_retention_rate, d7_retention_rate, d30_retention_rate, within_7d_retention_rate
FROM mc_prd.ads_pollo_creation_agent_retention_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'   -- 分区即首次使用日；每天重写近 30 天，D30 在首次使用 + 30 天定型
ORDER BY cohort_date, platform_group
```

## 数仓待办（Agent）

| 事项 | 影响 |
|---|---|
| 支付漏斗日报把未知端并入 App | 支付链路分端 App 含少量未知端 |
| 积分不足恒为空（结构化事件已有） | 积分不足用户数 / 占比暂不出数 |
| 缺“发起生成 session 数”和单 session 耗时 | session 生成成功率、session 生成耗时暂不出数 |
| 下载作品数 / 次数为空 | 暂不出数 |
| 留存只含新版且数值偏低（11/20 cohort D7 0.18%） | 留存可出，交付注明只含新版、待核对 |
| App 内嵌网页（如安卓 Agent 对话页）被上报为 Web（DW-17，DS 定属于 App） | Web 分端含这部分 App 用户，Web 访问偏多、Web 发消息率和付费墙触达率偏低；总体不受影响 |

## 审阅意见

逐张看下来对口径、名称、取数方式有意见，直接写在对应卡片后面或回复给我。
