# Agent 支付漏斗日报：原子指标的生产口径

更新：2026-12-03（DS 与同事评审通过：支付链路以现行归因逻辑为准；访问口径、账单页点击已按评审更正）。供 Agent 多人评审使用：逐个列出 Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` 里每个原子指标在生产代码里是怎么算的，从日报一路追到埋点和订单。代码取自数仓仓库 CNB `bigdata_etl` main 分支（2026-12-03 拉取，链路上的文件自 12-01 起没有改动），链路上的 11 个文件已存一份快照在 [reference/warehouse_code_20261203](../reference/warehouse_code_20261203/README.md)，下文的代码文件都能直接点开。数字是 2026-11-30 的生产实跑。

**结论：日报只做汇总，口径都在上游定好。访问、曝光、提交、归因各只在一处判定，与 DS《Agent付费链路》参考 SQL 一致（Web 归因 GMV 11 月逐日对账 29 天一分不差）。请评审重点看第五节列的 8 个口径选择，其中 App 归因 GMV 有 41% 来自积分包页和其他页面的 Agent 曝光，最值得讨论。**

## 一、数据从哪来

| 层 | 表 | 负责什么 |
|---|---|---|
| 埋点 | `ods_pollo_log_event_dip` | 原始事件 |
| 明细 | Agent 页面访问事实 `dwd_pollo_behavior_agent_visit_dip` | 谁哪天在哪端访问过 Agent 页面（访问只在这里判定） |
| 明细 | 付费墙事件事实 `dwd_pollo_behavior_paywall_event_dip` | 每条曝光、提交事件；`is_agent_expose` 标出 Agent 付费墙曝光（只在这里判定） |
| 明细 | 订单事实 `dwd_pollo_transaction_order_dip` | 有效订单、支付端、实收金额 |
| 明细 | 订单来源证据 `dwd_pollo_transaction_order_source_dip` | 每笔主动付费订单是否归因给 Agent（`is_agent_attributed`，只在这里判定） |
| 汇总 | 用户支付漏斗日汇总 `dws_pollo_transaction_user_funnel_daily_dip` | 用户 × 日 × 端：是否访问 Agent、是否 Agent 曝光、是否 Agent 提交、全站有效订单 |
| 汇总 | Agent 首次使用日快照 `dws_pollo_creation_user_agent_first_use_dfp`、用户付费状态日汇总 `dws_pollo_user_paid_status_daily_dip`、账号维 `dim_pollo_user_account_dfp` | Agent 新老、订阅状态、内部账号 |
| 应用 | Agent 支付漏斗日报 | 按 日 × 端组 × Agent 新老 × 订阅状态 汇总，三个维度都带“汇总”行 |

## 二、日报怎么汇总（[Sq_ads_pollo_transaction_agent_pay_funnel_daily_dip.sql](../reference/warehouse_code_20261203/bigdata_dw/04_ADS/支付链路/Sq_ads_pollo_transaction_agent_pay_funnel_daily_dip.sql)）

1. 从用户支付漏斗日汇总取当天、登录用户（`key_type = 'UID'`）的行，剔除内部账号：仓库规则 `is_internal_account`（账号类型为开发者 / 内部用户）或 DA 规则 `is_internal_user_da`（4 个固定账号或内部邮箱后缀），任一命中即剔除（[账号维代码](../reference/warehouse_code_20261203/bigdata_dw/01_DIM/Sq_dim_pollo_user_account_dfp.sql)）。
2. 按 用户 × 端组 合并：端组 `WEB` = 端为 WEB，`APP` = 其余所有端（iOS、Android、未知、其他）。
3. 从订单来源证据取当天 `is_agent_attributed = 1` 的订单，关联订单事实拿金额，按 用户 × 支付端组 汇总，再挂到第 2 步的用户行上。
4. 挂上 Agent 新老（首次使用日快照）和订阅状态（付费状态日汇总），按三个维度 GROUPING SETS 汇总，人数都是 `COUNT(DISTINCT 用户)`，汇总行跨端去重。

| 维度 | 生产判定 |
|---|---|
| 端组 `platform_group` | WEB / APP（含未知端，数仓待办 DW-10）/ 汇总 |
| Agent 新老 `agent_user_type` | 首次在**新版** Agent（V2）发消息的日期（[首次使用日快照代码](../reference/warehouse_code_20261203/bigdata_dw/03_DWS/creation/Sq_dws_pollo_creation_user_agent_first_use_dfp.sql)）（运行事实 `submit_type = 'MESSAGE'` 最早一次，跨端）：等于当天为 NEW，早于当天为 OLD，从没发过为 NA。只用过旧版 Agent 的用户记 NA。跨零点的运行次日才进来，当天最后几分钟首次发消息的用户当天记 NA |
| 订阅状态 `sub_status` | 当天处于有效订阅（active 或 trialing，含试用）为 PAID，否则 FREE（[付费状态日汇总代码](../reference/warehouse_code_20261203/bigdata_dw/03_DWS/user/Sq_dws_pollo_user_paid_status_daily_dip.sql)） |

## 三、逐个原子指标

### Agent 访问用户数 `agent_visit_uv`（新旧版拆分 `agent_visit_v2_uv` / `agent_visit_v1_uv`）

| 项目 | 内容 |
|---|---|
| 生产口径 | 当天有一条 `page_view`：Web 端 `page_name = 'agent'`；非 Web 端（iOS、Android、未知）`page_name` 为 `agentV2Chat`（新版）或 `aiAgentChat`（旧版）。登录用户 `uid` 去重 |
| 关键条件 | 埋点分区 = 当天且事件日 = 当天；端按埋点 `platform_type`；Web 的 `agent` 页算新版 |
| 代码位置 | [Sq_dwd_pollo_behavior_agent_visit_dip.sql](../reference/warehouse_code_20261203/bigdata_dw/02_DWD/behavior/Sq_dwd_pollo_behavior_agent_visit_dip.sql) → [漏斗日汇总](../reference/warehouse_code_20261203/bigdata_dw/03_DWS/transaction/Sq_dws_pollo_transaction_user_funnel_daily_dip.sql) `av` 段 → [日报](../reference/warehouse_code_20261203/bigdata_dw/04_ADS/支付链路/Sq_ads_pollo_transaction_agent_pay_funnel_daily_dip.sql) `is_agent_visit` |
| 11/30 | Web 6,875；App 7,216（新版 2,110、旧版 5,150）；总体 12,053 |
| 评审结论（DS 2026-12-03） | **口径不对**：Web 漏了 motion、marketing-studio 两个 Agent 页面，正确为 `LOWER(page_name) IN ('agent','motion','marketing-studio')`。另加导航栏点 Agent 标签（`navigation_bar_click` 且 `button_name = 'tab_agent'`，只在 App 出现）。按正确口径 11/30 Web 7,263（剔内部账号；DS 参考 SQL 含内部账号 7,275），App 7,704（页面照旧 agentV2Chat、aiAgentChat，另加只点了导航栏的 488 人），总体 12,919。已记数仓待办 DW-35，知识库 Agent 访问用户及访问率、发消息率、付费墙触达率暂按埋点自算 |

### 全站登录活跃 `active_uv`（只用于对账）

| 项目 | 内容 |
|---|---|
| 生产口径 | [登录用户日活事实](../reference/warehouse_code_20261203/bigdata_dw/02_DWD/behavior/Sq_dwd_pollo_behavior_user_active_dip.sql)：当天有任一埋点事件的登录用户，剔除 MCP 程序调用 `mcp_tool_call` |
| 说明 | 不是 Agent 访问率的分母；知识库的 Agent 访问率分母用埋点注册访问UV |
| 11/30 | Web 67,208；App 25,818；总体 86,249 |

### Agent 付费墙曝光用户数 `paywall_expose_uv`

| 项目 | 内容 |
|---|---|
| 生产口径 | 当天有一条 `is_agent_expose = 1` 的付费墙事件的用户 |
| `is_agent_expose` 判定 | Web：`sub_start` 且 `page_name = 'agent'`；或 `page_view` 账单页 / 定价页（`account/billing`、`pricing`）且来源页 `referrer_page_name = 'agent'`。非 Web（含未知端）：`sub_start_expose` 且 `sub_feature_code = 'ai_agent'`，**不看页面** |
| 关键条件 | 事件日 = 当天；同端；不要求当天访问过 Agent 页面，也不要求在访问之后 |
| 代码位置 | [Sq_dwd_pollo_behavior_paywall_event_dip.sql](../reference/warehouse_code_20261203/bigdata_dw/02_DWD/behavior/Sq_dwd_pollo_behavior_paywall_event_dip.sql)（`is_agent_expose`）→ [漏斗日汇总](../reference/warehouse_code_20261203/bigdata_dw/03_DWS/transaction/Sq_dws_pollo_transaction_user_funnel_daily_dip.sql) `ae` / `aw` 段 |
| 11/30 | Web 3,258；App 5,017；总体 8,240。曝光用户中当天访问过 Agent 页面的比例：Web 97.9%、App 85.6% |
| 评审结论（DS 2026-12-03） | **通过**：DS 用参考 SQL 校验 Web 3,260、App 5,018，与日报只差个位数（日报剔内部账号） |

### Agent 付费墙提交用户数 `paywall_submit_uv`

| 项目 | 内容 |
|---|---|
| 生产口径 | 当天有一条提交（`sub_submit` 或 `refresh_billing_click`），且它的付费墙会话 ID `sub_start_id` 能连到同一用户、同一端、当天、时间不晚于提交的 Agent 曝光 |
| 关键条件 | 端按埋点 `platform_type` 细分，iOS 的提交不会连到 Android 的曝光；`refresh_billing_click` 没有会话 ID，连不上；账单页 / 定价页的 Agent 曝光也没有会话 ID，带不来提交 |
| 代码位置 | [漏斗日汇总](../reference/warehouse_code_20261203/bigdata_dw/03_DWS/transaction/Sq_dws_pollo_transaction_user_funnel_daily_dip.sql) `aw` 段（`is_agent_submit`） |
| 11/30 | Web 227；App 796；总体 1,021 |

### Agent 归因订单数 `agent_pay_order_cnt`、Agent 归因 GMV `agent_gmv_usd`、Agent 支付用户数 `agent_pay_uv`

给业务的完整说明（规则、例子、常见问题）见 Agent 全览的 [Agent 支付怎么归因](Section15_Agent域指标卡全览.md#agent-支付怎么归因给业务的说明)。

| 项目 | 内容 |
|---|---|
| 订单范围 | [订单事实](../reference/warehouse_code_20261203/bigdata_dw/02_DWD/transaction/Sq_dwd_pollo_transaction_order_dip.sql)有效订单（`is_valid_order = 1`：非风控、两套内部规则都没命中）、实付大于 0、收入类别为主动付费（[支付类型字典](../reference/warehouse_code_20261203/bigdata_dw/01_DIM/Sq_dim_pollo_transaction_pay_type_nfn.sql)：除自动续费 RENEW、API、试用外都算，含首订、重新订阅、升级、周期重置、降级、积分包） |
| 归因规则 | 取同一用户、同端组（Web 订单看 Web 提交，其余订单看非 Web 提交）、支付当天、不晚于支付时刻的全部提交，只看最晚那一刻；这一刻的每条提交都要能按 `sub_start_id` 连到当天、不晚于提交的 Agent 曝光，才算 Agent 归因。最后一次提交没有会话 ID（Web 账单页点击）连不到曝光，不归因。代码要求“最后那一刻每条提交都来自 Agent”，是为同一时间戳并列多条提交准备的，11 月实测并列 0 笔，实际效果就是看最后一次提交 |
| 金额 | 订单事实实收 `amount_received_usd`（美元，不扣退款）；订单按支付端分端组 |
| 支付用户 | 有 Agent 归因订单的用户去重 |
| 代码位置 | [Sq_dwd_pollo_transaction_order_source_dip.sql](../reference/warehouse_code_20261203/bigdata_dw/02_DWD/transaction/Sq_dwd_pollo_transaction_order_source_dip.sql)（`ag_sub` / `ag_exp` / `ag_ps` / `ag` 段）→ [日报](../reference/warehouse_code_20261203/bigdata_dw/04_ADS/支付链路/Sq_ads_pollo_transaction_agent_pay_funnel_daily_dip.sql) `ag` 段 |
| 11/30 | 订单 Web 47、App 415；GMV Web $1,666.51、App $9,006.97、总体 $10,673.48；支付用户 Web 40、App 343、总体 383 |
| 评审结论（DS 2026-12-03） | 核心逻辑是“付款前最后一次提交来自 Agent”；代码里“同一时刻混有非 Agent 不归因”只针对同一时间戳并列，11 月实测 0 笔。补一条：最后一次提交是账单页点击时，看点击前最近一次付费墙曝光是否 Agent（DW-36）。按此 11/30 Web 48 单、$1,725.23、41 人，总体 463 单、$10,732.20、384 人 |

### 按归因曝光页拆 GMV：`agent_gmv_v2_usd` / `agent_gmv_v1_usd` / `agent_gmv_credit_page_usd` / `agent_gmv_other_page_usd`

| 项目 | 内容 |
|---|---|
| 生产口径 | 订单归因所连的 Agent 曝光（多条取最早）所在页面：`agent`、`agentV2Chat` 记新版；`aiAgentChat` 记旧版；`creditPacks` 记积分包页；其余记其他页面 |
| 11/30 App | 新版 $955.19、旧版 $4,362.16、积分包页 $3,483.35、其他页面 $206.27（积分包页和其他页面合计占 App 的 41%） |
| 11/30 Web | 全部 $1,666.51 为新版 |

### 全站有效订单数 `site_pay_order_cnt`、全站 GMV `site_gmv_usd`（收入占比分母）

| 项目 | 内容 |
|---|---|
| 生产口径 | 订单事实 `is_valid_order = 1` 且有支付时间，**全部支付类型**（含自动续费、API），实收美元；按支付端分端组；剔除内部账号 |
| 说明 | 分子只含主动付费，分母含续费和 API，所以 Agent 收入占比是“占全站全部收入”。只有 0 元订单、当天又没有任何行为的用户不进日汇总，这类 0 元单不计数（不影响金额） |
| 代码位置 | [漏斗日汇总](../reference/warehouse_code_20261203/bigdata_dw/03_DWS/transaction/Sq_dws_pollo_transaction_user_funnel_daily_dip.sql) `ap` 段 |
| 11/30 | Web $113,061.49（1,885 单）；App $37,345.93（1,489 单）；总体 $150,407.42 |

### 比率（日报直接给，知识库按原子字段重算）

| 字段 | 公式 |
|---|---|
| `paywall_reach_rate` 付费墙触达率 | 曝光用户 ÷ Agent 访问用户 |
| `submit_rate` Agent 付费墙提交率 | 提交用户 ÷ 曝光用户 |
| `submit_to_pay_rate` Agent 提交支付率 | 支付用户 ÷ 提交用户 |
| `pay_conv_rate` Agent 曝光支付率 | 支付用户 ÷ 曝光用户 |
| `arppu_usd` Agent ARPPU | 归因 GMV ÷ 支付用户 |
| `agent_gmv_share` Agent 收入占比 | 归因 GMV ÷ 全站 GMV |
| `expose_visit_cover_rate` 数据质量 | 曝光用户中当天访问过 Agent 页面的比例 |

看多天时先把原子字段加总再相除，不平均每天的比率。

## 四、生产核对（2026-11-30）

| 核对 | 结果 |
|---|---|
| 日报归因 GMV 是否等于订单来源证据的归因订单合计 | 一致：Web 47 单 $1,666.51、App 415 单 $9,006.97；当天没有内部账号的归因订单被剔除 |
| Web 归因 GMV 与 DS 参考 SQL | 11 月逐日对账，29 天一分不差；差异只有 1 笔自动续费、1 笔实付 0 元的升级单（数仓只收主动付费且实付大于 0） |
| 各端提交是否带会话 ID | iOS 99.2%、Android 99.8%、Web 100%；Web 账单页点击 231 次全部不带 |
| 当天有 Agent 曝光但没归因的订单（最后一次提交来自别的付费墙等） | Web：最近一次提交不来自 Agent 曝光 33 单 $2,254.97，支付后才有曝光 19 单 $851.44；App：分别为 71 单 $1,699.68 和 53 单 $946.95 |

## 五、请评审重点看的口径选择

**评审结论（DS 与同事 2026-12-03）**：支付链路指标全部通过，以现行归因逻辑为准。下表各项除已更正的两条（Agent 访问页面、账单页点击）外维持现状；数仓需改的见 DW-35、DW-36。

| 问题 | 现状 | 影响 |
|---|---|---|
| App 的 Agent 曝光不看页面 | 只看 `sub_feature_code = 'ai_agent'`，所以积分包页等页面弹出的、功能码为 ai_agent 的付费墙也算 Agent 曝光 | 11/30 App 归因 GMV $9,006.97 中，积分包页 $3,483.35、其他页面 $206.27，合计 41%。要判断这部分算不算 Agent 带来的收入 |
| 曝光不要求访问过 Agent 页面 | 只要有 Agent 付费墙曝光就算，不要求当天进过 Agent 页 | App 曝光用户只有 85.6% 当天访问过 Agent 页，付费墙触达率（曝光 ÷ 访问）分子分母人群不完全重合 |
| 端组 App 含未知端 | 日报 APP = 非 Web | App 少量混入未知端（数仓待办 DW-10） |
| App 内嵌网页记成 Web | 安卓 App 的 Agent 对话页上报为 Web | Web 访问用户里含这部分 App 用户（数仓待办 DW-17），Web 触达率偏低 |
| 账单页 / 定价页曝光、账单页点击没有会话 ID | 能算曝光，但连不到提交、带不来归因 | 从这条路径付费的订单不归因给 Agent |
| 只在支付当天归因 | 当天没提交、隔天才付的订单不归因 | 偏保守 |
| 最后一次提交是账单页点击 | 账单页点击不带会话 ID，数仓一律不归因。**DS 2026-12-03 定**：看点击前当天最近一次付费墙曝光，是 Agent 的归 Agent | 2026-11 补进 24 单、$1,226.26（已归因 1,634 单、$75,242.42）；知识库用模板 K-135 补算，数仓待办 DW-36 |
| Agent 新老只认新版 | 首次使用 = 首次在新版 V2 发消息 | 只用旧版 Agent 的用户记 NA，App 旧版访问用户（11/30 5,150 人）大多会落在 NA |

另外一处小问题：付费墙事件事实的文件头写“提交只有 Web 带 sub_start_id”，实测 App 提交 99% 以上都带，注释过时，不影响计算。

结果文件：`L5_evals/evidence/section15_agent_pay_funnel_production_check_result.json`。
