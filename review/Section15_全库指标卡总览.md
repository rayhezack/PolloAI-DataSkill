# 全库指标卡总览

由 `scripts/build_catalog.py` 从指标卡、各域全览和取数模板生成，口径改动后重跑即可同步，不要手改本文件。编号只在括号里。

**共 146 个指标，可试用 139 个，全部有可运行的 SQL（取数模板或卡片 SQL），都按 Web / App / 总体出数；草稿和暂停的 7 个不出数。**

怎么读：每张卡先看含义和口径，再看“取数 SQL”。用户、创作、广告、Agent 四个域的卡片下面直接附 SQL；支付域没有逐卡 SQL，卡片写明用哪个取数模板、取哪一列，模板全文在文末附录。

## 一、取数模板一览

| 模板 | 覆盖的指标 | 状态 |
|---|---|---|
| [创作渗透率（K-102）](#模板-k-102) | 创作用户数、创作渗透率、创作访问匹配用户数、创作链路匹配渗透率、注册访问UV | 可试用 |
| [采纳指标（K-104）](#模板-k-104) | 采纳任务数、3日采纳作品数、任务采纳率、作品采纳率、当天采纳任务数、当天采纳作品数、当日作品采纳率 | 可试用 |
| [访客注册转化率（K-105）](#模板-k-105) | 访客注册转化率 | 可试用 |
| [滚动30日访客活跃数与访客 D1 / D3 / D7 点位留存率（K-106）](#模板-k-106) | 访客UV、滚动30日访客活跃数、访客Dn点位留存率 | 可试用 |
| [大盘获客成本 CAC（K-107）](#模板-k-107) | 大盘获客成本 CAC | 可试用 |
| [广告 LTV 与 ROAS（K-109）](#模板-k-109) | 广告消耗、广告注册用户数（Dn）、广告归因GMV（Dn）、广告LTV（Dn）、广告ROAS（Dn） | 可试用 |
| [渠道获客成本 CAC（K-110）](#模板-k-110) | 渠道获客成本 CAC | 可试用 |
| [支付日报（K-113）](#模板-k-113) | 支付GMV、当天实收GMV、当日退款金额、当日退款率（金额）、支付订单数、支付用户数 | 可试用 |
| [续订/续费日报（K-115）](#模板-k-115) | 到期用户数、7日自动续订率、7日自动续费金额、当日自动续订率、7日续订率（财务口径）、到期当日续费金额（财务口径）、7日续费金额（财务口径）、当期续订率（财务口径）、到期应续金额、当日金额续费率、7日金额续费率、当期金额续费率（财务口径）、7日金额续费率（财务口径） | 可试用 |
| [分端支付日报（K-116）](#模板-k-116) | 支付GMV、当天实收GMV、当日退款金额、当日退款率（金额） | 可试用 |
| [创作日报（K-117）](#模板-k-117) | 创作任务数、请求任务数、成功任务数、采纳任务数、成功作品数、3日采纳作品数、积分消耗、创作用户数、生成成本、产出作品数、当天采纳任务数、当天采纳作品数、当日作品采纳率 | 可试用 |
| [分交易类型日报（K-118）](#模板-k-118) | 首订用户数、首订GMV、当日续费金额、当日续订用户数、当日续订订单量、首订订单量、积分包GMV、积分包支付订单量、套餐升级GMV、套餐升级支付订单量 | 可试用 |
| [付费墙漏斗日报（K-119）](#模板-k-119) | 付费墙登录DAU、付费墙曝光率、付费墙提交率、提交支付率 | 可试用 |
| [按支付日追踪退款（K-120）](#模板-k-120) | 支付GMV、按支付日追踪的退款金额、按支付日的订单退款率、按支付日实收GMV | 可试用 |
| [在订用户数与活跃在订用户数（K-121）](#模板-k-121) | 在订用户数、活跃在订用户数 | 可试用 |
| [Agent 支付归因（K-135）](#模板-k-122) | Agent 归因 GMV、Agent 支付用户数、Agent 归因订单数、Agent 提交支付率、Agent ARPPU、Agent 收入占比、Agent 曝光支付率 | 可试用 |

## 二、支付域（45 个）

口径细节见 [支付域口径总览](Section15_支付域口径总览.md)。

**共用规则**：有效订单 `is_valid_order = 1`（已排除内部和测试账号）；大盘含 API；金额 USD、实付含税款和服务费；北京时间，分区和业务日期同时限定；App = iOS + Android，未知单列；续费表五个维度每个都要指定。

### 支付GMV（M-PAY-001）

| 项目 | 内容 |
|---|---|
| 含义 | 有效订单的实付金额（USD），包含税款和服务费，不扣退款，含API。只有做支付转化漏斗分析（主动付费、自动续订）时才剔除 API（R1 创作域 Q1 DS）。 |
| 算法 | `SUM(CAST(amount_received_usd AS DOUBLE))` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date |
| 单位 | USD |
| 状态 | 可试用 |
| 限制 | 包含税款和服务费，不扣退款；不是剔除税费/服务费后的收入，也不等于净利润。 |
| 实跑 | 10/31：$ Web 103,275.55；App 39,072.86；总体 142,348.41 |
| 用户这样问也指它 | GMV、流水、销售额、支付金额、收入、营收、revenue |
| 取数 SQL | [支付日报（K-113）](#模板-k-113)，取 `pay_gmv_usd`；iOS / Android 明细用 [分端支付日报（K-116）](#模板-k-116) |

### 当天实收GMV（M-PAY-002）

| 项目 | 内容 |
|---|---|
| 含义 | 日常报表口径（DS 2026-12-01）。统计日（或期间）的支付GMV减去同一天（或期间）实际发生的退款金额：当天实收GMV = 当日支付GMV − 当日退款金额。退款按退款完成日计，不回写到原支付日，所以数值不会随后续退款回落。仅扣退款，不扣税款、服务费等其他费用，不等于净利润。要分析某批订单的退款情况，用“按支付日实收GMV”（M-PAY-027）。 |
| 算法 | `M-PAY-001 − M-PAY-003   -- 两者取同一统计日/期间，先各自汇总再相减` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | 支付GMV部分：同 M-PAY-001（有效订单，p_date 与 pay_date 双约束）；退款部分：同 M-PAY-003（退款流水表，按退款完成日 event_date）；两部分统计期必须相同；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | 支付GMV按 pay_date、退款按 event_date，都落在同一统计日/期间（UTC+8） |
| 单位 | USD |
| 状态 | 可试用 |
| 限制 | 退款部分分端时用 K-116：退款流水 related_transaction_id 关联订单表 transaction_id 取原订单支付端（2026-10 匹配 2,189/2,190 次，未匹配的单列“未匹配”）。和经营日报的“当日实收”口径一致。 |
| 实跑 | 10/31：$ Web 103,275.55；App 38,457.52；总体 141,733.07 |
| 用户这样问也指它 | 实收GMV、实收、扣退款收入、净收入、net revenue、扣退款后的收入、当日实收GMV |
| 取数 SQL | [支付日报（K-113）](#模板-k-113)，取 `net_gmv_usd`；iOS / Android 明细用 [分端支付日报（K-116）](#模板-k-116) |

### 当日退款金额（M-PAY-003）

| 项目 | 内容 |
|---|---|
| 含义 | 统计日（或期间）内实际完成的退款金额合计，按退款完成日计，不管原订单是哪天支付的（DS 2026-12-01）。部分退款按每次的实际发生额累加。要追踪某天支付的订单后来退了多少，用“按支付日追踪的退款金额”（M-PAY-025）。 |
| 算法 | `SUM(amount_delta_usd)` |
| 用表 | `dwd_pollo_finance_refund_event_dip` |
| 口径 | TO_CHAR(event_date,'yyyymmdd') 在统计期内；p_date 与 event_date 同窗约束（10 月实测捕获日=完成日）；status = 'succeeded'；amount_delta_original <> 0；COALESCE(amount_refunded_cum_original,0) <= COALESCE(amount_total_original,0)；NULLIF(TRIM(related_transaction_id),'') IS NOT NULL；COALESCE(is_internal_account,0) = 0；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | event_date（退款完成日，UTC+8） |
| 单位 | USD |
| 状态 | 可试用 |
| 限制 | 退款表本身没有端别。分端时用 K-116：退款流水 related_transaction_id 关联订单表 transaction_id 取原订单支付端（2026-10 匹配 2,189/2,190 次，未匹配的单列“未匹配”）。分析某批订单的退款按支付日追踪时，直接用订单表退款字段（M-PAY-025），不用本指标。 |
| 实跑 | 10/31：$ Web 0.00；App 615.34；总体 615.34 |
| 用户这样问也指它 | 退款金额、退款、refund、当天退款金额、每日退款 |
| 取数 SQL | [支付日报（K-113）](#模板-k-113)，取 `refund_usd`；iOS / Android 明细用 [分端支付日报（K-116）](#模板-k-116) |

### 当日退款率（金额）（M-PAY-004）

| 项目 | 内容 |
|---|---|
| 含义 | 当日退款金额 ÷ 当日支付GMV，两者取同一统计日（或期间）；分子是当天实际退出去的钱，不要求是当天支付的订单（DS 2026-12-01）。要看某天支付的订单最终退了多少比例，用“按支付日的订单退款率”（M-PAY-026）。 |
| 算法 | `M-PAY-003 / NULLIF(M-PAY-001, 0)` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | 分子同 M-PAY-003，分母同 M-PAY-001，统计期相同；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | 分子按退款完成日、分母按支付日，同一统计期 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 10/31：Web 0.00%；App 1.57%；总体 0.43% |
| 用户这样问也指它 | 退款率、当天退款率、当日退款率 |
| 取数 SQL | [支付日报（K-113）](#模板-k-113)，取 `refund_rate`；iOS / Android 明细用 [分端支付日报（K-116）](#模板-k-116) |

### 支付订单数（M-PAY-005）

| 项目 | 内容 |
|---|---|
| 含义 | 统计期内有效订单的笔数，按订单号 payment_id 去重；含 API 订单和 0 元有效单。 |
| 算法 | `COUNT(DISTINCT payment_id)` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | 单 |
| 状态 | 可试用 |
| 实跑 | 10/31：Web 1,416；App 1,392；总体 2,808 单 |
| 用户这样问也指它 | 订单数、单量、支付订单量 |
| 取数 SQL | [支付日报（K-113）](#模板-k-113)，取 `pay_orders` |

### 支付用户数（M-PAY-006）

| 项目 | 内容 |
|---|---|
| 含义 | 统计日（或期间）内至少有一笔有效支付的去重用户。DS 2026-12-01：“付费用户”默认指本指标，与是否在订阅期无关；某天仍持有有效订阅的人用在订用户数 M-PAY-019。 |
| 算法 | `COUNT(DISTINCT NULLIF(TRIM(CAST(user_id AS STRING)),''))` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 10/31：Web 1,206；App 1,183；总体 2,380 人 |
| 用户这样问也指它 | 付费用户数、付费用户、付费人数、购买人数、支付人数、支付UV |
| 取数 SQL | [支付日报（K-113）](#模板-k-113)，取 `pay_users` |

### 单均价（M-PAY-007）

| 项目 | 内容 |
|---|---|
| 含义 | 支付GMV ÷ 支付订单数。注意它和客单价（M-PAY-008）不是同一个指标。 |
| 算法 | `M-PAY-001 / M-PAY-005` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | 同 M-PAY-001；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | USD/单 |
| 状态 | 可试用 |
| 实跑 | 10/31：$ Web 72.93；App 28.07；总体 50.69 |
| 用户这样问也指它 | 订单均价、AOV、每单金额 |
| 取数 SQL | [支付日报（K-113）](#模板-k-113)，取 `pay_gmv_usd` ÷ `pay_orders` |

### 客单价（M-PAY-008）

| 项目 | 内容 |
|---|---|
| 含义 | 支付GMV ÷ 支付用户数。R1 修订：v1 G-04 的写法是按订单算，已作废。 |
| 算法 | `M-PAY-001 / M-PAY-006` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | 同 M-PAY-001；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | USD/人 |
| 状态 | 可试用 |
| 实跑 | 10/31：$ Web 85.63；App 33.03；总体 59.81 |
| 用户这样问也指它 | ARPPU、人均支付金额、付费用户人均 |
| 取数 SQL | [支付日报（K-113）](#模板-k-113)，取 `pay_gmv_usd` ÷ `pay_users` |

### 日均支付GMV（M-PAY-009）

| 项目 | 内容 |
|---|---|
| 含义 | 统计期内支付GMV总额 ÷ 统计期自然日天数，表示平均每天的支付GMV。 |
| 算法 | `M-PAY-001 / (DATEDIFF(<期间止>, <期间起>, 'dd') + 1)` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | 同 M-PAY-001；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | USD/天 |
| 状态 | 可试用 |
| 实跑 | 10/30~31 两天：$ Web 102,578.70；App 38,747.96；总体 141,326.66 |
| 用户这样问也指它 | 日均GMV、日均收入 |
| 取数 SQL | [支付日报（K-113）](#模板-k-113)，取 期间合计行 `pay_gmv_usd` ÷ 自然日天数 |

### 首订用户数（M-PAY-010）

| 项目 | 内容 |
|---|---|
| 含义 | 统计期内有首次订阅订单（pay_type=NEW_SUB）的去重用户数；重新订阅（RESUBSCRIBE）不算首订，一个用户多笔首订只算 1 人。 |
| 算法 | `COUNT(DISTINCT user_id)` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；UPPER(pay_type) = 'NEW_SUB'；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 2026-10：Web 8,543；App 12,729；总体 21,272 人 |
| 用户这样问也指它 | 新订阅用户、首订人数、新订人数 |
| 取数 SQL | [分交易类型日报（K-118）](#模板-k-118)，取 `pay_type = NEW_SUB` 行的 `users` |

### 首订GMV（M-PAY-011）

| 项目 | 内容 |
|---|---|
| 含义 | 统计期内首次订阅订单（pay_type=NEW_SUB）的实付金额合计，含税款和服务费，不扣退款。 |
| 算法 | `SUM(CAST(amount_received_usd AS DOUBLE))` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；UPPER(pay_type) = 'NEW_SUB'；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | USD |
| 状态 | 可试用 |
| 实跑 | 2026-10：$ Web 416,484.64；App 233,949.50；总体 650,434.14 |
| 用户这样问也指它 | 新订收入 |
| 取数 SQL | [分交易类型日报（K-118）](#模板-k-118)，取 `pay_type = NEW_SUB` 行的 `gmv_usd` |

### 付费墙登录DAU（M-PAY-012）

| 项目 | 内容 |
|---|---|
| 含义 | 付费墙日表中当天有有效行为的登录用户（原名“登录DAU”）。仅作付费墙曝光率等漏斗分母；用户问“登录用户活跃/登录DAU”时按DS 2026-12-01 用埋点uid去重的M-USR-008。DS确认：本表is_active上游同为埋点，与M-USR-008是同一指标口径；10/31两者为96,695对96,779（差0.09%），属加工差异，不是两个业务指标。全站按同人同日去重，分端按各端分别去重。 |
| 算法 | `COUNT(DISTINCT user_id)   -- 按 stat_date 分组；跨天只报人日或日均` |
| 用表 | `ads_pollo_transaction_paywall_user_daily_dip` |
| 口径 | is_active = 1；p_date = TO_CHAR(stat_date,'yyyymmdd')；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | 统计日（UTC+8） |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 10/31：Web 76,377；App 24,958；总体 96,695 |
| 用户这样问也指它 | 付费墙活跃用户、付费墙登录用户 |
| 取数 SQL | [付费墙漏斗日报（K-119）](#模板-k-119)，取 `paywall_active_uv` |

### 付费墙曝光率（M-PAY-013）

| 项目 | 内容 |
|---|---|
| 含义 | 付费墙曝光用户 ÷ 付费墙登录DAU（DS 2026-12-02）：当天看到过付费墙、定价页或账单页的用户占当天活跃登录用户的比例。人数按用户去重，分端按端去重，总体跨端去重。 |
| 算法 | `COUNT(DISTINCT IF(is_paywall_expose = 1, user_id, NULL)) / COUNT(DISTINCT IF(is_active = 1, user_id, NULL))   -- expose_uv / paywall_active_uv` |
| 用表 | `ads_pollo_transaction_paywall_user_daily_dip` |
| 口径 | p_date = TO_CHAR(stat_date,'yyyymmdd')；端（G-20）：Web / App / 总体，模板 K-119；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date（活跃日，UTC+8） |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 10/31：Web 48.39%；App 63.37%；总体 53.44% |
| 用户这样问也指它 | 曝光率、paywall 曝光率 |
| 取数 SQL | [付费墙漏斗日报（K-119）](#模板-k-119)，取 `paywall_expose_rate` |

### 付费墙提交率（M-PAY-014）

| 项目 | 内容 |
|---|---|
| 含义 | 当天看到过付费墙的用户中，在付费墙点击过提交的比例：提交用户 ÷ 曝光用户；人数按用户去重，分端按端去重，总体跨端去重。 |
| 算法 | `COUNT(DISTINCT IF(is_paywall_submit = 1, user_id, NULL)) / COUNT(DISTINCT IF(is_paywall_expose = 1, user_id, NULL))   -- submit_uv / expose_uv` |
| 用表 | `ads_pollo_transaction_paywall_user_daily_dip` |
| 口径 | p_date = TO_CHAR(stat_date,'yyyymmdd')；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date（活跃日，UTC+8） |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 10/31：Web 9.43%；App 10.79%；总体 9.93% |
| 用户这样问也指它 | 提交率 |
| 取数 SQL | [付费墙漏斗日报（K-119）](#模板-k-119)，取 `paywall_submit_rate` |

### 提交支付率（M-PAY-015）

| 项目 | 内容 |
|---|---|
| 含义 | 付费墙提交后的支付转化：当天在付费墙点过提交的用户中，当天有主动支付的比例：支付用户 ÷ 提交用户；人数按用户去重，只含主动付费（DS 2026-12-01 命名为提交支付率，转化须写明环节）。 |
| 算法 | `COUNT(DISTINCT IF(is_pay = 1, user_id, NULL)) / COUNT(DISTINCT IF(is_paywall_submit = 1, user_id, NULL))   -- pay_uv / submit_uv` |
| 用表 | `ads_pollo_transaction_paywall_user_daily_dip` |
| 口径 | p_date = TO_CHAR(stat_date,'yyyymmdd')；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date（活跃日，UTC+8） |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 只统计主动付费链路，自动扣费（RENEW）按设计不在内。存在不提交直接支付的情况，所以比率可能超过 100%。DS 2026-12-03：付费墙日表支付字段应与订单表主动支付（剔除 RENEW 与 API）完全一致，当前漏约 2% 的支付用户（DW-18）；大盘主动付费链的提交支付率分子改用订单表主动支付用户（M-PAY-042）。 |
| 实跑 | 10/31：Web 22.52%；App 43.55%；总体 29.63% |
| 用户这样问也指它 | 提交→支付率、提交后支付率、支付成功率、提交转化率 |
| 取数 SQL | [付费墙漏斗日报（K-119）](#模板-k-119)，取 `submit_pay_rate` |

### 到期用户数（M-PAY-016）

| 项目 | 内容 |
|---|---|
| 含义 | 当天订阅到期的用户数，即用户续订率的分母。订阅数仅作另行分析，不用于当前用户续订率。 |
| 算法 | `SUM(expire_user_cnt)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date 与 stat_date（到期日）双约束；5 个 rollup 维度全部钉住（默认 'ALL'）；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date 为订阅到期日（到期 cohort），不是扣费日 |
| 单位 | 人（跨天相加为人·天） |
| 状态 | 可试用 |
| 实跑 | 10/31 到期批次：Web 583；App 804；总体 1,387 人 |
| 用户这样问也指它 | 到期数、到期人数、到期订阅 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `expire_users` |

### 7日自动续订率（M-PAY-017）

| 项目 | 内容 |
|---|---|
| 含义 | 业务口径。到期 cohort 中在 [到期−1, 到期+7]（共 9 天）内自动续费（RENEW）的用户占比。窗口提前 1 天是因为业务会在到期前一天提前扣费。 |
| 算法 | `SUM(renew_7d_auto_user_cnt) / SUM(expire_user_cnt)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date 与 stat_date（到期日）双约束；is_7d_closed = 1；5 个 rollup 维度全部钉住；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date 为订阅到期日（到期 cohort），不是扣费日；看到期后 [到期−1, 到期+7] 内的续订/续费 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 默认口径（DS 2026-12-01）：续订/续费比率默认只看自动扣费；四类合计只在用户明确要财务口径时给，且只按到期cohort。本指标是7日的默认续订率；财务口径用7日续订率（财务口径）M-PAY-021，并同时给当期续订率（财务口径）M-PAY-024。 |
| 实跑 | 10/31 到期批次：Web 54.20%；App 52.49%；总体 53.21% |
| 用户这样问也指它 | 7日续订率、7日自动续订率、自动续订率 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `r7_auto_renewal_rate` |

### 7日自动续费金额（M-PAY-018）

| 项目 | 内容 |
|---|---|
| 含义 | 默认口径（DS 2026-12-01）：“7日续费金额”默认指本指标，即一批到期用户在 [到期−1, 到期+7] 内自动扣费（RENEW）的金额。四类合计只在明确要财务口径时用“7日续费金额（财务口径）”M-PAY-023。 |
| 算法 | `SUM(renew_7d_auto_amount_usd)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date 与 stat_date（到期日）双约束；is_7d_closed = 1；5 个 rollup 维度全部钉住；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date 为订阅到期日（到期 cohort），不是扣费日；看到期后 [到期−1, 到期+7] 内的续订/续费 |
| 单位 | USD |
| 状态 | 可试用 |
| 实跑 | 10/31 到期批次：$ Web 17,102.51；App 4,252.39；总体 21,354.90 |
| 用户这样问也指它 | 7日续费金额、7日续费、自动续费金额、自动续费GMV、7日自动扣费金额 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `r7_auto_amount_usd` |

### 在订用户数（M-PAY-019）

| 项目 | 内容 |
|---|---|
| 含义 | 统计日仍持有有效订阅的用户数，是存量口径（R0 P4、R1 Q2）。 |
| 算法 | `SUM(vpu)   -- 钉住 client_type/country/borderline_tag = '汇总' 后只剩一行` |
| 用表 | `ads_pollo_user_active_daily_dip` |
| 口径 | client_type = '汇总'（或具体端）；country = '汇总'（或具体国家）；borderline_tag = '汇总'；p_date = TO_CHAR(stat_date,'yyyymmdd')；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | 统计日（UTC+8） |
| 单位 | 人 |
| 状态 | 可试用 |
| 限制 | 时点值，不能跨天相加。期间口径取期末那天的值或日均值，并写明取的是哪一种。 |
| 实跑 | 10/31：Web 62,337；App 14,061；总体 76,398 |
| 用户这样问也指它 | 有效订阅用户、存量订阅用户、有效权益用户、VPU、在订用户 |
| 取数 SQL | [在订用户数与活跃在订用户数（K-121）](#模板-k-121)，取 `subscribed_users` |

### 当日自动续订率（M-PAY-020）

| 项目 | 内容 |
|---|---|
| 含义 | 默认口径（DS 2026-12-01）：当日自动扣费续订用户数 ÷ 当天到期用户数，统一用续费表，分子是到期批次的“当日自动扣费”字段（当天到期、到期前 1 天到当天续上的那一笔），和分母是同一批订阅（数仓 2026-12-01 确认维持此口径）。四类合计的财务口径另见当期续订率（财务口径）。 |
| 算法 | `SUM(renew_same_day_auto_user_cnt) / NULLIF(SUM(expire_user_cnt), 0)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date 与 stat_date（到期日）双约束且到期日 <= 昨日；5 个 rollup 维度全部钉住（默认 'ALL'）；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date 为订阅到期日（到期批次，数仓 2026-12-01 确认维持） |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 分子只算当天到期订阅按时续上的自动扣费，不等于当天全部自动扣费（后者见当日续费金额/用户/订单，按付款日取订单表）。 |
| 实跑 | 10/31 到期批次：Web 40.14%；App 48.38%；总体 44.92% |
| 用户这样问也指它 | 当日续订率、当天续订率、当天自动续订率、当日业务续订率 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `sd_auto_renewal_rate` |

### 7日续订率（财务口径）（M-PAY-021）

| 项目 | 内容 |
|---|---|
| 含义 | 财务口径（DS 2026-12-01）：四类合计（自动扣费、升级、降级、周期重置）只按到期cohort看，仅在用户明确要“财务口径”时使用，且当期与7日两个都输出。Section12 DS确认：续订用户数/到期用户数，按用户而非订阅。全续订类型包括自动扣费、升级、重置、降级，不含RESUBSCRIBE。按到期日cohort统计，7日窗沿用[到期-1,到期+7]。 |
| 算法 | `SUM(renew_7d_user_cnt) / NULLIF(SUM(expire_user_cnt),0)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date与stat_date双约束；is_7d_closed=1；五个rollup维度全部钉住，默认ALL；分子分母同批到期cohort，零分母返回NULL；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date为订阅到期日，不是扣费日。 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 续订率看用户比例；续费金额另见M-PAY-022/023。业务只看自动续订时用M-PAY-017，不把全类型和自动续订混用。 |
| 实跑 | 10/31 到期批次：Web 55.75%；App 52.86%；总体 54.07% |
| 用户这样问也指它 | 7日财务续订率、财务7日续订率、全类型7日续订率 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `r7_fin_renewal_rate`（财务口径） |

### 到期当日续费金额（财务口径）（M-PAY-022）

| 项目 | 内容 |
|---|---|
| 含义 | 到期cohort口径，仅在明确问“某批到期用户当天续了多少”时使用；日常“当日续费金额”按自然日看 M-PAY-028（DS 2026-12-01）。到期cohort在[到期-1,到期]内续上下一周期的实收金额，含自动、升级、重置、降级；金额直接汇总，单位USD。Section12明确字段renew_same_day_amount_usd，不自行增加金额比率分母。 |
| 算法 | `SUM(renew_same_day_amount_usd)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date与stat_date双约束且到期日<=昨日；五个rollup维度全部钉住，默认ALL；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date为到期日cohort，不是当天发生的全部扣款。 |
| 单位 | USD |
| 状态 | 可试用 |
| 实跑 | 10/31 到期批次：$ Web 16,078.80；App 3,981.07；总体 20,059.87 |
| 用户这样问也指它 | 到期当日续费、到期cohort当日续费金额、当期续费金额、当日财务续费金额、当期财务续费金额 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `sd_all4_amount_usd`（财务口径） |

### 7日续费金额（财务口径）（M-PAY-023）

| 项目 | 内容 |
|---|---|
| 含义 | 财务口径（DS 2026-12-01）：只在用户明确要财务口径时使用，并与当期续费金额（到期当日续费金额）一起输出；默认的7日续费金额看自动扣费 M-PAY-018。到期cohort在[到期-1,到期+7]内续上下一周期的实收金额，含自动、升级、重置、降级；只汇总已成熟到期日期。不是续订人数比率，不自行除以应续金额。 |
| 算法 | `SUM(renew_7d_amount_usd)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date与stat_date双约束；is_7d_closed=1；五个rollup维度全部钉住，默认ALL；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date为到期日cohort。 |
| 单位 | USD |
| 状态 | 可试用 |
| 实跑 | 10/31 到期批次：$ Web 19,325.60；App 4,413.03；总体 23,738.63 |
| 用户这样问也指它 | 7日财务续费金额、财务7日续费金额、全类型7日续费金额 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `r7_all4_amount_usd`（财务口径） |

### 当期续订率（财务口径）（M-PAY-024）

| 项目 | 内容 |
|---|---|
| 含义 | 财务口径（DS 2026-12-01）：四类合计（自动扣费、升级、降级、周期重置）只按到期cohort看，仅在用户明确要“财务口径”时使用，且当期与7日两个都输出。到期用户中，在 [到期−1, 到期] 内以四类任一方式续上的用户占比：当期续订用户 ÷ 当期到期用户。日常“当日续订率”看自动扣费的 M-PAY-020。 |
| 算法 | `SUM(renew_same_day_user_cnt) / NULLIF(SUM(expire_user_cnt),0)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date 与 stat_date（到期日）双约束且到期日 <= 昨日；五个 rollup 维度全部钉住，默认 ALL；分子分母同批到期日期，零分母 NULL；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date 为到期日 cohort |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 10/31 到期批次：Web 41.68%；App 48.51%；总体 45.64% |
| 用户这样问也指它 | 当期财务续订率、财务当期续订率、到期当日续订率、当日财务续订率 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `sd_fin_renewal_rate`（财务口径） |

### 按支付日追踪的退款金额（M-PAY-025）

| 项目 | 内容 |
|---|---|
| 含义 | 分析用（DS 2026-12-01）。某天（或期间）支付的有效订单，到取数当天为止累计被退了多少钱，退款回写到原订单的支付日。用于分析“某天/某批订单的退款问题是否严重”，不用于日常报表。 |
| 算法 | `SUM(CAST(refund_usd_amount AS DOUBLE))` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（原订单支付日；退款归到支付日） |
| 单位 | USD |
| 状态 | 可试用 |
| 限制 | 最近几天的数值会随后续退款继续上升，交付时注明“退款数据截至 yyyy-mm-dd”。 |
| 实跑 | 2026-10（取数日 12-02）：$ Web 78,529.64；App 36,974.70；总体 115,504.34 |
| 用户这样问也指它 | 订单退款追踪、按支付日退款、支付日退款金额、订单cohort退款 |
| 取数 SQL | [按支付日追踪退款（K-120）](#模板-k-120)，取 `paydate_refund_usd` |

### 按支付日的订单退款率（M-PAY-026）

| 项目 | 内容 |
|---|---|
| 含义 | 分析用（DS 2026-12-01）。某天（或期间）支付的订单中，累计被退款的金额占这批订单支付GMV的比例。 |
| 算法 | `M-PAY-025 / NULLIF(M-PAY-001, 0)` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | 分子分母同一批支付日的有效订单；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 2026-10（取数日 12-02）：Web 2.57%；App 3.49%；总体 2.81% |
| 用户这样问也指它 | 订单退款率、支付日退款率、订单cohort退款率 |
| 取数 SQL | [按支付日追踪退款（K-120）](#模板-k-120)，取 `paydate_refund_rate` |

### 按支付日实收GMV（M-PAY-027）

| 项目 | 内容 |
|---|---|
| 含义 | 分析用（DS 2026-12-01）。某天（或期间）支付的有效订单，扣掉这些订单到取数当天为止的累计退款后剩下的金额；不扣税款、服务费。数值会随后续退款回落。 |
| 算法 | `SUM(CAST(revenue_usd_amount AS DOUBLE))` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（退款归到支付日） |
| 单位 | USD |
| 状态 | 可试用 |
| 限制 | 近期数值会随后续退款下降，须注明“退款数据截至 yyyy-mm-dd”；日常报表用当天实收GMV。 |
| 实跑 | 2026-10（取数日 12-02）：$ Web 2,972,081.31；App 1,021,208.09；总体 3,993,289.39 |
| 用户这样问也指它 | 订单实收GMV、支付日实收GMV、订单cohort实收 |
| 取数 SQL | [按支付日追踪退款（K-120）](#模板-k-120)，取 `paydate_net_gmv_usd` |

### 当日续费金额（M-PAY-028）

| 项目 | 内容 |
|---|---|
| 含义 | 当天实际发生的全部自动扣费（RENEW），按付款日统计，不限定到期日，包括到期后才补扣成功的（DS 2026-12-01；数仓建议按付款日从订单表取）。 |
| 算法 | `SUM(CAST(amount_received_usd AS DOUBLE))` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；UPPER(pay_type) = 'RENEW'；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（付款日，UTC+8） |
| 单位 | USD |
| 状态 | 可试用 |
| 限制 | 和到期批次的当日自动续订率不是同一批订阅，不能拿本指标除以到期用户；续订率用续费表（M-PAY-020/032）。用户数跨日相加为人·天。 |
| 实跑 | 2026-10：$ Web 773,884.71；App 160,430.73；总体 934,315.44 |
| 用户这样问也指它 | 当日续费、当天续费金额、当日自动续费金额、当日自动扣费金额、自动扣费金额 |
| 取数 SQL | [分交易类型日报（K-118）](#模板-k-118)，取 `pay_type = RENEW` 行的 `gmv_usd` |

### 当日续订用户数（M-PAY-029）

| 项目 | 内容 |
|---|---|
| 含义 | 当天实际发生的全部自动扣费（RENEW），按付款日统计，不限定到期日，包括到期后才补扣成功的（DS 2026-12-01；数仓建议按付款日从订单表取）。 |
| 算法 | `COUNT(DISTINCT user_id)` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；UPPER(pay_type) = 'RENEW'；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（付款日，UTC+8） |
| 单位 | 人 |
| 状态 | 可试用 |
| 限制 | 和到期批次的当日自动续订率不是同一批订阅，不能拿本指标除以到期用户；续订率用续费表（M-PAY-020/032）。用户数跨日相加为人·天。 |
| 实跑 | 2026-10：Web 17,277；App 7,124；总体 24,355 人 |
| 用户这样问也指它 | 当日续订人数、当天续订用户数、当日自动续订用户数、当日自动扣费用户数 |
| 取数 SQL | [分交易类型日报（K-118）](#模板-k-118)，取 `pay_type = RENEW` 行的 `users` |

### 当日续订订单量（M-PAY-030）

| 项目 | 内容 |
|---|---|
| 含义 | 当天实际发生的全部自动扣费（RENEW），按付款日统计，不限定到期日，包括到期后才补扣成功的（DS 2026-12-01；数仓建议按付款日从订单表取）。 |
| 算法 | `COUNT(DISTINCT payment_id)` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；UPPER(pay_type) = 'RENEW'；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（付款日，UTC+8） |
| 单位 | 单 |
| 状态 | 可试用 |
| 限制 | 和到期批次的当日自动续订率不是同一批订阅，不能拿本指标除以到期用户；续订率用续费表（M-PAY-020/032）。用户数跨日相加为人·天。 |
| 实跑 | 2026-10：Web 17,933；App 14,666；总体 32,599 单 |
| 用户这样问也指它 | 当日续订订单数、当天续订订单量、当日自动续订订单量、当日自动扣费订单量 |
| 取数 SQL | [分交易类型日报（K-118）](#模板-k-118)，取 `pay_type = RENEW` 行的 `orders` |

### 到期应续金额（M-PAY-031）

| 项目 | 内容 |
|---|---|
| 含义 | 统计日（或期间）当天订阅到期的用户，按本周期价格应续的金额合计（USD）。普通续费取本周期实际扣款；升级/降级/周期重置等变更单取套餐标价；缺价时用相邻周期实收兜底。是金额续费率的分母。 |
| 算法 | `SUM(expire_amount_usd)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date 与 stat_date（到期日）双约束；5 个 rollup 维度全部钉住（默认 'ALL'）；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date 为订阅到期日 |
| 单位 | USD |
| 状态 | 可试用 |
| 限制 | 部分订阅用了兜底价格（price_fallback_sub_cnt），20261030/31 分别为 32/14 个。 |
| 实跑 | 10/31 到期批次：$ Web 39,206.40；App 10,834.56；总体 50,040.96 |
| 用户这样问也指它 | 应续金额、到期金额、到期应续费金额 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `expire_amount_usd` |

### 当日金额续费率（M-PAY-032）

| 项目 | 内容 |
|---|---|
| 含义 | 默认口径（DS 2026-12-01）：当日自动扣费金额 ÷ 当天到期应续金额，统一用续费表，分子是到期批次的“当日自动扣费”字段（当天到期、到期前 1 天到当天续上的那一笔），和分母是同一批订阅（数仓 2026-12-01 确认维持此口径）。四类合计的财务口径另见当期续费率（财务口径）。 |
| 算法 | `SUM(renew_same_day_auto_amount_usd) / NULLIF(SUM(expire_amount_usd), 0)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date 与 stat_date（到期日）双约束且到期日 <= 昨日；5 个 rollup 维度全部钉住（默认 'ALL'）；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date 为订阅到期日（到期批次，数仓 2026-12-01 确认维持） |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 分子只算当天到期订阅按时续上的自动扣费，不等于当天全部自动扣费（后者见当日续费金额/用户/订单，按付款日取订单表）。 |
| 实跑 | 10/31 到期批次：Web 35.42%；App 35.83%；总体 35.51% |
| 用户这样问也指它 | 当天金额续费率、当日续费金额率、当日金额续订率 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `sd_auto_amount_renewal_rate` |

### 7日金额续费率（M-PAY-033）

| 项目 | 内容 |
|---|---|
| 含义 | 默认口径（DS 2026-12-01）：续订/续费比率默认只看自动扣费；四类合计只在用户明确要财务口径时给，且只按到期cohort。到期用户在 [到期−1, 到期+7] 内自动扣费（RENEW）的金额 ÷ 这批到期用户的应续金额；只用 7 日观察窗已结束的到期日。 |
| 算法 | `SUM(renew_7d_auto_amount_usd) / NULLIF(SUM(expire_amount_usd), 0)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date 与 stat_date（到期日）双约束；is_7d_closed = 1；5 个 rollup 维度全部钉住；零分母返回 NULL；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date 为订阅到期日（到期 cohort） |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 10/31 到期批次：Web 43.62%；App 39.25%；总体 42.67% |
| 用户这样问也指它 | 7日续费金额率、7日金额续订率、7日自动扣费金额续费率 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `r7_auto_amount_renewal_rate` |

### 当期金额续费率（财务口径）（M-PAY-034）

| 项目 | 内容 |
|---|---|
| 含义 | 财务口径（DS 2026-12-01）：四类合计（自动扣费、升级、降级、周期重置）只按到期cohort看，仅在用户明确要“财务口径”时使用，且当期与7日两个都输出。当期续费率 = 当期续费金额 ÷ 当期到期应付金额：到期用户在 [到期−1, 到期] 内以四类任一方式续上的金额 ÷ 这批到期用户的应续金额。 |
| 算法 | `SUM(renew_same_day_amount_usd) / NULLIF(SUM(expire_amount_usd), 0)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date 与 stat_date（到期日）双约束且到期日 <= 昨日；5 个 rollup 维度全部钉住；零分母返回 NULL；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date 为订阅到期日（到期 cohort） |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 10/31 到期批次：Web 41.01%；App 36.74%；总体 40.09% |
| 用户这样问也指它 | 当期续费率、财务当期续费率、当期财务续费率 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `sd_fin_amount_renewal_rate`（财务口径） |

### 7日金额续费率（财务口径）（M-PAY-035）

| 项目 | 内容 |
|---|---|
| 含义 | 财务口径（DS 2026-12-01）：四类合计（自动扣费、升级、降级、周期重置）只按到期cohort看，仅在用户明确要“财务口径”时使用，且当期与7日两个都输出。7日续费率 = 到期用户的 7 日续费金额 ÷ 当期到期应付金额：到期用户在 [到期−1, 到期+7] 内以四类任一方式续上的金额 ÷ 这批到期用户的应续金额；只用 7 日观察窗已结束的到期日。 |
| 算法 | `SUM(renew_7d_amount_usd) / NULLIF(SUM(expire_amount_usd), 0)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date 与 stat_date（到期日）双约束；is_7d_closed = 1；5 个 rollup 维度全部钉住；零分母返回 NULL；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date 为订阅到期日（到期 cohort） |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 10/31 到期批次：Web 49.29%；App 40.73%；总体 47.44% |
| 用户这样问也指它 | 7日财务续费率、财务7日续费率 |
| 取数 SQL | [续订/续费日报（K-115）](#模板-k-115)，取 `r7_fin_amount_renewal_rate`（财务口径） |

### 首订订单量（M-PAY-036）

| 项目 | 内容 |
|---|---|
| 含义 | 统计期内首次订阅订单（pay_type=NEW_SUB）的笔数，按订单号去重；重新订阅不算。交易类型维度可拆任意类型；本卡为常问类型单列（DS 2026-12-01）。 |
| 算法 | `COUNT(DISTINCT payment_id)` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；UPPER(pay_type) = 'NEW_SUB'；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | 单 |
| 状态 | 可试用 |
| 实跑 | 2026-10：Web 8,544；App 12,729；总体 21,273 单 |
| 用户这样问也指它 | 首订订单数、首订单量、新订订单量 |
| 取数 SQL | [分交易类型日报（K-118）](#模板-k-118)，取 `pay_type = NEW_SUB` 行的 `orders` |

### 积分包GMV（M-PAY-037）

| 项目 | 内容 |
|---|---|
| 含义 | 统计期内积分包订单（pay_type=ADDON）的实付金额合计，含税款和服务费，不扣退款。交易类型维度可拆任意类型；本卡为常问类型单列（DS 2026-12-01）。 |
| 算法 | `SUM(CAST(amount_received_usd AS DOUBLE))` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；UPPER(pay_type) = 'ADDON'；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | USD |
| 状态 | 可试用 |
| 实跑 | 2026-10：$ Web 652,602.46；App 594,684.66；总体 1,247,287.12 |
| 用户这样问也指它 | 积分包收入、积分包金额、加量包GMV、addon GMV |
| 取数 SQL | [分交易类型日报（K-118）](#模板-k-118)，取 `pay_type = ADDON` 行的 `gmv_usd` |

### 积分包支付订单量（M-PAY-038）

| 项目 | 内容 |
|---|---|
| 含义 | 统计期内积分包订单（pay_type=ADDON）的笔数，按订单号去重。交易类型维度可拆任意类型；本卡为常问类型单列（DS 2026-12-01）。 |
| 算法 | `COUNT(DISTINCT payment_id)` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；UPPER(pay_type) = 'ADDON'；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | 单 |
| 状态 | 可试用 |
| 实跑 | 2026-10：Web 6,835；App 12,740；总体 19,575 单 |
| 用户这样问也指它 | 积分包订单量、积分包订单数、加量包订单量 |
| 取数 SQL | [分交易类型日报（K-118）](#模板-k-118)，取 `pay_type = ADDON` 行的 `orders` |

### 套餐升级GMV（M-PAY-039）

| 项目 | 内容 |
|---|---|
| 含义 | 统计期内套餐升级订单（pay_type=UPGRADE）的实付金额合计（升级补差价），含税款和服务费，不扣退款。交易类型维度可拆任意类型；本卡为常问类型单列（DS 2026-12-01）。 |
| 算法 | `SUM(CAST(amount_received_usd AS DOUBLE))` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；UPPER(pay_type) = 'UPGRADE'；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | USD |
| 状态 | 可试用 |
| 限制 | 含少量被数仓误判为升级的 iOS 首次订阅（子类型 FIRST_SUB，2026-10 共 59 单、$2,295），已记数仓待办 DW-09；修正前按 pay_type 计入并在交付时注明。 |
| 实跑 | 2026-10：$ Web 545,161.68；App 36,485.47；总体 581,647.15 |
| 用户这样问也指它 | 升级GMV、套餐升级金额、升级收入 |
| 取数 SQL | [分交易类型日报（K-118）](#模板-k-118)，取 `pay_type = UPGRADE` 行的 `gmv_usd` |

### 套餐升级支付订单量（M-PAY-040）

| 项目 | 内容 |
|---|---|
| 含义 | 统计期内套餐升级订单（pay_type=UPGRADE）的笔数，按订单号去重。交易类型维度可拆任意类型；本卡为常问类型单列（DS 2026-12-01）。 |
| 算法 | `COUNT(DISTINCT payment_id)` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；UPPER(pay_type) = 'UPGRADE'；p_date 与 pay_date 双约束；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | 单 |
| 状态 | 可试用 |
| 限制 | 含少量被数仓误判为升级的 iOS 首次订阅（子类型 FIRST_SUB，2026-10 共 59 单、$2,295），已记数仓待办 DW-09；修正前按 pay_type 计入并在交付时注明。 |
| 实跑 | 2026-10：Web 6,640；App 752；总体 7,392 单 |
| 用户这样问也指它 | 套餐升级订单量、升级订单量、套餐升级订单数、升级订单数、升级支付订单量 |
| 取数 SQL | [分交易类型日报（K-118）](#模板-k-118)，取 `pay_type = UPGRADE` 行的 `orders` |

### 主动付费GMV（M-PAY-041）

| 项目 | 内容 |
|---|---|
| 含义 | 大盘支付GMV 剔除自动扣费（RENEW）和 API 后的实付金额，即用户主动下单付费的部分（DS 2026-12-03）。按付款日，含税款和服务费，不扣退款。是大盘主动付费链（登录访问UV × 付费墙曝光率 × 付费墙提交率 × 提交支付率 × 客单价）的拆解目标。 |
| 算法 | `SUM(CAST(amount_received_usd AS DOUBLE))` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；UPPER(pay_type) NOT IN ('RENEW', 'API')；p_date 与 pay_date 双约束；端（G-20）：支付端 pay_platform，WEB 为 Web，IOS / ANDROID 为 App；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | USD |
| 状态 | 可试用 |
| 限制 | 取订单表，不取付费墙日表 gmv_usd：付费墙日表漏掉部分当天支付用户，金额约少 1.7%，已记数仓待办 DW-18。 |
| 实跑 | 2026-12-03 生产实跑（analysis/sql/大盘主动付费链.sql，analysis_chain_active_pay_gmv_result.json）：2026-11-16~22 合计 $ Web 531,218.90；App 198,062.35；总体 729,281.25；与独立查询一致；付费墙日表 gmv_usd 同期 Web 521,565.91（少 1.8%，DW-18） |
| 用户这样问也指它 | 主动付费金额、主动支付GMV、主动支付金额、主动收入 |
| 取数 SQL | 分析工具 SQL：[analysis/sql/大盘主动付费链.sql](../analysis/sql/大盘主动付费链.sql) |

### 主动支付用户数（M-PAY-042）

| 项目 | 内容 |
|---|---|
| 含义 | 当天有主动付费（剔除自动扣费 RENEW 和 API）且实付金额大于 0 的去重用户，取订单表（DS 2026-12-03）。是大盘主动付费链里提交支付率的分子、客单价的分母。跨天相加为人日。 |
| 算法 | `COUNT(DISTINCT IF(amount_usd > 0, user_id, NULL))   -- amount_usd = 用户当天主动付费实付合计` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | is_valid_order = 1；UPPER(pay_type) NOT IN ('RENEW', 'API')；p_date 与 pay_date 双约束；端（G-20）：支付端 pay_platform；总体按天跨端去重；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | pay_date（支付日，UTC+8） |
| 单位 | 人 |
| 状态 | 可试用 |
| 限制 | 付费墙日表 is_pay（提交支付率卡的分子）比本指标少约 2%（DW-18），数仓修复前两者不等。 |
| 实跑 | 2026-12-03 生产实跑（同上）：2026-11-16~22 人日 Web 6,011；App 5,087；总体 11,062；付费墙日表 is_pay 同期 Web 5,897（少 1.9%，DW-18） |
| 用户这样问也指它 | 主动付费用户数、主动支付UV、主动付费UV |
| 取数 SQL | 分析工具 SQL：[analysis/sql/大盘主动付费链.sql](../analysis/sql/大盘主动付费链.sql) |

### 主动付费客单价（M-PAY-043）

| 项目 | 内容 |
|---|---|
| 含义 | 主动付费GMV ÷ 主动支付用户数（同一期间、同端），即大盘主动付费链里的“客单价”。与大盘客单价（支付GMV ÷ 支付用户数，含自动扣费和 API）不同。 |
| 算法 | `M-PAY-041 / M-PAY-042` |
| 用表 | `dwd_pollo_transaction_order_detail_view` |
| 口径 | 同 M-PAY-041；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | 统计日（UTC+8） |
| 单位 | USD |
| 状态 | 可试用 |
| 实跑 | 2026-12-03 生产实跑（同上）：2026-11-16~22 Web 88.37；App 38.94；总体 65.93 美元 |
| 用户这样问也指它 | 主动付费ARPPU、主动客单价 |
| 取数 SQL | 分析工具 SQL：[analysis/sql/大盘主动付费链.sql](../analysis/sql/大盘主动付费链.sql) |

### 当日续订客单价（M-PAY-044）

| 项目 | 内容 |
|---|---|
| 含义 | 到期批次中到期当日自动续费金额 ÷ 当日自动续订用户数，即自动续费链（到期用户数 × 当日自动续订率 × 当日续订客单价）的最后一环（DS 2026-12-03）。 |
| 算法 | `SUM(renew_same_day_auto_amount_usd) / NULLIF(SUM(renew_same_day_auto_user_cnt), 0)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date 与 stat_date（到期日）双约束且到期日 <= 昨日；5 个 rollup 维度全部钉住（默认 'ALL'）；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date 为订阅到期日（到期 cohort） |
| 单位 | USD |
| 状态 | 可试用 |
| 实跑 | 2026-12-03 生产实跑（analysis/sql/自动续费链.sql，analysis_chain_auto_renew_gmv_result.json）：到期日 2026-11-16~22 Web 44.54；App 11.34；总体 29.01 美元 |
| 用户这样问也指它 | 当日自动续订客单价 |
| 取数 SQL | 分析工具 SQL：[analysis/sql/自动续费链.sql](../analysis/sql/自动续费链.sql) |

### 7日续订客单价（M-PAY-045）

| 项目 | 内容 |
|---|---|
| 含义 | 到期批次中 7 日内自动续费金额 ÷ 7 日自动续订用户数，即自动续费链 7 日窗口的最后一环（DS 2026-12-03）。 |
| 算法 | `SUM(renew_7d_auto_amount_usd) / NULLIF(SUM(renew_7d_auto_user_cnt), 0)` |
| 用表 | `ads_pollo_transaction_renewal_cohort_daily_dip` |
| 口径 | p_date 与 stat_date（到期日）双约束；is_7d_closed = 1；5 个 rollup 维度全部钉住；端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体 |
| 时间 | stat_date 为订阅到期日（到期 cohort） |
| 单位 | USD |
| 状态 | 可试用 |
| 实跑 | 2026-12-03 生产实跑（同上，is_7d_closed = 1）：到期日 2026-11-16~22 Web 46.01；App 11.46；总体 29.88 美元 |
| 用户这样问也指它 | 7日自动续订客单价 |
| 取数 SQL | 分析工具 SQL：[analysis/sql/自动续费链.sql](../analysis/sql/自动续费链.sql) |

## 三、用户域（9 个）

口径细节和维度见 [用户域全览](Section15_用户域指标卡全览.md)。

**共用规则**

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
| 取数模板 | [滚动30日访客活跃数与访客 D1 / D3 / D7 点位留存率（K-106）](#模板-k-106) |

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

### 访客注册转化率（M-USR-003）

| 项目 | 内容 |
|---|---|
| 含义 | 当日注册用户数 ÷ 当日访客UV。 |
| 算法 | 注册用户数 ÷ 埋点访客UV，同日同端 |
| 口径 | 分子用画像表（同注册用户数），按注册端分端；分母用埋点表对 `anon_id` 去重，事件日 = 分区日，剔除 MCP 程序调用和机器访客（同数仓规则），`platform_type` = web 为 Web、其余为 App，总体跨端去重（DS 2026-12-02） |
| 时间 | 统计日 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 是“当日新注册 ÷ 访客总量”的比率，不是逐个访客关联的注册漏斗。剔机器访客后 Web 分母和用户活跃日表只差约 8 人。“访问注册率”按本指标理解（访客登录占比已删除）。 |
| 实跑 | 10/31 Web 25.30%（30,014 ÷ 118,621）；App 24.00%（6,755 ÷ 28,142）；总体 25.69%（36,769 ÷ 143,116）。11/30 总体 20.60%（27,073 ÷ 131,447） |
| 用户这样问也指它 | 注册转化率、访客注册率、新注册转化率 |
| 取数模板 | [访客注册转化率（K-105）](#模板-k-105) |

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
| 取数模板 | [滚动30日访客活跃数与访客 D1 / D3 / D7 点位留存率（K-106）](#模板-k-106) |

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
| 取数模板 | [在订用户数与活跃在订用户数（K-121）](#模板-k-121) |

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
| 取数模板 | [滚动30日访客活跃数与访客 D1 / D3 / D7 点位留存率（K-106）](#模板-k-106) |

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
| 取数模板 | [创作渗透率（K-102）](#模板-k-102) |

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

## 四、创作域（23 个）

口径细节和维度见 [创作域全览](Section15_创作域指标卡全览.md)。

**共用规则**

| 规则 | 内容 |
|---|---|
| 有效任务 | 只算 `is_valid_task = 1`：只排除内部账号和内部 IP。被风控/审核拦截、失败的任务都算一次创作 |
| API | 创作大盘含 API 任务；专项分析才剔除 |
| 擦边 | 擦边任务算有效任务，只作分析维度，默认不剔除 |
| 时间 | 北京时间；任务类指标按任务创建日，当天采纳按采纳发生日；分区和业务日期同时限定 |
| 端别 | 每张卡都按 Web、App、总体给（DS 2026-12-02）：任务的 `platform_type`，WEB 为 Web，IOS / ANDROID 为 App，其余为未知（只计入总体）；用户问哪个端给哪个端。人数类总体跨端去重，各端相加不等于总体 |
| 采纳 | 问采纳类指标时，采纳日口径（当天采纳任务、作品）和 3 日口径（按任务创建日）一起给，写明日期含义；3 日口径最近 3 天还没走完，数会偏低（DS 2026-12-02） |
| 维度 | 创作端、擦边标记、积分类型三个维度可试用（DS 2026-12-01） |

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
| 取数模板 | [创作日报（K-117）](#模板-k-117) |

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
| 取数模板 | [创作日报（K-117）](#模板-k-117) |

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
| 取数模板 | [创作日报（K-117）](#模板-k-117) |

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
| 取数模板 | [采纳指标（K-104）](#模板-k-104)；[创作日报（K-117）](#模板-k-117) |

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
| 取数模板 | [创作日报（K-117）](#模板-k-117) |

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
| 取数模板 | [采纳指标（K-104）](#模板-k-104)；[创作日报（K-117）](#模板-k-117) |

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
| 取数模板 | [创作日报（K-117）](#模板-k-117) |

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
| 取数模板 | [创作渗透率（K-102）](#模板-k-102)；[创作日报（K-117）](#模板-k-117) |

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
| 取数模板 | [创作渗透率（K-102）](#模板-k-102) |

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
| 取数模板 | [创作渗透率（K-102）](#模板-k-102) |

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
| 取数模板 | [创作渗透率（K-102）](#模板-k-102) |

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
| 取数模板 | [采纳指标（K-104）](#模板-k-104) |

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
| 取数模板 | [采纳指标（K-104）](#模板-k-104) |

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
| 取数模板 | [创作日报（K-117）](#模板-k-117) |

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
| 取数模板 | [创作日报（K-117）](#模板-k-117) |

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
| 取数模板 | [采纳指标（K-104）](#模板-k-104)；[创作日报（K-117）](#模板-k-117) |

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
| 取数模板 | [采纳指标（K-104）](#模板-k-104)；[创作日报（K-117）](#模板-k-117) |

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
| 取数模板 | [采纳指标（K-104）](#模板-k-104)；[创作日报（K-117）](#模板-k-117) |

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

## 五、广告域（17 个）

口径细节和维度见 [广告域全览](Section15_广告域指标卡全览.md)。

**共用规则**

| 规则 | 内容 |
|---|---|
| 分端 | 按 Web、App、总体给；表里没有汇总行，总体 = Web + App；App 的渠道值“汇总”是明细行，不能过滤 |
| 平台 | 不做平台限制，Web、App 都用全部广告平台 |
| 数据成熟 | 统计截到 T-2；Dn 窗口还要求投放日 + N ≤ 昨日；all 是截至取数日的累计 |
| 先汇总再相除 | 所有比率都先合计分子分母再相除，不平均各天、各渠道的比率 |
| 展示、点击为空 | Yahoo 展示、点击整列为空，google/bing/naver 也有少量空行；点击率、单次点击成本、点击注册率只用有值的行 |
| 空值 | 成本或注册为空不等于 0，不能说成“免费获客” |
| 暂停与删除 | 千次展示成本暂停观测；ROI 已删除，不算 LTV/CAC，也不把 ROI 自动换成 ROAS |

### 广告消耗（M-AD-001）

| 项目 | 内容 |
|---|---|
| 含义 | 广告投放花费（USD），按投放日（花费日）统计。 |
| 算法 | `SUM(cost_usd)` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤） |
| 时间 | 投放日 stat_date（UTC+8；花费沿用广告账户时区） |
| 单位 | USD |
| 状态 | 可试用 |
| 实跑 | 10/31 Web $19,774.89；App $9,449.59；总体 $29,224.48 |
| 用户这样问也指它 | 投放消耗、花费、spend、cost、广告花费 |
| 取数模板 | [广告 LTV 与 ROAS（K-109）](#模板-k-109) |

```sql
-- 1. 每天每端（Web / App）
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end, SUM(cost_usd) AS cost_usd
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
    GROUP BY p_date, source_end
)
-- 2. 加上总体（投放日表没有汇总行，总体 = Web + App）
SELECT stat_date, source_end, cost_usd FROM daily_end
UNION ALL
SELECT stat_date, '总体', SUM(cost_usd) FROM daily_end GROUP BY stat_date
ORDER BY stat_date, source_end
```

### 展示数（M-AD-002）

| 项目 | 内容 |
|---|---|
| 含义 | 广告展示次数，按投放日统计。 |
| 算法 | `SUM(impressions)` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤） |
| 时间 | 投放日 stat_date |
| 单位 | 次 |
| 状态 | 可试用 |
| 限制 | 部分平台没有展示数据（Yahoo 整列为空，google/bing/naver 少量行为空），这些行不贡献展示数。 |
| 实跑 | 10/31 Web 456,005；App 1,875,365；总体 2,331,370 |
| 用户这样问也指它 | 曝光、impressions、展示量 |

```sql
-- 1. 每天每端（Web / App）
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end, SUM(impressions) AS impressions
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
    GROUP BY p_date, source_end
)
-- 2. 加上总体（投放日表没有汇总行，总体 = Web + App）
SELECT stat_date, source_end, impressions FROM daily_end
UNION ALL
SELECT stat_date, '总体', SUM(impressions) FROM daily_end GROUP BY stat_date
ORDER BY stat_date, source_end
```

### 点击数（M-AD-003）

| 项目 | 内容 |
|---|---|
| 含义 | 广告点击次数，按投放日统计。 |
| 算法 | `SUM(clicks)` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤） |
| 时间 | 投放日 stat_date |
| 单位 | 次 |
| 状态 | 可试用 |
| 限制 | Yahoo 等平台没有点击数据，这些行不贡献点击数。 |
| 实跑 | 10/31 Web 74,818；App 28,608；总体 103,426 |
| 用户这样问也指它 | clicks、点击量 |

```sql
-- 1. 每天每端（Web / App）
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end, SUM(clicks) AS clicks
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
    GROUP BY p_date, source_end
)
-- 2. 加上总体（投放日表没有汇总行，总体 = Web + App）
SELECT stat_date, source_end, clicks FROM daily_end
UNION ALL
SELECT stat_date, '总体', SUM(clicks) FROM daily_end GROUP BY stat_date
ORDER BY stat_date, source_end
```

### 点击率 CTR（M-AD-015）

| 项目 | 内容 |
|---|---|
| 含义 | 点击数 ÷ 展示数。只用展示有值的行（Yahoo 等无展示数据的平台不参与）。 |
| 算法 | `SUM(IF(impressions IS NOT NULL, clicks, NULL)) / NULLIF(SUM(impressions), 0)` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤）；只用 impressions 非空的行 |
| 时间 | 投放日 stat_date |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 先合计再相除，不平均各平台的 CTR。 |
| 实跑 | 10/31 Web 16.41%；App 1.53%；总体 4.44% |
| 用户这样问也指它 | CTR、点击率、广告点击率 |

```sql
-- 只用展示有值的行：Yahoo 等平台展示、点击整列为空，不能参与
-- 1. 每天每端（Web / App）的分子、分母
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end,
           SUM(IF(impressions IS NOT NULL, clicks, NULL)) AS num,
           SUM(impressions) AS den
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
    GROUP BY p_date, source_end
),
-- 2. 加上总体（投放日表没有汇总行，总体 = Web + App）
daily AS (
    SELECT stat_date, source_end, num, den FROM daily_end
    UNION ALL
    SELECT stat_date, '总体', SUM(num), SUM(den) FROM daily_end GROUP BY stat_date
)
SELECT stat_date, source_end, num, den, num / NULLIF(den, 0) AS ctr
FROM daily
ORDER BY stat_date, source_end
```

### 单次点击成本 CPC（M-AD-016）

| 项目 | 内容 |
|---|---|
| 含义 | 花费 ÷ 点击数。花费只取点击有值的行，避免 Yahoo 等没有点击数据的花费进分子。 |
| 算法 | `SUM(IF(clicks IS NOT NULL, cost_usd, NULL)) / NULLIF(SUM(clicks), 0)` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤）；花费只取 clicks 非空的行 |
| 时间 | 投放日 stat_date |
| 单位 | USD/次 |
| 状态 | 可试用 |
| 限制 | 先合计再相除。 |
| 实跑 | 10/31 Web $0.260；App $0.330；总体 $0.280 |
| 用户这样问也指它 | CPC、点击成本、单次点击成本 |

```sql
-- 花费只取点击有值的行，避免 Yahoo 等没有点击数据的花费进分子
-- 1. 每天每端（Web / App）的分子、分母
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end,
           SUM(IF(clicks IS NOT NULL, cost_usd, NULL)) AS num,
           SUM(clicks) AS den
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
    GROUP BY p_date, source_end
),
-- 2. 加上总体（投放日表没有汇总行，总体 = Web + App）
daily AS (
    SELECT stat_date, source_end, num, den FROM daily_end
    UNION ALL
    SELECT stat_date, '总体', SUM(num), SUM(den) FROM daily_end GROUP BY stat_date
)
SELECT stat_date, source_end, num, den, num / NULLIF(den, 0) AS cpc_usd
FROM daily
ORDER BY stat_date, source_end
```

### 千次展示成本 CPM（M-AD-017）

状态：暂停；全览中没有卡片。

### 广告安装数（M-AD-009）

| 项目 | 内容 |
|---|---|
| 含义 | App 广告带来的安装数。只有 App 有安装，Web 为空。 |
| 算法 | `SUM(install_cnt)` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤） |
| 时间 | 投放日 stat_date |
| 单位 | 次 |
| 状态 | 可试用 |
| 限制 | Web 没有安装数，输出为空；总体等于 App。 |
| 实跑 | 10/31 Web 空；App 6,634；总体 6,634 |
| 用户这样问也指它 | 安装、installs、激活、安装数 |

```sql
-- 只有 App 有安装数，Web 为空
-- 1. 每天每端（Web / App）
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end, SUM(install_cnt) AS installs
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
    GROUP BY p_date, source_end
)
-- 2. 加上总体（投放日表没有汇总行，总体 = Web + App）
SELECT stat_date, source_end, installs FROM daily_end
UNION ALL
SELECT stat_date, '总体', SUM(installs) FROM daily_end GROUP BY stat_date
ORDER BY stat_date, source_end
```

### 单次安装成本 CPI（M-AD-010）

| 项目 | 内容 |
|---|---|
| 含义 | App 广告花费 ÷ 安装数。花费只取安装有值的行。 |
| 算法 | `SUM(IF(install_cnt IS NOT NULL, cost_usd, NULL)) / NULLIF(SUM(install_cnt), 0)` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤）；只有 App 有安装数 |
| 时间 | 投放日 stat_date |
| 单位 | USD/次 |
| 状态 | 可试用 |
| 限制 | Web 输出为空；总体等于 App。 |
| 实跑 | 10/31 Web 空；App $1.424；总体 $1.424 |
| 用户这样问也指它 | CPI、单次安装成本、安装成本 |

```sql
-- 只有 App 有安装数；花费只取安装有值的行，Web 输出为空
-- 1. 每天每端（Web / App）的分子、分母
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end,
           SUM(IF(install_cnt IS NOT NULL, cost_usd, NULL)) AS num,
           SUM(install_cnt) AS den
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
    GROUP BY p_date, source_end
),
-- 2. 加上总体（投放日表没有汇总行，总体 = Web + App）
daily AS (
    SELECT stat_date, source_end, num, den FROM daily_end
    UNION ALL
    SELECT stat_date, '总体', SUM(num), SUM(den) FROM daily_end GROUP BY stat_date
)
SELECT stat_date, source_end, num, den, num / NULLIF(den, 0) AS cpi_usd
FROM daily
ORDER BY stat_date, source_end
```

### 广告注册用户数（Dn）（M-AD-004）

| 项目 | 内容 |
|---|---|
| 含义 | 投放后 N 天内注册的广告归因用户（注册日 − 投放日 ≤ N），只含广告带来的注册，不含自然注册。N 可取 0/14/30/60/90/180/360/all，不说明时用 D0。 |
| 算法 | `SUM(reg_user_cnt_d{N})` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤）；有限 N 还要求投放日 + N ≤ 昨日；all 为截至取数日累计，不称最终值 |
| 时间 | 投放日 stat_date |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 10/31 D0 Web 18,933；App 4,474；总体 23,407 |
| 用户这样问也指它 | 归因注册用户、广告带来的注册、投放注册数、归因用户、广告注册数 |
| 取数模板 | [广告 LTV 与 ROAS（K-109）](#模板-k-109) |

```sql
-- 窗口 D0；看 D14/D30 等时换成 reg_user_cnt_d14 …，并加成熟限制 p_date <= 取数日 −(N+1) 天；all 用 reg_user_cnt_all
-- 1. 每天每端（Web / App）
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end, SUM(reg_user_cnt_d0) AS reg_users_d0
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
    GROUP BY p_date, source_end
)
-- 2. 加上总体（投放日表没有汇总行，总体 = Web + App）
SELECT stat_date, source_end, reg_users_d0 FROM daily_end
UNION ALL
SELECT stat_date, '总体', SUM(reg_users_d0) FROM daily_end GROUP BY stat_date
ORDER BY stat_date, source_end
```

### 点击注册率（M-AD-018）

| 项目 | 内容 |
|---|---|
| 含义 | D0 广告归因注册数 ÷ 点击数。注册只取点击有值的行。 |
| 算法 | `SUM(IF(clicks IS NOT NULL, reg_user_cnt_d0, NULL)) / NULLIF(SUM(clicks), 0)` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤）；注册只取 clicks 非空的行 |
| 时间 | 投放日 stat_date |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 是同一天的注册与点击之比，不是逐个点击追踪的转化率。 |
| 实跑 | 10/31 Web 25.04%；App 15.64%；总体 22.44% |
| 用户这样问也指它 | 点击注册率、点击转化率、点击注册转化率 |

```sql
-- 注册只取点击有值的行；注册为投放当天的广告归因注册（D0）
-- 1. 每天每端（Web / App）的分子、分母
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end,
           SUM(IF(clicks IS NOT NULL, reg_user_cnt_d0, NULL)) AS num,
           SUM(clicks) AS den
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
    GROUP BY p_date, source_end
),
-- 2. 加上总体（投放日表没有汇总行，总体 = Web + App）
daily AS (
    SELECT stat_date, source_end, num, den FROM daily_end
    UNION ALL
    SELECT stat_date, '总体', SUM(num), SUM(den) FROM daily_end GROUP BY stat_date
)
SELECT stat_date, source_end, num, den, num / NULLIF(den, 0) AS click_signup_rate
FROM daily
ORDER BY stat_date, source_end
```

### 大盘获客成本 CAC（M-AD-007）

| 项目 | 内容 |
|---|---|
| 含义 | 当天广告花费 ÷ 当天广告归因注册数（注册日 = 投放日，reg_user_cnt_d0），同一张投放日表计算。只含广告带来的注册，不含自然注册。期间先合计花费和注册再相除。 |
| 算法 | `SUM(cost_usd) / NULLIF(SUM(reg_user_cnt_d0), 0)` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤）；零分母返回 NULL |
| 时间 | 投放日 stat_date（花费与注册同一天） |
| 单位 | USD/广告归因注册用户 |
| 状态 | 可试用 |
| 限制 | 旧口径（注册日表）已于 2026-12-01 作废，旧结果 10/31 Web $1.006 不再使用。 |
| 实跑 | 10/31 Web $1.044；App $2.112；总体 $1.249 |
| 用户这样问也指它 | CAC、获客成本、大盘总CAC、Web CAC、大盘CAC、App CAC、广告获客成本 |
| 取数模板 | [大盘获客成本 CAC（K-107）](#模板-k-107) |

```sql
-- CAC = 当天花费 ÷ 当天广告归因注册（注册日 = 投放日）；只含广告带来的注册
-- 1. 每天每端（Web / App）的分子、分母
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end,
           SUM(cost_usd) AS num,
           SUM(reg_user_cnt_d0) AS den
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
    GROUP BY p_date, source_end
),
-- 2. 加上总体（投放日表没有汇总行，总体 = Web + App）
daily AS (
    SELECT stat_date, source_end, num, den FROM daily_end
    UNION ALL
    SELECT stat_date, '总体', SUM(num), SUM(den) FROM daily_end GROUP BY stat_date
)
SELECT stat_date, source_end, num, den, num / NULLIF(den, 0) AS cac_usd
FROM daily
ORDER BY stat_date, source_end
```

### 渠道获客成本 CAC（M-AD-014）

| 项目 | 内容 |
|---|---|
| 含义 | 某个广告平台的花费 ÷ 该平台当天广告归因注册数，按端 × 平台给。期间先合计再相除。 |
| 算法 | `SUM(cost_usd) / NULLIF(SUM(reg_user_cnt_d0), 0)` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；注册为 0 时返回 NULL，不当成 0 或免费获客 |
| 时间 | 投放日 stat_date |
| 单位 | USD/广告归因注册用户 |
| 状态 | 可试用 |
| 实跑 | Web google $0.97、bing $1.69；App meta $2.09、asa $1.31（section15_cac_delivery_k110_result.json） |
| 用户这样问也指它 | 渠道CAC、广告渠道CAC、Google渠道CAC、按渠道获客成本 |
| 取数模板 | [渠道获客成本 CAC（K-110）](#模板-k-110) |

```sql
-- 渠道 CAC：按端 × 平台，期间先合计再相除；注册为 0 时返回空
SELECT source_end, LOWER(ad_platform) AS ad_platform,
       SUM(cost_usd) AS cost_usd,
       SUM(reg_user_cnt_d0) AS reg_users,
       SUM(cost_usd) / NULLIF(SUM(reg_user_cnt_d0), 0) AS channel_cac_usd
FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(stat_date,'yyyymmdd') = p_date
  AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
GROUP BY source_end, LOWER(ad_platform)
ORDER BY source_end, cost_usd DESC
```

### 广告首购用户数（Dn）（M-AD-011）

| 项目 | 内容 |
|---|---|
| 含义 | 广告归因用户中，投放后 N 天内完成首购的人数；另有首订、API 首购拆分。不说明窗口时用 D0。 |
| 算法 | `SUM(first_purchase_user_cnt_d{N})` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤）；有限 N 还要求成熟 |
| 时间 | 投放日 stat_date |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 10/31 D0 Web 105；App 246；总体 351 |
| 用户这样问也指它 | 首购用户、广告首购人数 |

```sql
-- 窗口 D0；其他窗口同注册用户数的换法
-- 1. 每天每端（Web / App）
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end, SUM(first_purchase_user_cnt_d0) AS first_purchase_users_d0
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
    GROUP BY p_date, source_end
)
-- 2. 加上总体（投放日表没有汇总行，总体 = Web + App）
SELECT stat_date, source_end, first_purchase_users_d0 FROM daily_end
UNION ALL
SELECT stat_date, '总体', SUM(first_purchase_users_d0) FROM daily_end GROUP BY stat_date
ORDER BY stat_date, source_end
```

### 广告首购GMV（Dn）（M-AD-012）

| 项目 | 内容 |
|---|---|
| 含义 | 广告归因用户首购订单的金额（USD）。只有 D0、D14、all 三个窗口，不说明时用 D0。 |
| 算法 | `SUM(first_purchase_gmv_usd_d{N})` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤）；有限 N 还要求成熟 |
| 时间 | 投放日 stat_date |
| 单位 | USD |
| 状态 | 可试用 |
| 限制 | 没有 D30 等窗口。 |
| 实跑 | 10/31 D0 Web $7,942.90；App $4,590.87；总体 $12,533.78 |
| 用户这样问也指它 | 首购GMV、首购回收 |

```sql
-- 窗口 D0；只有 d0 / d14 / all
-- 1. 每天每端（Web / App）
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end, SUM(first_purchase_gmv_usd_d0) AS first_purchase_gmv_usd_d0
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
    GROUP BY p_date, source_end
)
-- 2. 加上总体（投放日表没有汇总行，总体 = Web + App）
SELECT stat_date, source_end, first_purchase_gmv_usd_d0 FROM daily_end
UNION ALL
SELECT stat_date, '总体', SUM(first_purchase_gmv_usd_d0) FROM daily_end GROUP BY stat_date
ORDER BY stat_date, source_end
```

### 广告归因GMV（Dn）（M-AD-005）

| 项目 | 内容 |
|---|---|
| 含义 | 广告带来的用户在投放后 N 天内（付款日 − 投放日 ∈ [0, N]）产生的 GMV，毛额，不扣退款。N 可取 0/14/30/60/90/180/360/all。 |
| 算法 | `SUM(gmv_usd_d{N})` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤）；Web、App 都用全部广告平台，不做平台限制（DS 2026-12-01）；有限 N 要求投放日 + N ≤ 昨日；all 为截至取数日累计；先按端 × 平台汇总再相除 |
| 时间 | 投放日 stat_date |
| 单位 | USD |
| 状态 | 可试用 |
| 限制 | 广告 GMV 剔除了风控单和 0 元单，不能直接和支付GMV对比。 |
| 实跑 | D30（投放日 10/01~27，全部平台）Web $321,858；App $251,573；总体 $573,431 |
| 用户这样问也指它 | 归因GMV、广告GMV、D0 GMV、D14 GMV、D30 GMV、回收金额 |
| 取数模板 | [广告 LTV 与 ROAS（K-109）](#模板-k-109) |

```sql
-- 窗口 D30：换窗口时把 gmv_usd_d30 换成 d0/d14/d60/d90/d180/d360/all，并把成熟天数 -31 改成 -(N+1)（all 不加成熟限制）
-- 1. 按端 × 平台汇总
WITH by_platform AS (
    SELECT source_end, LOWER(ad_platform) AS ad_platform,
           SUM(gmv_usd_d30) AS num,
           SUM(reg_user_cnt_d0) AS den
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -31, 'dd'),'yyyymmdd')   -- D30 已成熟：投放日 + 30 <= 昨日
    GROUP BY source_end, LOWER(ad_platform)
),
-- 2. 加上各端合计和总体
all_rows AS (
    SELECT source_end, ad_platform, num, den FROM by_platform
    UNION ALL
    SELECT source_end, '端合计', SUM(num), SUM(den) FROM by_platform GROUP BY source_end
    UNION ALL
    SELECT '总体', '总体', SUM(num), SUM(den) FROM by_platform
)
SELECT source_end, ad_platform, num AS gmv_usd_d30
FROM all_rows
ORDER BY source_end, ad_platform
```

### 广告LTV（Dn）（M-AD-006）

| 项目 | 内容 |
|---|---|
| 含义 | 每个 D0 广告归因注册用户在投放后 N 天内带来的 GMV。分母固定用 D0 注册，不随 N 变化。 |
| 算法 | `SUM(gmv_usd_d{N}) / NULLIF(SUM(reg_user_cnt_d0), 0)` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤）；Web、App 都用全部广告平台，不做平台限制（DS 2026-12-01）；有限 N 要求投放日 + N ≤ 昨日；all 为截至取数日累计；先按端 × 平台汇总再相除 |
| 时间 | 投放日 stat_date |
| 单位 | USD/D0广告归因注册用户 |
| 状态 | 可试用 |
| 限制 | 不与 CAC 相除，不算 ROI（ROI 已删除）。不说明窗口时给 D0、D14、D30。 |
| 实跑 | D30（投放日 10/01~27，全部平台）Web $0.80；App $2.07；总体 $1.10 |
| 用户这样问也指它 | LTV、广告LTV、Web LTV、App LTV、用户价值、人均回收 |
| 取数模板 | [广告 LTV 与 ROAS（K-109）](#模板-k-109) |

```sql
-- 窗口 D30：换窗口时把 gmv_usd_d30 换成 d0/d14/d60/d90/d180/d360/all，并把成熟天数 -31 改成 -(N+1)（all 不加成熟限制）
-- 1. 按端 × 平台汇总
WITH by_platform AS (
    SELECT source_end, LOWER(ad_platform) AS ad_platform,
           SUM(gmv_usd_d30) AS num,
           SUM(reg_user_cnt_d0) AS den
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -31, 'dd'),'yyyymmdd')   -- D30 已成熟：投放日 + 30 <= 昨日
    GROUP BY source_end, LOWER(ad_platform)
),
-- 2. 加上各端合计和总体
all_rows AS (
    SELECT source_end, ad_platform, num, den FROM by_platform
    UNION ALL
    SELECT source_end, '端合计', SUM(num), SUM(den) FROM by_platform GROUP BY source_end
    UNION ALL
    SELECT '总体', '总体', SUM(num), SUM(den) FROM by_platform
)
SELECT source_end, ad_platform, num, den, num / NULLIF(den, 0) AS ltv_usd_d30
FROM all_rows
ORDER BY source_end, ad_platform
```

### 广告ROAS（Dn）（M-AD-013）

| 项目 | 内容 |
|---|---|
| 含义 | 投放后 N 天内广告带来的 GMV ÷ 广告花费；毛额回收，不代表利润，1 = 100%。 |
| 算法 | `SUM(gmv_usd_d{N}) / NULLIF(SUM(cost_usd), 0)` |
| 口径 | p_date 与 stat_date 双约束；统计截到 T-2（P-39）；按 Web、App、总体三组输出；投放日表没有汇总行，总体 = Web + App（App 的渠道值“汇总”是明细行，不能过滤）；Web、App 都用全部广告平台，不做平台限制（DS 2026-12-01）；有限 N 要求投放日 + N ≤ 昨日；all 为截至取数日累计；先按端 × 平台汇总再相除；零成本返回 NULL |
| 时间 | 投放日 stat_date |
| 单位 | 比值（1 = 100%） |
| 状态 | 可试用 |
| 限制 | 比较不同 N 时用同一批已满最大 N 的投放日。不说明窗口时给 D0、D14、D30。 |
| 实跑 | D30（投放日 10/01~27，全部平台）Web 0.79；App 1.05；总体 0.88 |
| 用户这样问也指它 | ROAS、广告回收率、广告回本率、D0 ROAS、D14 ROAS、D30 ROAS |
| 取数模板 | [广告 LTV 与 ROAS（K-109）](#模板-k-109) |

```sql
-- 窗口 D30：换窗口时把 gmv_usd_d30 换成 d0/d14/d60/d90/d180/d360/all，并把成熟天数 -31 改成 -(N+1)（all 不加成熟限制）
-- 1. 按端 × 平台汇总
WITH by_platform AS (
    SELECT source_end, LOWER(ad_platform) AS ad_platform,
           SUM(gmv_usd_d30) AS num,
           SUM(cost_usd) AS den
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')   -- 截到 T-2
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -31, 'dd'),'yyyymmdd')   -- D30 已成熟：投放日 + 30 <= 昨日
    GROUP BY source_end, LOWER(ad_platform)
),
-- 2. 加上各端合计和总体
all_rows AS (
    SELECT source_end, ad_platform, num, den FROM by_platform
    UNION ALL
    SELECT source_end, '端合计', SUM(num), SUM(den) FROM by_platform GROUP BY source_end
    UNION ALL
    SELECT '总体', '总体', SUM(num), SUM(den) FROM by_platform
)
SELECT source_end, ad_platform, num, den, num / NULLIF(den, 0) AS roas_d30
FROM all_rows
ORDER BY source_end, ad_platform
```

## 六、Agent 域（52 个）

口径细节和维度见 [Agent 域全览](Section15_Agent域指标卡全览.md)。

**共用规则**

| 规则 | 内容 |
|---|---|
| 端 | Web、App（iOS + Android）、未知、总体；支付漏斗日报目前把未知端并入 App，已记数仓待办 |
| 新旧版 | App 含新版（agentV2Chat）和旧版（aiAgentChat），取 agent_arch = 汇总 |
| 内部账号 | is_internal_account 或 is_internal_user_da 任一命中即剔除（漏斗日报内已剔除） |
| 维度钉住 | 漏斗日报的新老用户、订阅状态、新旧版都要钉成“汇总”，否则重复计数 |
| 多天汇总 | 用户数跨日相加是“人·天”；比率先合计原子列再相除，不平均每天的比率 |
| 采纳 | 下载只追踪 Agent 页面内下载，主页下载缺失，会低估采纳；当日数次日定型 |

### Agent 归因 GMV（M-AGT-010）

| 项目 | 内容 |
|---|---|
| 含义 | 商业化北极星。归因给 Agent 的有效订单实收金额（不扣退款）：同端、同用户、同支付日、支付前最近一次订阅提交（按付费墙会话 ID）来自 Agent 曝光；最近一次提交没有会话 ID（Web 账单页点击）时不归因。拆解：注册访问用户 × Agent 访问率 × 付费墙触达率 × Agent 付费墙提交率 × Agent 提交支付率 × Agent ARPPU。 |
| 算法 | `SUM(agent_gmv_usd)` |
| 用表 | Agent 支付归因模板（K-135）：订单来源证据、订单事实、付费墙事件事实（账单页点击补充）；曝光、提交用户和全站 GMV 取 Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 归因含账单页点击补充（DS 2026-12-03，数仓未实现，DW-36），规则见上文“Agent 支付怎么归因”；剔除内部账号；端按支付端 Web / App / 总体，支付用户总体跨端去重。原数仓口径：按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | USD |
| 状态 | 可试用 |
| 实跑 | 11/30 Web $1,725.23；App $9,006.97；总体 $10,732.20（数仓日报 Web $1,666.51、总体 $10,673.48，差额为账单页点击补充 1 单） |
| 用户这样问也指它 | Agent归因GMV、Agent支付GMV、Agent收入、Agent GMV |
| 取数模板 | [Agent 支付归因（K-135）](#模板-k-122) |

取数 SQL：用上文“Agent 支付怎么归因”里的 Agent 支付归因模板（`L4_verified_queries/K-135.sql`），取 `agent_gmv_usd` 列；看多天时把订单、GMV、用户、曝光、提交、全站 GMV 先合计再相除。

### Agent 访问率（M-AGT-028）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 访问用户数 ÷ 全站注册访问UV（埋点登录账号去重）。商业化北极星拆解的第一个比率。 |
| 算法 | `M-AGT-001 / M-USR-008` |
| 用表 | 埋点事件表 `ods_pollo_log_event_dip`（分子分母都自算） |
| 口径 | 分子按 DS 2026-12-03 访问口径（Web 三个页面；App 新旧两版页面或导航栏 Agent 标签点击；剔内部账号）；分母剔除 MCP 程序调用；同日同端相除，总体跨端去重 |
| 时间 | 行为发生日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 10.80%（7,263 ÷ 67,270）；App 29.82%（7,704 ÷ 25,831）；总体 14.97%（12,919 ÷ 86,320） |
| 用户这样问也指它 | Agent访问率 |

```sql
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
ORDER BY s.stat_date, s.end_type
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

### 付费墙触达率（M-AGT-015）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 付费墙曝光用户数 ÷ Agent 访问用户数。 |
| 算法 | `M-AGT-011 / M-AGT-001` |
| 用表 | 分子：Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip`；分母：埋点事件表自算 Agent 访问用户 |
| 口径 | 分子取支付漏斗日报 `paywall_expose_uv`（三个维度钉住“汇总”，本表 App 含未知端，DW-10）；分母按 DS 2026-12-03 访问口径；同日同端相除 |
| 时间 | 行为发生日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 44.86%（3,258 ÷ 7,263）；App 65.12%（5,017 ÷ 7,704）；总体 63.78%（8,240 ÷ 12,919） |
| 用户这样问也指它 | Agent付费墙触达率、Agent曝光率 |

```sql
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
ORDER BY e.stat_date, e.end_type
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

### Agent 支付用户数（M-AGT-013）

| 项目 | 内容 |
|---|---|
| 含义 | 当日至少有 1 笔 Agent 归因订单的去重用户。归因规则：付款前、同一天同一端最后一次提交订阅来自 Agent 付费墙，详见上文“Agent 支付怎么归因”。 |
| 算法 | `SUM(agent_pay_uv)` |
| 用表 | Agent 支付归因模板（K-135）：订单来源证据、订单事实、付费墙事件事实（账单页点击补充）；曝光、提交用户和全站 GMV 取 Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 归因含账单页点击补充（DS 2026-12-03，数仓未实现，DW-36），规则见上文“Agent 支付怎么归因”；剔除内部账号；端按支付端 Web / App / 总体，支付用户总体跨端去重。原数仓口径：按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 41；App 343；总体 384（数仓日报 Web 40） |
| 用户这样问也指它 | Agent支付用户数、Agent付费UV、Agent支付UV |
| 取数模板 | [Agent 支付归因（K-135）](#模板-k-122) |

取数 SQL：用上文“Agent 支付怎么归因”里的 Agent 支付归因模板（`L4_verified_queries/K-135.sql`），取 `agent_pay_uv` 列；看多天时把订单、GMV、用户、曝光、提交、全站 GMV 先合计再相除。

### Agent 提交支付率（M-AGT-016）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 支付用户数 ÷ 付费墙提交用户数，即提交后的支付转化。DS 2026-12-01：转化要写明环节，提交后叫提交支付率，付费墙曝光后叫曝光支付率；只说“支付转化率”时先回问。 |
| 算法 | `M-AGT-013 / M-AGT-012` |
| 用表 | Agent 支付归因模板（K-135）：订单来源证据、订单事实、付费墙事件事实（账单页点击补充）；曝光、提交用户和全站 GMV 取 Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 归因含账单页点击补充（DS 2026-12-03，数仓未实现，DW-36），规则见上文“Agent 支付怎么归因”；剔除内部账号；端按支付端 Web / App / 总体，支付用户总体跨端去重。原数仓口径：按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 18.06%；App 43.09%；总体 37.61% |
| 用户这样问也指它 | Agent提交支付率、Agent提交后支付率 |
| 取数模板 | [Agent 支付归因（K-135）](#模板-k-122) |

取数 SQL：用上文“Agent 支付怎么归因”里的 Agent 支付归因模板（`L4_verified_queries/K-135.sql`），取 `submit_to_pay_rate` 列；看多天时把订单、GMV、用户、曝光、提交、全站 GMV 先合计再相除。

### Agent 曝光支付率（M-AGT-027）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 支付用户数 ÷ 付费墙曝光用户数，即付费墙曝光后的支付转化（曝光支付率）。 |
| 算法 | `M-AGT-013 / M-AGT-011` |
| 用表 | Agent 支付归因模板（K-135）：订单来源证据、订单事实、付费墙事件事实（账单页点击补充）；曝光、提交用户和全站 GMV 取 Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 归因含账单页点击补充（DS 2026-12-03，数仓未实现，DW-36），规则见上文“Agent 支付怎么归因”；剔除内部账号；端按支付端 Web / App / 总体，支付用户总体跨端去重。原数仓口径：按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 1.26%；App 6.84%；总体 4.66% |
| 用户这样问也指它 | Agent曝光支付率、Agent支付率 |
| 取数模板 | [Agent 支付归因（K-135）](#模板-k-122) |

取数 SQL：用上文“Agent 支付怎么归因”里的 Agent 支付归因模板（`L4_verified_queries/K-135.sql`），取 `pay_conv_rate` 列；看多天时把订单、GMV、用户、曝光、提交、全站 GMV 先合计再相除。

### Agent 归因订单数（M-AGT-014）

| 项目 | 内容 |
|---|---|
| 含义 | 支付前同日最近一次订阅提交来自 Agent 的有效订单数（订单视角）。 |
| 算法 | `SUM(agent_pay_order_cnt)` |
| 用表 | Agent 支付归因模板（K-135）：订单来源证据、订单事实、付费墙事件事实（账单页点击补充）；曝光、提交用户和全站 GMV 取 Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 归因含账单页点击补充（DS 2026-12-03，数仓未实现，DW-36），规则见上文“Agent 支付怎么归因”；剔除内部账号；端按支付端 Web / App / 总体，支付用户总体跨端去重。原数仓口径：按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | 单 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 48；App 415；总体 463（数仓日报 Web 47） |
| 用户这样问也指它 | Agent支付订单数、Agent归因订单数 |
| 取数模板 | [Agent 支付归因（K-135）](#模板-k-122) |

取数 SQL：用上文“Agent 支付怎么归因”里的 Agent 支付归因模板（`L4_verified_queries/K-135.sql`），取 `agent_pay_order_cnt` 列；看多天时把订单、GMV、用户、曝光、提交、全站 GMV 先合计再相除。

### Agent ARPPU（M-AGT-017）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 归因 GMV ÷ Agent 支付用户数。 |
| 算法 | `M-AGT-010 / M-AGT-013` |
| 用表 | Agent 支付归因模板（K-135）：订单来源证据、订单事实、付费墙事件事实（账单页点击补充）；曝光、提交用户和全站 GMV 取 Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 归因含账单页点击补充（DS 2026-12-03，数仓未实现，DW-36），规则见上文“Agent 支付怎么归因”；剔除内部账号；端按支付端 Web / App / 总体，支付用户总体跨端去重。原数仓口径：按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | USD/人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web $42.08；App $26.26；总体 $27.95 |
| 用户这样问也指它 | Agent付费用户ARPPU |
| 取数模板 | [Agent 支付归因（K-135）](#模板-k-122) |

取数 SQL：用上文“Agent 支付怎么归因”里的 Agent 支付归因模板（`L4_verified_queries/K-135.sql`），取 `arppu_usd` 列；看多天时把订单、GMV、用户、曝光、提交、全站 GMV 先合计再相除。

### Agent 收入占比（M-AGT-018）

| 项目 | 内容 |
|---|---|
| 含义 | Agent 归因 GMV ÷ 全站支付 GMV（同端同日有效订单实收）。是收入贡献，不等于因果增量。 |
| 算法 | `M-AGT-010 / 全站GMV` |
| 用表 | Agent 支付归因模板（K-135）：订单来源证据、订单事实、付费墙事件事实（账单页点击补充）；曝光、提交用户和全站 GMV 取 Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` |
| 口径 | 归因含账单页点击补充（DS 2026-12-03，数仓未实现，DW-36），规则见上文“Agent 支付怎么归因”；剔除内部账号；端按支付端 Web / App / 总体，支付用户总体跨端去重。原数仓口径：按端组给：Web、App（iOS + Android）、未知、总体；三个维度全部钉住：agent_user_type、sub_status 取“汇总”，端看 platform_group；内部账号已在表内剔除（任一规则命中）；注意：本表 App = 非 Web（含端别未知），数仓待办 |
| 时间 | 支付日 |
| 单位 | % |
| 状态 | 可试用 |
| 限制 | 是收入贡献，不等于因果增量。 |
| 实跑 | 11/30 Web 1.53%；App 24.12%；总体 7.14% |
| 用户这样问也指它 | Agent收入占比 |
| 取数模板 | [Agent 支付归因（K-135）](#模板-k-122) |

取数 SQL：用上文“Agent 支付怎么归因”里的 Agent 支付归因模板（`L4_verified_queries/K-135.sql`），取 `agent_gmv_share` 列；看多天时把订单、GMV、用户、曝光、提交、全站 GMV 先合计再相除。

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

### Agent 访问用户数（M-AGT-001）

| 项目 | 内容 |
|---|---|
| 含义 | 当日访问过 Agent 页面的去重登录用户，创作和支付链路共用（DS 2026-12-03）。Web：`page_view` 且页面为 agent、motion、marketing-studio 任一；App：浏览 agentV2Chat（新版）或 aiAgentChat（旧版），或导航栏点 Agent 标签（`navigation_bar_click` 且 `button_name = 'tab_agent'`，DS 2026-12-03 新增；11 月只在 App 出现）。 |
| 算法 | 埋点表按端对登录 `uid` 去重（页面浏览或导航栏点击任一），剔除内部账号 |
| 用表 | 埋点事件表 `ods_pollo_log_event_dip`、账号维 `dim_pollo_user_account_dfp` |
| 口径 | 事件日 = 分区日；端按埋点 `platform_type`：Web、App（iOS + Android）、未知，总体跨端去重；内部账号任一规则命中即剔除。数仓日报的 `agent_visit_uv` 只认 Web 的 agent 页，少算 motion、marketing-studio，也不含导航栏点击，暂不用（数仓待办 DW-35） |
| 时间 | 行为发生日 |
| 单位 | 人 |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 7,263；App 7,704；总体 12,919（数仓日报 Web 6,875、App 7,216、总体 12,053。Web 多出 motion、marketing-studio 页面；App 多出只点了导航栏 Agent 标签、当天没有页面浏览的 488 人） |
| 用户这样问也指它 | Agent访问用户数、Agent访问UV、Agent活跃用户、Agent DAU |

```sql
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
ORDER BY v.stat_date, end_type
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
| 含义 | Agent 使用用户数（发过消息）÷ Agent 访问用户数。 |
| 算法 | `M-AGT-002 / M-AGT-001` |
| 用表 | 分子：Agent 创作漏斗日报 `ads_pollo_creation_agent_funnel_daily_dip`；分母：埋点事件表自算 Agent 访问用户 |
| 口径 | 分子取创作漏斗日报 `msg_uv`（四个维度钉住“汇总”，App 含新老两版）；分母按 DS 2026-12-03 访问口径；同日同端相除 |
| 时间 | 行为发生日 |
| 单位 | % |
| 状态 | 可试用 |
| 实跑 | 11/30 Web 59.47%（4,319 ÷ 7,263）；App 87.97%（6,777 ÷ 7,704）；总体 85.35%（11,027 ÷ 12,919） |
| 用户这样问也指它 | Agent发消息率 |

```sql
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
ORDER BY m.stat_date, m.end_type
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

## 附录：取数模板全文

### 模板 K-102

创作渗透率：大盘口径与分析链路匹配口径（Web / App / 总体）（`L4_verified_queries/K-102.sql`，可试用）

```sql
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
```

### 模板 K-104

采纳指标：采纳日口径与 3 日口径一并输出（Web / App / 总体）（`L4_verified_queries/K-104.sql`，可试用）

```sql
-- K-104 采纳指标：采纳日口径与 3 日口径一并输出（Web / App / 总体）
-- status: pilot（DS 2026-12-02 评审：同意分端改写，生产重跑总体与指标卡一致）; owner: 数据组; created: 2026-11-26; rewritten: 2026-12-02（DS：所有指标分端；采纳两种口径一并输出，G-21）
-- metrics: M-CRE-019 当天采纳任务数、M-CRE-022 当天采纳作品数、M-CRE-023 当日作品采纳率（采纳日口径）；
--          M-CRE-004 采纳任务数（3日）、M-CRE-006 3日采纳作品数、M-CRE-012 任务采纳率、M-CRE-013 作品采纳率（3 日口径）
-- tables: T-012 用户采纳日汇总 dws_pollo_creation_user_adopt_daily_dip（按采纳发生日）、T-006 创作任务表（按任务创建日）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）；完整日通常取到昨日
-- 口径：
--   采纳日口径：采纳发生在当天的任务、作品，不限任务创建日；有效任务；采纳汇总表最近 3 天会重写，T-1~T-3 的数之后可能变化。
--   3 日口径：按任务创建日，创建后 3 天内被采纳的任务、作品；最近 3 天还没走完，数会偏低，交付注明。
--   两种口径同一行输出但日期含义不同：采纳日口径的“日期”是采纳日，3 日口径的“日期”是任务创建日。
--   端（G-20）：都按任务 platform_type，WEB 为 Web，IOS / ANDROID 为 App，其余为未知；总体含未知。
--   period_total 行为期间累计（任务日 / 作品日），不是跨天去重任务数。
-- evidence: L5_evals/evidence/section15_template_review_result.json（2026-12-02 生产实跑）

-- 1. 采纳日口径（按采纳发生日、任务端）
WITH adopt AS (
    SELECT TO_CHAR(stat_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           adopt_date_task_cnt, adopt_date_output_cnt
    FROM mc_prd.dws_pollo_creation_user_adopt_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND is_valid_task = 1
),
-- 2. 3 日口径与成功任务、成功作品（按任务创建日、任务端）
task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           record_id, is_success_by_output, success_output_cnt, create_date_adopted_output_cnt_3d
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
),
-- 3. 按天、期间汇总：各端一行，总体一行
adopt_agg AS (
    SELECT IF(GROUPING(stat_date) = 0, 'daily', 'period_total') AS row_type,
           COALESCE(stat_date, 'ALL') AS stat_date,
           COALESCE(end_type, '总体') AS end_type,
           SUM(adopt_date_task_cnt) AS adopt_day_task_cnt,
           SUM(adopt_date_output_cnt) AS adopt_day_output_cnt
    FROM adopt
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
),
task_agg AS (
    SELECT COALESCE(stat_date, 'ALL') AS stat_date,
           COALESCE(end_type, '总体') AS end_type,
           COUNT(DISTINCT IF(is_success_by_output = 1, record_id, NULL)) AS success_task_cnt,
           SUM(success_output_cnt) AS success_output_cnt,
           COUNT(DISTINCT IF(create_date_adopted_output_cnt_3d > 0, record_id, NULL)) AS adopted_task_cnt_3d,
           SUM(create_date_adopted_output_cnt_3d) AS adopted_output_cnt_3d
    FROM task
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
)
SELECT a.row_type, a.stat_date, a.end_type,
       a.adopt_day_task_cnt, a.adopt_day_output_cnt,
       a.adopt_day_output_cnt / NULLIF(t.success_output_cnt, 0)  AS adopt_day_output_rate,
       t.adopted_task_cnt_3d, t.adopted_output_cnt_3d,
       t.adopted_task_cnt_3d / NULLIF(t.success_task_cnt, 0)     AS task_adopt_rate_3d,
       t.adopted_output_cnt_3d / NULLIF(t.success_output_cnt, 0) AS output_adopt_rate_3d
FROM adopt_agg a
LEFT JOIN task_agg t ON t.stat_date = a.stat_date AND t.end_type = a.end_type
ORDER BY a.row_type, a.stat_date, a.end_type;
```

### 模板 K-105

访客注册转化率（Web / App / 总体，逐日）（`L4_verified_queries/K-105.sql`，可试用）

```sql
-- K-105 访客注册转化率（Web / App / 总体，逐日）
-- status: pilot（DS 2026-12-02 评审）; owner: 数据组; created: 2026-11-26; rewritten: 2026-12-02（DS：分母用埋点访客UV、剔机器流量、分端；删去访客登录占比）
-- metrics: M-USR-003 访客注册转化率（分子 T-009 注册用户，分母 T-007 埋点访客UV）
-- parameters: ${start_date}, ${end_date}, ${snapshot_date}，均为 yyyymmdd；snapshot_date 为画像快照日，日常用昨日（画像表只留 35 天）
-- 口径：
--   访客注册转化率 = 当日注册用户 ÷ 当日访客UV；“访问注册率”按它理解。是当日账号与访客的比率，不是逐访客注册漏斗。
--   分母：埋点 anon_id 去重，事件日 = 分区日，剔 MCP 程序调用与机器访客（G-19）。分子：画像表已注册、排除内部用户，按注册端分端。
--   端（G-20）：埋点 platform_type 为 web 记 Web，其余记 App（访客没有未知端）；总体跨端去重。
--   signup_uv 为 NULL 时检查画像快照，不当作 0。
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
signup AS (
    SELECT TO_CHAR(register_date, 'yyyymmdd') AS stat_date,
           IF(reg_platform = 'WEB', 'Web', 'App') AS end_type,
           user_id
    FROM mc_prd.ads_pollo_user_profile_dfp
    WHERE p_date = '${snapshot_date}'
      AND is_registered = 1
      AND COALESCE(is_internal_user_da, 0) <> 1
      AND TO_CHAR(register_date, 'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
),
signup_cnt AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type, COUNT(DISTINCT user_id) AS signup_uv
    FROM signup
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
)
-- 3. 同日同端相除
SELECT v.stat_date, v.end_type, s.signup_uv, v.visitor_uv,
       s.signup_uv / NULLIF(v.visitor_uv, 0) AS visitor_signup_rate
FROM visitor_cnt v
LEFT JOIN signup_cnt s ON s.stat_date = v.stat_date AND s.end_type = v.end_type
ORDER BY v.stat_date, v.end_type;
```

### 模板 K-106

滚动30日访客活跃数与访客 D1 / D3 / D7 点位留存率（Web / App / 总体，逐日）（`L4_verified_queries/K-106.sql`，可试用）

```sql
-- K-106 滚动30日访客活跃数与访客 D1 / D3 / D7 点位留存率（Web / App / 总体，逐日）
-- status: pilot（DS 2026-12-02 评审：同意分端改写，生产重跑总体与指标卡一致）; owner: 数据组; created: 2026-11-26; rewritten: 2026-12-02（DS：所有指标分端）
-- metrics: M-USR-005 滚动30日访客活跃数、M-USR-007 访客Dn点位留存率；M-USR-002 访客UV 作留存分母
-- table: T-005 用户活跃日表 ads_pollo_user_active_daily_dip（数仓已剔机器流量）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径：
--   三个维度钉住：client_type 取 WEB、APP、汇总三行（APP = iOS ∪ Android 合并行，不再加 IOS / ANDROID 或 WEB-PC / WEB-H5 子端行），
--     country、borderline_tag 取汇总；总体取汇总行，不用两端相加。
--   滚动30日 = 统计日及之前 29 天的访客去重，不是自然月、不是登录账号 MAU。
--   留存是点位留存（恰好第 N 天回来）；分端时基期和第 N 天在同一端（G-14）。只在 统计日 + N ≤ 昨日 时输出，未成熟返回 NULL，不填 0。
-- evidence: L5_evals/evidence/section15_template_review_result.json（2026-12-02 生产实跑）
SELECT p_date AS stat_date,
       CASE client_type WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' ELSE '总体' END AS end_type,
       SUM(mau) AS rolling_30d_visitor_active,
       SUM(dau) AS visitor_uv,
       CASE WHEN TO_CHAR(DATEADD(stat_date, 1, 'dd'), 'yyyymmdd') <= TO_CHAR(DATEADD(GETDATE(), -1, 'dd'), 'yyyymmdd')
            THEN SUM(retain_1d) / NULLIF(SUM(dau), 0) END AS visitor_d1_retention,
       CASE WHEN TO_CHAR(DATEADD(stat_date, 3, 'dd'), 'yyyymmdd') <= TO_CHAR(DATEADD(GETDATE(), -1, 'dd'), 'yyyymmdd')
            THEN SUM(retain_3d) / NULLIF(SUM(dau), 0) END AS visitor_d3_retention,
       CASE WHEN TO_CHAR(DATEADD(stat_date, 7, 'dd'), 'yyyymmdd') <= TO_CHAR(DATEADD(GETDATE(), -1, 'dd'), 'yyyymmdd')
            THEN SUM(retain_7d) / NULLIF(SUM(dau), 0) END AS visitor_d7_retention
FROM mc_prd.ads_pollo_user_active_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(stat_date, 'yyyymmdd') = p_date
  AND client_type IN ('汇总', 'WEB', 'APP')
  AND country = '汇总'
  AND borderline_tag = '汇总'
GROUP BY p_date, stat_date, client_type
ORDER BY stat_date, end_type;
```

### 模板 K-107

大盘获客成本 CAC：每天和期间合计，Web / App / 总体（`L4_verified_queries/K-107.sql`，可试用）

```sql
-- K-107 大盘获客成本 CAC：每天和期间合计，Web / App / 总体
-- status: pilot（DS 2026-12-02 评审确认）; owner: 数据组; created: 2026-11-27; rewritten: 2026-12-01
-- metric: M-AD-007；table: T-010 投放日表 ads_pollo_ad_attribution_delivery_daily_hip
-- parameters: ${start_date}, ${end_date} 为投放日 yyyymmdd 闭区间；${as_of_date} 为取数日 yyyymmdd
-- 口径（DS 2026-12-01）：CAC = 当天广告花费 ÷ 当天广告归因注册数（reg_user_cnt_d0，注册日 = 投放日），同一张表计算。
--   只含广告带来的注册，不含自然注册；先合计花费和注册再相除，不平均每天或各渠道的 CAC；零分母返回 NULL。
--   统计截到 T-2（今天和昨天的花费未结清）。投放日表没有汇总行，总体 = Web + App。
--   旧版用注册日表（花费日成本 ÷ 注册日注册），已于 2026-12-01 改为本口径。
-- evidence: L5_evals/evidence/section15_cac_delivery_k107_result.json

-- 1. 每天每端的花费和当天注册
WITH daily_end AS (
    SELECT p_date AS stat_date, source_end,
           SUM(cost_usd) AS cost_usd,
           SUM(reg_user_cnt_d0) AS reg_users
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')
    GROUP BY p_date, source_end
),
-- 2. 加上每天的总体行（总体 = Web + App）
daily AS (
    SELECT stat_date, source_end, cost_usd, reg_users FROM daily_end
    UNION ALL
    SELECT stat_date, '总体', SUM(cost_usd), SUM(reg_users) FROM daily_end GROUP BY stat_date
)
SELECT 'daily' AS row_type, stat_date AS period_start, stat_date AS period_end, source_end,
       cost_usd, reg_users, cost_usd / NULLIF(reg_users, 0) AS cac_usd
FROM daily
UNION ALL
SELECT 'period_total', MIN(stat_date), MAX(stat_date), source_end,
       SUM(cost_usd), SUM(reg_users), SUM(cost_usd) / NULLIF(SUM(reg_users), 0)
FROM daily
GROUP BY source_end
ORDER BY row_type, period_start, source_end;
```

### 模板 K-109

广告 LTV 与 ROAS：按端 × 平台，再给端合计与总体；任选一个窗口（`L4_verified_queries/K-109.sql`，可试用）

```sql
-- K-109 广告 LTV 与 ROAS：按端 × 平台，再给端合计与总体；任选一个窗口
-- status: pilot; owner: 数据组; created: 2026-11-27; rewritten: 2026-12-01
-- metrics: M-AD-005 归因GMV、M-AD-006 LTV、M-AD-013 ROAS、M-AD-001 消耗、M-AD-004 D0 注册
-- table: T-010 投放日表 ads_pollo_ad_attribution_delivery_daily_hip
-- parameters: ${start_date}, ${end_date} 为投放日 yyyymmdd；${as_of_date} 为取数日；${window} 取 0/14/30/60/90/180/360/all
-- 口径（DS 2026-12-01）：LTV = GMV_N ÷ D0 广告归因注册（分母不随 N 变）；ROAS = GMV_N ÷ 花费；毛额，不算 ROI。
--   Web、App 都用全部平台，不做平台限制；先按端 × 平台汇总再相除；截到 T-2，有限 N 只用投放日 + N ≤ 昨日的日期。
--   比较多个窗口时，end_date 统一到最大 N 的成熟截止日。
-- evidence: L5_evals/evidence/section15_ltv_roas_k109_result.json

-- 1. 取出当期窗口的 GMV，并只保留窗口已成熟的投放日
WITH base AS (
    SELECT source_end, LOWER(ad_platform) AS ad_platform, cost_usd, reg_user_cnt_d0,
           CASE '${window}'
             WHEN '0'   THEN gmv_usd_d0   WHEN '14'  THEN gmv_usd_d14
             WHEN '30'  THEN gmv_usd_d30  WHEN '60'  THEN gmv_usd_d60
             WHEN '90'  THEN gmv_usd_d90  WHEN '180' THEN gmv_usd_d180
             WHEN '360' THEN gmv_usd_d360 WHEN 'all' THEN gmv_usd_all
           END AS gmv_usd_n
    FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')
      AND ('${window}' = 'all'
           OR p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -(CAST('${window}' AS BIGINT) + 1), 'dd'),'yyyymmdd'))
),
-- 2. 按端 × 平台汇总
by_platform AS (
    SELECT source_end, ad_platform,
           SUM(cost_usd) AS cost_usd, SUM(reg_user_cnt_d0) AS reg_d0, SUM(gmv_usd_n) AS gmv_usd_n
    FROM base
    GROUP BY source_end, ad_platform
),
-- 3. 加上端合计和总体
all_rows AS (
    SELECT source_end, ad_platform, cost_usd, reg_d0, gmv_usd_n FROM by_platform
    UNION ALL
    SELECT source_end, '端合计', SUM(cost_usd), SUM(reg_d0), SUM(gmv_usd_n) FROM by_platform GROUP BY source_end
    UNION ALL
    SELECT '总体', '总体', SUM(cost_usd), SUM(reg_d0), SUM(gmv_usd_n) FROM by_platform
)
SELECT source_end, ad_platform, '${window}' AS window_name,
       cost_usd, reg_d0, gmv_usd_n,
       gmv_usd_n / NULLIF(reg_d0, 0)   AS ltv_usd,
       gmv_usd_n / NULLIF(cost_usd, 0) AS roas
FROM all_rows
ORDER BY source_end, ad_platform;
```

### 模板 K-110

渠道获客成本 CAC：按端 × 广告平台，期间合计（`L4_verified_queries/K-110.sql`，可试用）

```sql
-- K-110 渠道获客成本 CAC：按端 × 广告平台，期间合计
-- status: pilot（DS 2026-12-02 评审确认）; owner: 数据组; created: 2026-11-27; rewritten: 2026-12-01
-- metric: M-AD-014；table: T-010 投放日表 ads_pollo_ad_attribution_delivery_daily_hip
-- parameters: ${start_date}, ${end_date} 为投放日 yyyymmdd 闭区间；${as_of_date} 为取数日 yyyymmdd
-- 口径（DS 2026-12-01）：渠道 CAC = 该渠道花费 ÷ 该渠道当天广告归因注册数（reg_user_cnt_d0），同一张表计算；
--   先按渠道合计花费和注册再相除；注册为 0 时返回 NULL，不当成 0 或“免费获客”。统计截到 T-2。
-- evidence: L5_evals/evidence/section15_cac_delivery_k110_result.json

SELECT source_end,
       LOWER(ad_platform) AS ad_platform,
       MIN(p_date) AS period_start, MAX(p_date) AS period_end,
       SUM(cost_usd) AS cost_usd,
       SUM(reg_user_cnt_d0) AS reg_users,
       SUM(cost_usd) / NULLIF(SUM(reg_user_cnt_d0), 0) AS channel_cac_usd
FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(stat_date,'yyyymmdd') = p_date
  AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')
GROUP BY source_end, LOWER(ad_platform)
ORDER BY source_end, cost_usd DESC;
```

### 模板 K-113

支付日报（当天口径）：支付GMV、订单、用户、当日退款、当日退款率、当天实收GMV（Web / App / 总体）（`L4_verified_queries/K-113.sql`，可试用）

```sql
-- K-113 支付日报（当天口径）：支付GMV、订单、用户、当日退款、当日退款率、当天实收GMV（Web / App / 总体）
-- status: pilot（DS 2026-12-02 评审：同意分端改写，生产重跑总体与指标卡一致）; owner: 数据组; created: 2026-12-01; rewritten: 2026-12-02（DS：所有指标分端）
-- metrics: M-PAY-001 支付GMV、M-PAY-005 支付订单数、M-PAY-006 支付用户数、
--          M-PAY-003 当日退款金额、M-PAY-004 当日退款率、M-PAY-002 当天实收GMV
-- tables: T-001 订单明细表（按支付日）、T-013 财务退款流水表（按退款完成日）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：退款按退款完成日计，不回写原支付日；当天实收GMV = 当日支付GMV − 当日退款金额。
--   有效订单、含 API；退款只算 succeeded、排除内部账号。
--   period_total 行：支付用户数为期间去重人数，其余为期间合计。
--   端（G-20）：支付端 pay_platform，WEB 为 Web，IOS / ANDROID 为 App，其余为未知；支付用户总体跨端去重。
--     退款关联原订单（related_transaction_id = transaction_id）取支付端；原订单可能很早，订单表取 end_date 及之前全部分区；
--     关联不上的退款记“未匹配”（2026-10 实测 2,190 次只有 1 次），只计入总体。iOS / Android 明细用分端支付日报（K-116）。
-- evidence（2026-12-02 分端版生产实跑 20261030~31，总体与 12-01 版逐项一致）: L5_evals/evidence/section15_payment_daily_k113_result.json

-- 1. 有效订单（按支付日、支付端）
WITH pay AS (
    SELECT TO_CHAR(pay_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(pay_platform) = 'WEB' THEN 'Web'
                WHEN UPPER(pay_platform) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           payment_id, user_id, CAST(amount_received_usd AS DOUBLE) AS amount_usd
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_order = 1
),
-- 2. 当天完成的退款（按退款完成日）
refund AS (
    SELECT TO_CHAR(event_date,'yyyymmdd') AS stat_date, related_transaction_id, amount_delta_usd
    FROM mc_prd.dwd_pollo_finance_refund_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND `status` = 'succeeded'
      AND amount_delta_original <> 0
      AND COALESCE(amount_refunded_cum_original,0) <= COALESCE(amount_total_original,0)
      AND NULLIF(TRIM(related_transaction_id),'') IS NOT NULL
      AND COALESCE(is_internal_account,0) = 0
),
-- 3. 退款按原订单的支付端（交易号在订单表唯一，直接关联；原订单可能很早，订单表取 end_date 及之前全部分区）
refund_end AS (
    SELECT r.stat_date,
           CASE WHEN UPPER(o.pay_platform) = 'WEB' THEN 'Web'
                WHEN UPPER(o.pay_platform) IN ('IOS','ANDROID') THEN 'App'
                WHEN o.transaction_id IS NULL THEN '未匹配'
                ELSE '未知' END AS end_type,
           r.amount_delta_usd
    FROM refund r
    LEFT JOIN mc_prd.dwd_pollo_transaction_order_detail_view o
      ON o.transaction_id = r.related_transaction_id
     AND o.p_date <= '${end_date}'
),
-- 4. 按天、期间汇总：各端一行，总体一行（支付用户跨端去重）
pay_agg AS (
    SELECT IF(GROUPING(stat_date) = 0, 'daily', 'period_total') AS row_type,
           COALESCE(stat_date, 'ALL') AS stat_date,
           COALESCE(end_type, '总体') AS end_type,
           MIN(stat_date) AS period_start, MAX(stat_date) AS period_end,
           SUM(amount_usd) AS pay_gmv_usd,
           COUNT(DISTINCT payment_id) AS pay_orders,
           COUNT(DISTINCT user_id) AS pay_users
    FROM pay
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
),
refund_agg AS (
    SELECT COALESCE(stat_date, 'ALL') AS stat_date,
           COALESCE(end_type, '总体') AS end_type,
           SUM(amount_delta_usd) AS refund_usd
    FROM refund_end
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
)
SELECT p.row_type, p.period_start, p.period_end, p.end_type,
       p.pay_gmv_usd, p.pay_orders, p.pay_users,
       COALESCE(r.refund_usd, 0) AS refund_usd,
       COALESCE(r.refund_usd, 0) / NULLIF(p.pay_gmv_usd, 0) AS refund_rate,
       p.pay_gmv_usd - COALESCE(r.refund_usd, 0) AS net_gmv_usd
FROM pay_agg p
LEFT JOIN refund_agg r ON r.stat_date = p.stat_date AND r.end_type = p.end_type
ORDER BY p.row_type, p.period_start, p.end_type;
```

### 模板 K-115

续订/续费日报：当日与 7 日，默认口径（自动扣费）+ 财务口径（四类合计），Web / App / 总体（`L4_verified_queries/K-115.sql`，可试用）

```sql
-- K-115 续订/续费日报：当日与 7 日，默认口径（自动扣费）+ 财务口径（四类合计），Web / App / 总体
-- status: pilot（DS 2026-12-02 评审：同意分端改写，生产重跑总体与指标卡一致）; owner: 数据组; created: 2026-12-01; rewritten: 2026-12-02（DS：所有指标分端）
-- table: T-003 续费表 ads_pollo_transaction_renewal_cohort_daily_dip（端取 WEB、APP、ALL 三行，其余四个维度取 ALL）
-- 端（G-20）：续费表 platform_type，APP 是 IOS + ANDROID 的汇总行，ALL 为总体（表内已去重，不用两端相加）。
-- parameters: ${start_date}, ${end_date} 为日期 yyyymmdd 闭区间；${as_of_date} 为取数日 yyyymmdd
-- 口径（DS 2026-12-01）：
--   默认口径只看自动扣费：当日自动续订率、当日金额续费率（及其到期批次分子）；7日续费金额、7日续订率、7日金额续费率。
--   财务口径（用户明确要求时才给）：四类合计（自动扣费、升级、降级、周期重置），当期与 7 日都输出。
--   分母：到期用户数、到期应续金额。
--   当日字段按到期批次计（当天到期订阅在 [到期−1, 到期] 内续上的那一笔），是当日续订率的分子（数仓确认维持）。
--   当天发生的全部自动扣费金额/订单/用户不用本模板，按付款日从订单表取（M-PAY-028/029/030）。
--   7 日指标只用观察窗已满 7 天的日期，未满的输出 NULL；期间合计的 7 日指标只汇总已满 7 天的日期。
--   跨日人数相加为“用户·天”，不是期间去重人数。
-- metrics: 默认 M-PAY-020/032、M-PAY-018/017/033；财务 M-PAY-022/024/034、M-PAY-023/021/035；分母 M-PAY-016/031
--   （sd_auto_* 是到期批次的当日分子，不是“当日续费金额 / 订单 / 用户”M-PAY-028/029/030，后者按付款日从订单表取）
-- evidence: L5_evals/evidence/section15_cohort_renewal_k115_result.json（2026-12-02 分端版生产实跑 20261030~31，总体与 12-01 版一致）

WITH daily AS (
    SELECT p_date                              AS stat_date,
           CASE platform_type WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' ELSE '总体' END AS end_type,
           MAX(is_7d_closed)                   AS is_7d_closed,
           SUM(expire_user_cnt)                AS expire_users,
           SUM(expire_amount_usd)              AS expire_amount_usd,
           -- 当日：自动扣费
           SUM(renew_same_day_auto_amount_usd) AS sd_auto_amount_usd,
           SUM(renew_same_day_auto_user_cnt)   AS sd_auto_users,
           SUM(renew_same_day_auto_sub_cnt)    AS sd_auto_orders,
           -- 当期：四类合计（财务口径）
           SUM(renew_same_day_amount_usd)      AS sd_all4_amount_usd,
           SUM(renew_same_day_user_cnt)        AS sd_all4_users,
           -- 7 日：自动扣费
           SUM(renew_7d_auto_amount_usd)       AS r7_auto_amount_usd,
           SUM(renew_7d_auto_user_cnt)         AS r7_auto_users,
           -- 7 日：四类合计（财务口径）
           SUM(renew_7d_amount_usd)            AS r7_all4_amount_usd,
           SUM(renew_7d_user_cnt)              AS r7_all4_users
    FROM mc_prd.ads_pollo_transaction_renewal_cohort_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'),-1,'dd'),'yyyymmdd')
      AND platform_type IN ('ALL', 'WEB', 'APP') AND plan_cycle = 'ALL' AND plan_tier = 'ALL'
      AND renew_stage = 'ALL' AND borderline_tag = 'ALL'
    GROUP BY p_date, platform_type
)
SELECT 'daily' AS row_type, stat_date AS period_start, stat_date AS period_end, end_type,
       expire_users, expire_amount_usd,
       -- 默认口径：当日
       sd_auto_amount_usd, sd_auto_users, sd_auto_orders,
       sd_auto_users / NULLIF(expire_users, 0)               AS sd_auto_renewal_rate,
       sd_auto_amount_usd / NULLIF(expire_amount_usd, 0)     AS sd_auto_amount_renewal_rate,
       -- 默认口径：7 日
       IF(is_7d_closed = 1, r7_auto_amount_usd, NULL)                         AS r7_auto_amount_usd,
       IF(is_7d_closed = 1, r7_auto_users / NULLIF(expire_users, 0), NULL)     AS r7_auto_renewal_rate,
       IF(is_7d_closed = 1, r7_auto_amount_usd / NULLIF(expire_amount_usd, 0), NULL) AS r7_auto_amount_renewal_rate,
       -- 财务口径：当期
       sd_all4_amount_usd,
       sd_all4_users / NULLIF(expire_users, 0)               AS sd_fin_renewal_rate,
       sd_all4_amount_usd / NULLIF(expire_amount_usd, 0)     AS sd_fin_amount_renewal_rate,
       -- 财务口径：7 日
       IF(is_7d_closed = 1, r7_all4_amount_usd, NULL)                         AS r7_all4_amount_usd,
       IF(is_7d_closed = 1, r7_all4_users / NULLIF(expire_users, 0), NULL)     AS r7_fin_renewal_rate,
       IF(is_7d_closed = 1, r7_all4_amount_usd / NULLIF(expire_amount_usd, 0), NULL) AS r7_fin_amount_renewal_rate
FROM daily
UNION ALL
SELECT 'period_total', MIN(stat_date), MAX(stat_date), end_type,
       SUM(expire_users), SUM(expire_amount_usd),
       SUM(sd_auto_amount_usd), SUM(sd_auto_users), SUM(sd_auto_orders),
       SUM(sd_auto_users) / NULLIF(SUM(expire_users), 0),
       SUM(sd_auto_amount_usd) / NULLIF(SUM(expire_amount_usd), 0),
       SUM(IF(is_7d_closed = 1, r7_auto_amount_usd, NULL)),
       SUM(IF(is_7d_closed = 1, r7_auto_users, NULL)) / NULLIF(SUM(IF(is_7d_closed = 1, expire_users, NULL)), 0),
       SUM(IF(is_7d_closed = 1, r7_auto_amount_usd, NULL)) / NULLIF(SUM(IF(is_7d_closed = 1, expire_amount_usd, NULL)), 0),
       SUM(sd_all4_amount_usd),
       SUM(sd_all4_users) / NULLIF(SUM(expire_users), 0),
       SUM(sd_all4_amount_usd) / NULLIF(SUM(expire_amount_usd), 0),
       SUM(IF(is_7d_closed = 1, r7_all4_amount_usd, NULL)),
       SUM(IF(is_7d_closed = 1, r7_all4_users, NULL)) / NULLIF(SUM(IF(is_7d_closed = 1, expire_users, NULL)), 0),
       SUM(IF(is_7d_closed = 1, r7_all4_amount_usd, NULL)) / NULLIF(SUM(IF(is_7d_closed = 1, expire_amount_usd, NULL)), 0)
FROM daily
GROUP BY end_type
ORDER BY row_type, period_start, end_type;
```

### 模板 K-116

分端支付日报（当天口径）：各端的支付GMV、当日退款、当日退款率、当天实收GMV（`L4_verified_queries/K-116.sql`，可试用）

```sql
-- K-116 分端支付日报（当天口径）：各端的支付GMV、当日退款、当日退款率、当天实收GMV
-- status: pilot（DS 2026-12-02 评审确认；同日去掉按交易号取 MAX 的冗余 CTE，改直接关联）; owner: 数据组; created: 2026-12-01
-- metrics: M-PAY-001 支付GMV、M-PAY-003 当日退款金额、M-PAY-004 当日退款率、M-PAY-002 当天实收GMV，按支付端拆分
-- tables: T-001 订单明细表（按支付日；退款关联原订单取端）、T-013 财务退款流水表（按退款完成日）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：报表看当天分端退款，必须关联原订单取支付端。
--   关联：退款流水 related_transaction_id = 订单 transaction_id；原订单可能很早，所以订单表取 end_date 及之前全部分区。
--   2026-10 实测 2,190 次退款匹配 2,189 次，未匹配 1 次（$111），未匹配的退款单列“未匹配”，不并入任何端。
--   端别：支付端 WEB / IOS / ANDROID / UNKNOWN；App = IOS + ANDROID，可直接相加。
--   分析某批订单的退款（按支付日追踪）不用本模板，直接用订单表的退款字段。
-- evidence: L5_evals/evidence/section15_payment_daily_by_platform_k116_result.json（2026-12-01 生产实跑 20261030~31）

-- 1. 每天每端的支付
WITH pay AS (
    SELECT TO_CHAR(pay_date,'yyyymmdd') AS stat_date,
           UPPER(pay_platform) AS pay_platform,
           SUM(CAST(amount_received_usd AS DOUBLE)) AS pay_gmv_usd
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_order = 1
    GROUP BY TO_CHAR(pay_date,'yyyymmdd'), UPPER(pay_platform)
),
-- 2. 每天实际完成的退款
refund AS (
    SELECT TO_CHAR(event_date,'yyyymmdd') AS stat_date,
           related_transaction_id,
           amount_delta_usd
    FROM mc_prd.dwd_pollo_finance_refund_event_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(event_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND `status` = 'succeeded'
      AND amount_delta_original <> 0
      AND COALESCE(amount_refunded_cum_original,0) <= COALESCE(amount_total_original,0)
      AND NULLIF(TRIM(related_transaction_id),'') IS NOT NULL
      AND COALESCE(is_internal_account,0) = 0
),
-- 3. 退款按原订单的支付端汇总（交易号在订单表唯一，直接关联；原订单可能很早，订单表取 end_date 及之前全部分区）
refund_by_platform AS (
    SELECT r.stat_date,
           COALESCE(UPPER(o.pay_platform), '未匹配') AS pay_platform,
           SUM(r.amount_delta_usd) AS refund_usd
    FROM refund r
    LEFT JOIN mc_prd.dwd_pollo_transaction_order_detail_view o
      ON o.transaction_id = r.related_transaction_id
     AND o.p_date <= '${end_date}'
    GROUP BY r.stat_date, COALESCE(UPPER(o.pay_platform), '未匹配')
),
-- 4. 支付与退款按 天 × 端 合并
daily AS (
    SELECT COALESCE(p.stat_date, r.stat_date) AS stat_date,
           COALESCE(p.pay_platform, r.pay_platform) AS pay_platform,
           COALESCE(p.pay_gmv_usd, 0) AS pay_gmv_usd,
           COALESCE(r.refund_usd, 0) AS refund_usd
    FROM pay p
    FULL OUTER JOIN refund_by_platform r
      ON p.stat_date = r.stat_date AND p.pay_platform = r.pay_platform
)
SELECT 'daily' AS row_type, stat_date AS period_start, stat_date AS period_end, pay_platform,
       pay_gmv_usd, refund_usd,
       refund_usd / NULLIF(pay_gmv_usd, 0) AS refund_rate,
       pay_gmv_usd - refund_usd AS net_gmv_usd
FROM daily
UNION ALL
SELECT 'period_total', MIN(stat_date), MAX(stat_date), pay_platform,
       SUM(pay_gmv_usd), SUM(refund_usd),
       SUM(refund_usd) / NULLIF(SUM(pay_gmv_usd), 0),
       SUM(pay_gmv_usd) - SUM(refund_usd)
FROM daily
GROUP BY pay_platform
ORDER BY row_type, period_start, pay_platform;
```

### 模板 K-117

创作日报：任务漏斗、作品、创作用户、积分、成本、采纳（Web / App / 总体）（`L4_verified_queries/K-117.sql`，可试用）

```sql
-- K-117 创作日报：任务漏斗、作品、创作用户、积分、成本、采纳（Web / App / 总体）
-- status: pilot（DS 2026-12-02 评审：同意分端改写，生产重跑总体与指标卡一致）; owner: 数据组; created: 2026-12-01; rewritten: 2026-12-02（DS：所有指标分端；采纳日口径与 3 日口径一并输出）
-- tables: T-006 创作任务表 dwd_pollo_creation_task_dip（按任务创建日）、T-012 用户采纳日汇总（按采纳发生日）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- metrics: M-CRE-001 创作任务数、M-CRE-002 请求任务数、M-CRE-003 成功任务数、M-CRE-004 采纳任务数（3日）、
--          M-CRE-017 产出作品数、M-CRE-005 成功作品数、M-CRE-006 3日采纳作品数、M-CRE-008 创作用户数、
--          M-CRE-007 积分消耗、M-CRE-015 生成成本、M-CRE-019 当天采纳任务数、M-CRE-022 当天采纳作品数、
--          M-CRE-023 当日作品采纳率，及成功率、采纳率、人均指标
-- 口径（DS 2026-12-01）：
--   有效任务 is_valid_task=1 只排除内部账号和内部 IP；被风控/审核拦截、失败的任务都算创作，只是没有成功请求。
--   大盘含 API 任务。作品数默认指成功作品。采纳率默认任务采纳率 = 3日采纳任务 ÷ 成功任务。
--   临时口径（交付须注明）：请求任务用 submit_time 非空（会漏语音转写，DW-04）；成功判定对转写偏低约 250 个/天（DW-05）；
--   积分消耗只算成功任务（DW-01）。3日采纳按任务创建日归属，不限成熟期。
--   period_total 行：创作用户数为期间去重人数，其余为期间合计。
--   端（G-20）：任务 platform_type，WEB 为 Web，IOS / ANDROID 为 App，其余为未知；总体含未知，创作用户跨端去重。
--   采纳（G-21）：3 日口径按任务创建日（最近 3 天还没走完，数会偏低，交付注明）；采纳日口径（当天采纳任务、作品）
--     按采纳发生日，来自用户采纳日汇总 dws_pollo_creation_user_adopt_daily_dip，按任务端拆。
--     当日作品采纳率 = 当天采纳作品 ÷ 同一天创建任务的成功作品。期间合计的采纳日数为“任务日 / 作品日”累计。
-- evidence: L5_evals/evidence/section15_creation_daily_k117_result.json（2026-12-02 分端版生产实跑）

-- 1. 有效任务（按任务创建日、任务端）
WITH task AS (
    SELECT TO_CHAR(created_time,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           record_id, user_id, submit_time, is_success_by_output,
           output_cnt, success_output_cnt, create_date_adopted_output_cnt_3d,
           credit_consume, cost_usd
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(created_time,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_task = 1
),
-- 2. 采纳日口径：当天采纳任务、作品（按采纳发生日、任务端）
adopt AS (
    SELECT TO_CHAR(stat_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           adopt_date_task_cnt, adopt_date_output_cnt
    FROM mc_prd.dws_pollo_creation_user_adopt_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND is_valid_task = 1
),
-- 3. 每天、期间的任务指标：各端一行，总体一行（创作用户跨端去重）
task_agg AS (
    SELECT IF(GROUPING(stat_date) = 0, 'daily', 'period_total') AS row_type,
           COALESCE(stat_date, 'ALL') AS stat_date,
           COALESCE(end_type, '总体') AS end_type,
           MIN(stat_date) AS period_start, MAX(stat_date) AS period_end,
           COUNT(DISTINCT record_id) AS task_cnt,
           COUNT(DISTINCT IF(submit_time IS NOT NULL, record_id, NULL)) AS request_task_cnt,
           COUNT(DISTINCT IF(is_success_by_output = 1, record_id, NULL)) AS success_task_cnt,
           COUNT(DISTINCT IF(create_date_adopted_output_cnt_3d > 0, record_id, NULL)) AS adopted_task_cnt_3d,
           SUM(output_cnt) AS output_cnt,
           SUM(success_output_cnt) AS success_output_cnt,
           SUM(create_date_adopted_output_cnt_3d) AS adopted_output_cnt_3d,
           COUNT(DISTINCT user_id) AS creator_cnt,
           SUM(IF(is_success_by_output = 1, credit_consume, 0)) AS credit_consume_success,
           SUM(cost_usd) AS cost_usd
    FROM task
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
),
-- 4. 采纳日口径同样按天、期间汇总
adopt_agg AS (
    SELECT COALESCE(stat_date, 'ALL') AS stat_date,
           COALESCE(end_type, '总体') AS end_type,
           SUM(adopt_date_task_cnt) AS adopt_day_task_cnt,
           SUM(adopt_date_output_cnt) AS adopt_day_output_cnt
    FROM adopt
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
)
SELECT t.row_type, t.period_start, t.period_end, t.end_type,
       t.task_cnt, t.request_task_cnt, t.success_task_cnt,
       t.output_cnt, t.success_output_cnt, t.creator_cnt,
       t.credit_consume_success, t.cost_usd,
       t.adopted_task_cnt_3d, t.adopted_output_cnt_3d,
       a.adopt_day_task_cnt, a.adopt_day_output_cnt,
       t.success_task_cnt / NULLIF(t.task_cnt, 0)                AS task_success_rate,
       t.success_output_cnt / NULLIF(t.output_cnt, 0)            AS output_success_rate,
       t.adopted_task_cnt_3d / NULLIF(t.success_task_cnt, 0)     AS task_adopt_rate_3d,
       t.adopted_output_cnt_3d / NULLIF(t.success_output_cnt, 0) AS output_adopt_rate_3d,
       a.adopt_day_output_cnt / NULLIF(t.success_output_cnt, 0)  AS adopt_day_output_rate,
       t.task_cnt / NULLIF(t.creator_cnt, 0)                     AS tasks_per_creator,
       t.credit_consume_success / NULLIF(t.creator_cnt, 0)       AS credits_per_creator
FROM task_agg t
LEFT JOIN adopt_agg a ON a.stat_date = t.stat_date AND a.end_type = t.end_type
ORDER BY t.row_type, t.period_start, t.end_type;
```

### 模板 K-118

分交易类型日报：各交易类型的支付GMV、订单、用户（Web / App / 总体），含首订、积分包、套餐升级、当日续费（按付款日）（`L4_verified_queries/K-118.sql`，可试用）

```sql
-- K-118 分交易类型日报：各交易类型的支付GMV、订单、用户（Web / App / 总体），含首订、积分包、套餐升级、当日续费（按付款日）
-- status: pilot（DS 2026-12-02 评审通过）; owner: 数据组; created: 2026-12-02
-- metrics: M-PAY-010 首订用户数、M-PAY-011 首订GMV、M-PAY-036 首订订单量（NEW_SUB）；
--          M-PAY-037 积分包GMV、M-PAY-038 积分包支付订单量（ADDON）；M-PAY-039 套餐升级GMV、M-PAY-040 套餐升级支付订单量（UPGRADE）；
--          M-PAY-028 当日续费金额、M-PAY-029 当日续订用户数、M-PAY-030 当日续订订单量（RENEW，按付款日）
-- table: T-001 订单明细表 dwd_pollo_transaction_order_detail_view（按支付日）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：
--   有效订单；金额为实付（含税款、服务费），不扣退款。交易类型按 UPPER(pay_type) 逐类输出（D-002）：
--   NEW_SUB 首订（重新订阅 RESUBSCRIBE 不算首订）、ADDON 积分包、UPGRADE 套餐升级、RENEW 自动续费，其余类型照常列出。
--   当日续费金额 / 用户 / 订单 = 当天付款日的全部 RENEW，不限到期日（不是续费表的到期批次口径）。
--   已知：2026-10 有 59 单 iOS 首次订阅被数仓记成 UPGRADE（DW-09），修正前首订略少、升级略多。
--   端（G-20）：支付端 pay_platform，WEB 为 Web，IOS / ANDROID 为 App，其余为未知；用户数总体跨端去重。
--   period_total 行：用户数为期间去重人数，其余为期间合计。
-- evidence: L5_evals/evidence/section15_payment_gap_templates_result.json（2026-12-02 生产实跑）

-- 1. 有效订单（按支付日、支付端、交易类型）
WITH pay AS (
    SELECT TO_CHAR(pay_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(pay_platform) = 'WEB' THEN 'Web'
                WHEN UPPER(pay_platform) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           UPPER(pay_type) AS pay_type,
           payment_id, user_id, CAST(amount_received_usd AS DOUBLE) AS amount_usd
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_order = 1
)
-- 2. 按天、期间汇总：各端一行，总体一行
SELECT IF(GROUPING(stat_date) = 0, 'daily', 'period_total') AS row_type,
       MIN(stat_date) AS period_start, MAX(stat_date) AS period_end,
       COALESCE(end_type, '总体') AS end_type,
       pay_type,
       SUM(amount_usd) AS gmv_usd,
       COUNT(DISTINCT payment_id) AS orders,
       COUNT(DISTINCT user_id) AS users
FROM pay
GROUP BY stat_date, end_type, pay_type
GROUPING SETS ((stat_date, end_type, pay_type), (stat_date, pay_type), (end_type, pay_type), (pay_type))
ORDER BY row_type, period_start, pay_type, end_type;
```

### 模板 K-119

付费墙漏斗日报：付费墙登录DAU、曝光率、付费墙提交率、提交支付率（Web / App / 总体）（`L4_verified_queries/K-119.sql`，可试用）

```sql
-- K-119 付费墙漏斗日报：付费墙登录DAU、曝光率、付费墙提交率、提交支付率（Web / App / 总体）
-- status: pilot（DS 2026-12-02 评审：四个人数 + 三个比率）; owner: 数据组; created: 2026-12-02
-- metrics: M-PAY-012 付费墙登录DAU、M-PAY-013 付费墙曝光率、M-PAY-014 付费墙提交率、M-PAY-015 提交支付率
-- table: T-002 付费墙日表 ads_pollo_transaction_paywall_user_daily_dip（一行 = 用户 × 日 × 端）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：
--   付费墙日表只用于支付链路，不用来区分新老。支付只含主动支付，不含自动续费；金额不能当支付GMV用（P-19）。
--   付费墙登录DAU = is_active = 1 的用户（P-24）；曝光率 = 曝光用户 ÷ 付费墙登录DAU（DS 2026-12-02）；
--   付费墙提交率 = 提交 ÷ 曝光；提交支付率 = 主动支付 ÷ 提交（转化写明环节，G-18）。
--   端（G-20）：platform_type，WEB 为 Web，IOS / ANDROID 为 App；人数按用户去重，总体跨端去重（同一人同日在两端只算一次）。
--   多天合计是人日，不是期间去重人数。
-- evidence: L5_evals/evidence/section15_payment_gap_templates_result.json（2026-12-02 生产实跑）

-- 1. 付费墙日表（按端）
WITH paywall AS (
    SELECT TO_CHAR(stat_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(platform_type) = 'WEB' THEN 'Web'
                WHEN UPPER(platform_type) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           user_id, is_active, is_paywall_expose, is_paywall_submit, is_pay
    FROM mc_prd.ads_pollo_transaction_paywall_user_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
),
-- 2. 各步人数：各端一行，总体一行（跨端去重）
funnel AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
           COUNT(DISTINCT IF(is_active = 1, user_id, NULL)) AS paywall_active_uv,
           COUNT(DISTINCT IF(is_paywall_expose = 1, user_id, NULL)) AS expose_uv,
           COUNT(DISTINCT IF(is_paywall_submit = 1, user_id, NULL)) AS submit_uv,
           COUNT(DISTINCT IF(is_pay = 1, user_id, NULL)) AS pay_uv
    FROM paywall
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
)
SELECT stat_date, end_type,
       paywall_active_uv, expose_uv, submit_uv, pay_uv,
       expose_uv / NULLIF(paywall_active_uv, 0)        AS paywall_expose_rate,
       submit_uv / NULLIF(expose_uv, 0)                AS paywall_submit_rate,
       pay_uv / NULLIF(submit_uv, 0)                   AS submit_pay_rate
FROM funnel
ORDER BY stat_date, end_type;
```

### 模板 K-120

按支付日追踪退款（分析用）：某天 / 某批订单到取数日为止被退了多少（Web / App / 总体）（`L4_verified_queries/K-120.sql`，可试用）

```sql
-- K-120 按支付日追踪退款（分析用）：某天 / 某批订单到取数日为止被退了多少（Web / App / 总体）
-- status: pilot（DS 2026-12-02 评审通过）; owner: 数据组; created: 2026-12-02
-- metrics: M-PAY-025 按支付日追踪的退款金额、M-PAY-026 按支付日的订单退款率、M-PAY-027 按支付日实收GMV；M-PAY-001 支付GMV 作分母
-- table: T-001 订单明细表 dwd_pollo_transaction_order_detail_view（按支付日）
-- parameters: ${start_date}, ${end_date}，支付日 yyyymmdd 闭区间（UTC+8）
-- 口径（DS 2026-12-01）：
--   分析用，不用于日常报表；日常的“当日退款、当天实收GMV”按退款完成日，用支付日报（K-113）。
--   退款回写到原订单的支付日，是“到取数当天为止”的累计，之后还会变（数会随新退款上升），交付写明取数日期。
--   有效订单、含 API；实收 = 实付 − 累计退款，不扣税款、服务费。
--   端（G-20）：支付端 pay_platform，WEB 为 Web，IOS / ANDROID 为 App，其余为未知。
-- evidence: L5_evals/evidence/section15_payment_gap_templates_result.json（2026-12-02 生产实跑）

-- 1. 有效订单（按支付日、支付端）
WITH pay AS (
    SELECT TO_CHAR(pay_date,'yyyymmdd') AS stat_date,
           CASE WHEN UPPER(pay_platform) = 'WEB' THEN 'Web'
                WHEN UPPER(pay_platform) IN ('IOS','ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           CAST(amount_received_usd AS DOUBLE) AS amount_usd,
           CAST(refund_usd_amount AS DOUBLE) AS refund_usd,
           CAST(revenue_usd_amount AS DOUBLE) AS revenue_usd
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(pay_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND is_valid_order = 1
)
-- 2. 按天、期间汇总：各端一行，总体一行
SELECT IF(GROUPING(stat_date) = 0, 'daily', 'period_total') AS row_type,
       MIN(stat_date) AS period_start, MAX(stat_date) AS period_end,
       COALESCE(end_type, '总体') AS end_type,
       SUM(amount_usd) AS pay_gmv_usd,
       SUM(refund_usd) AS paydate_refund_usd,
       SUM(refund_usd) / NULLIF(SUM(amount_usd), 0) AS paydate_refund_rate,
       SUM(revenue_usd) AS paydate_net_gmv_usd
FROM pay
GROUP BY stat_date, end_type
GROUPING SETS ((stat_date, end_type), (stat_date), (end_type), ())
ORDER BY row_type, period_start, end_type;
```

### 模板 K-121

在订用户数与活跃在订用户数（Web / App / 总体，逐日）（`L4_verified_queries/K-121.sql`，可试用）

```sql
-- K-121 在订用户数与活跃在订用户数（Web / App / 总体，逐日）
-- status: pilot（DS 2026-12-02 评审通过）; owner: 数据组; created: 2026-12-02
-- metrics: M-PAY-019 在订用户数、M-USR-006 活跃在订用户数
-- table: T-005 用户活跃日表 ads_pollo_user_active_daily_dip
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径：
--   在订用户数 = 统计日仍持有有效订阅的用户（存量，vpu）；活跃在订用户数 = 当日活跃的在订用户（subscribed_active_user_cnt）。
--   三个维度钉住：client_type 取 WEB、APP、汇总三行（APP = iOS ∪ Android 合并行，不加子端行），country、borderline_tag 取汇总。
--   端（G-20）：总体取汇总行，不用两端相加。多天合计是人日，不是期间去重人数。
-- evidence: L5_evals/evidence/section15_payment_gap_templates_result.json（2026-12-02 生产实跑）
SELECT p_date AS stat_date,
       CASE client_type WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' ELSE '总体' END AS end_type,
       SUM(vpu) AS subscribed_users,
       SUM(subscribed_active_user_cnt) AS subscribed_active_users
FROM mc_prd.ads_pollo_user_active_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(stat_date, 'yyyymmdd') = p_date
  AND client_type IN ('汇总', 'WEB', 'APP')
  AND country = '汇总'
  AND borderline_tag = '汇总'
GROUP BY p_date, client_type
ORDER BY stat_date, end_type;
```

### 模板 K-135

Agent 支付归因（含账单页点击补充）：归因订单、归因 GMV、支付用户及支付侧比率（Web / App / 总体，逐日）（`L4_verified_queries/K-135.sql`，可试用）

```sql
-- K-135 Agent 支付归因（含账单页点击补充）：归因订单、归因 GMV、支付用户及支付侧比率（Web / App / 总体，逐日）
-- status: pilot（DS 与同事 2026-12-03 评审通过）; owner: 数据组; created: 2026-12-03
-- metrics: M-AGT-010 Agent 归因 GMV、M-AGT-014 Agent 归因订单数、M-AGT-013 Agent 支付用户数、
--          M-AGT-016 Agent 提交支付率、M-AGT-027 Agent 曝光支付率、M-AGT-017 Agent ARPPU、M-AGT-018 Agent 收入占比
-- tables: 订单来源证据 dwd_pollo_transaction_order_source_dip、订单事实 dwd_pollo_transaction_order_dip、
--         付费墙事件事实 dwd_pollo_behavior_paywall_event_dip、账号维 dim_pollo_user_account_dfp、Agent 支付漏斗日报（曝光、提交、全站 GMV）
-- parameters: ${start_date}, ${end_date}，支付日 yyyymmdd 闭区间（UTC+8）
-- 归因规则（DS 2026-12-03）：
--   1. 数仓已归因：付款前、同一天同一端最后一次提交订阅，按付费墙会话 ID 连到 Agent 付费墙曝光（订单来源证据 is_agent_attributed = 1）。
--   2. 账单页点击补充（数仓未实现，DW-36）：Web 订单付款前最后一次提交是账单页“刷新账单”点击（refresh_billing_click，没有会话 ID），
--      且点击前当天最近一次付费墙曝光（弹窗 sub_start，或进入账单页 / 定价页）是 Agent 的，也归给 Agent。
--   订单范围：主动付费、实付大于 0（订单来源证据收录范围）；金额为实收美元，不扣退款；剔除内部账号（任一规则命中）。
--   端（G-20）：支付端 pay_platform，WEB 为 Web，IOS / ANDROID 为 App，其余为未知；支付用户总体跨端去重。
--   比率的曝光、提交用户和全站 GMV 取 Agent 支付漏斗日报（端组 APP 含未知端，DW-10）。多天看时先合计再相除。
-- evidence: L5_evals/evidence/section15_agent_attribution_k135_result.json（2026-12-03 生产实跑）
WITH
-- 1. 主动付费订单（订单来源证据），带金额与支付端
pay_order AS (
    SELECT s.payment_id, s.p_date AS stat_date, s.user_id, s.pay_time, s.is_agent_attributed,
           UPPER(s.pay_platform) AS pay_platform,
           o.amount_received_usd
    FROM mc_prd.dwd_pollo_transaction_order_source_dip s
    JOIN mc_prd.dwd_pollo_transaction_order_dip o
      ON o.payment_id = s.payment_id AND o.p_date = s.p_date
    WHERE s.p_date BETWEEN '${start_date}' AND '${end_date}'
),
-- 2. Web 订单付款前、当天的提交，取最后一次
web_submit AS (
    SELECT p.payment_id, p.stat_date, p.user_id, e.event_time AS submit_time, e.sub_start_id,
           MAX(e.event_time) OVER (PARTITION BY p.payment_id) AS last_submit_time
    FROM pay_order p
    JOIN mc_prd.dwd_pollo_behavior_paywall_event_dip e
      ON e.p_date = p.stat_date AND e.uid = p.user_id
    WHERE p.pay_platform = 'WEB'
      AND p.is_agent_attributed = 0
      AND e.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND e.event_date = e.p_date
      AND e.platform_type = 'WEB'
      AND e.event_step IN ('SUBMIT', 'BILLING')
      AND e.event_time <= p.pay_time
),
-- 3. 最后一次提交是账单页点击（没有会话 ID）的订单
billing_last AS (
    SELECT payment_id, stat_date, user_id, MAX(last_submit_time) AS click_time
    FROM web_submit
    WHERE submit_time = last_submit_time
    GROUP BY payment_id, stat_date, user_id
    HAVING COUNT(*) = SUM(IF(sub_start_id IS NULL, 1, 0))
),
-- 4. 点击前当天最近一次付费墙曝光（弹窗或账单页 / 定价页）是否 Agent
billing_agent AS (
    SELECT b.payment_id,
           MAX_BY(e.is_agent_expose, CONCAT(TO_CHAR(e.event_time, 'yyyymmddhh24missff3'), e.event_record_id)) AS latest_is_agent
    FROM billing_last b
    JOIN mc_prd.dwd_pollo_behavior_paywall_event_dip e
      ON e.p_date = b.stat_date AND e.uid = b.user_id
    WHERE e.p_date BETWEEN '${start_date}' AND '${end_date}'
      AND e.event_date = e.p_date
      AND e.platform_type = 'WEB'
      AND e.event_step IN ('EXPOSE', 'PAGE')
      AND e.event_time <= b.click_time
    GROUP BY b.payment_id
),
-- 5. Agent 归因订单 = 数仓已归因 + 账单页点击补充，剔除内部账号
agent_order AS (
    SELECT p.stat_date,
           CASE WHEN p.pay_platform = 'WEB' THEN 'Web'
                WHEN p.pay_platform IN ('IOS', 'ANDROID') THEN 'App'
                ELSE '未知' END AS end_type,
           p.payment_id, p.user_id, p.amount_received_usd
    FROM pay_order p
    LEFT JOIN billing_agent b ON b.payment_id = p.payment_id
    LEFT ANTI JOIN (
        SELECT user_id FROM mc_prd.dim_pollo_user_account_dfp
        WHERE p_date = '${end_date}' AND (is_internal_account = 1 OR is_internal_user_da = 1)
    ) i ON i.user_id = p.user_id
    WHERE p.is_agent_attributed = 1 OR b.latest_is_agent = 1
),
agent_pay AS (
    SELECT stat_date, COALESCE(end_type, '总体') AS end_type,
           COUNT(DISTINCT payment_id) AS agent_pay_order_cnt,
           SUM(amount_received_usd) AS agent_gmv_usd,
           COUNT(DISTINCT user_id) AS agent_pay_uv
    FROM agent_order
    GROUP BY stat_date, end_type
    GROUPING SETS ((stat_date, end_type), (stat_date))
),
-- 6. 曝光、提交用户与全站 GMV（Agent 支付漏斗日报，三个维度钉住“汇总”）
funnel AS (
    SELECT p_date AS stat_date,
           CASE platform_group WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' ELSE '总体' END AS end_type,
           paywall_expose_uv, paywall_submit_uv, site_gmv_usd
    FROM mc_prd.ads_pollo_transaction_agent_pay_funnel_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND agent_user_type = '汇总' AND sub_status = '汇总'
)
-- 7. 同日同端合并与相除
SELECT f.stat_date, f.end_type,
       COALESCE(a.agent_pay_order_cnt, 0) AS agent_pay_order_cnt,
       COALESCE(a.agent_gmv_usd, 0) AS agent_gmv_usd,
       COALESCE(a.agent_pay_uv, 0) AS agent_pay_uv,
       f.paywall_expose_uv, f.paywall_submit_uv, f.site_gmv_usd,
       COALESCE(a.agent_pay_uv, 0) / NULLIF(f.paywall_submit_uv, 0) AS submit_to_pay_rate,
       COALESCE(a.agent_pay_uv, 0) / NULLIF(f.paywall_expose_uv, 0) AS pay_conv_rate,
       a.agent_gmv_usd / NULLIF(a.agent_pay_uv, 0) AS arppu_usd,
       COALESCE(a.agent_gmv_usd, 0) / NULLIF(f.site_gmv_usd, 0) AS agent_gmv_share
FROM funnel f
LEFT JOIN agent_pay a ON a.stat_date = f.stat_date AND a.end_type = f.end_type
ORDER BY f.stat_date, f.end_type;
```
