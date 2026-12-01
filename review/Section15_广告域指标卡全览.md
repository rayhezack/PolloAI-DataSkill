# 广告域指标卡全览

更新：2026-12-01。广告域只用投放日表 `ads_pollo_ad_attribution_delivery_daily_hip` 作主表，所有指标按 Web、App、总体三组给，不做平台限制。每张卡写明含义、算法、口径、时间、单位、状态、限制、实跑值和一段可运行的 SQL；SQL 都在 2026-12-01 生产实跑（取数日 2026-12-01；日指标为 2026-10-31，回收为投放日 2026-10-01~27 的 D30，渠道 CAC 为 2026-10-30~31）。编号只在标题后的括号里。

**结论：广告域 16 个在用指标全部可试用。千次展示成本暂停观测；ROI 已删除；注册日表暂不使用。**

## 用到的表

| 表 | 真实表名 | 用来算什么 |
|---|---|---|
| 投放日表 | `ads_pollo_ad_attribution_delivery_daily_hip` | 广告域全部指标（唯一主表） |
| 注册日表 | `ads_pollo_ad_attribution_daily_dip` | 暂不使用（DS 2026-12-01） |

## 所有指标共用的规则

| 规则 | 内容 |
|---|---|
| 分端 | 按 Web、App、总体给；表里没有汇总行，总体 = Web + App；App 的渠道值“汇总”是明细行，不能过滤 |
| 平台 | 不做平台限制，Web、App 都用全部广告平台 |
| 数据成熟 | 统计截到 T-2；Dn 窗口还要求投放日 + N ≤ 昨日；all 是截至取数日的累计 |
| 先汇总再相除 | 所有比率都先合计分子分母再相除，不平均各天、各渠道的比率 |
| 展示、点击为空 | Yahoo 展示、点击整列为空，google/bing/naver 也有少量空行；点击率、单次点击成本、点击注册率只用有值的行 |
| 空值 | 成本或注册为空不等于 0，不能说成“免费获客” |
| 暂停与删除 | 千次展示成本暂停观测；ROI 已删除，不算 LTV/CAC，也不把 ROI 自动换成 ROAS |

## 速览

| 指标 | 状态 | 实跑 |
|---|---|---|
| 广告消耗 | 可试用 | 10/31 Web $19,774.89；App $9,449.59；总体 $29,224.48 |
| 展示数 | 可试用 | 10/31 Web 456,005；App 1,875,365；总体 2,331,370 |
| 点击数 | 可试用 | 10/31 Web 74,818；App 28,608；总体 103,426 |
| 点击率 CTR | 可试用 | 10/31 Web 16.41%；App 1.53%；总体 4.44% |
| 单次点击成本 CPC | 可试用 | 10/31 Web $0.260；App $0.330；总体 $0.280 |
| 广告安装数 | 可试用 | 10/31 Web 空；App 6,634；总体 6,634 |
| 单次安装成本 CPI | 可试用 | 10/31 Web 空；App $1.424；总体 $1.424 |
| 广告注册用户数（Dn） | 可试用 | 10/31 D0 Web 18,933；App 4,474；总体 23,407 |
| 点击注册率 | 可试用 | 10/31 Web 25.04%；App 15.64%；总体 22.44% |
| 大盘获客成本 CAC | 可试用 | 10/31 Web $1.044；App $2.112；总体 $1.249 |
| 渠道获客成本 CAC | 可试用 | Web google $0.97、bing $1.69；App meta $2.09、asa $1.31（section15_cac_delivery_k110_result.json） |
| 广告首购用户数（Dn） | 可试用 | 10/31 D0 Web 105；App 246；总体 351 |
| 广告首购GMV（Dn） | 可试用 | 10/31 D0 Web $7,942.90；App $4,590.87；总体 $12,533.78 |
| 广告归因GMV（Dn） | 可试用 | D30（投放日 10/01~27，全部平台）Web $321,858；App $251,573；总体 $573,431 |
| 广告LTV（Dn） | 可试用 | D30（投放日 10/01~27，全部平台）Web $0.80；App $2.07；总体 $1.10 |
| 广告ROAS（Dn） | 可试用 | D30（投放日 10/01~27，全部平台）Web 0.79；App 1.05；总体 0.88 |

## 一、投放基础量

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

## 二、投放效率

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

## 三、App 安装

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

## 四、注册与获客成本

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

## 五、首购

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

## 六、回收：GMV、LTV、ROAS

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

## 现成模板

| 模板 | 用途 | 文件 |
|---|---|---|
| 大盘 CAC | 每天和期间合计，Web / App / 总体 | `L4_verified_queries/K-107.sql` |
| 渠道 CAC | 按端 × 平台，期间合计 | `L4_verified_queries/K-110.sql` |
| LTV 与 ROAS | 按端 × 平台，再给端合计与总体；任选一个窗口 | `L4_verified_queries/K-109.sql` |

## 暂停观测

千次展示成本（M-AD-017）：DS 2026-12-01 决定暂不观测，卡片保留为历史，不出数；用户问到时说明当前不提供。
