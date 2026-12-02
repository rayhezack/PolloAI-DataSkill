# 实验域总览

首版：2026-12-02。实验域只负责 AB 实验回收：一份回收明细 SQL（按分流主键分 uid、did 两份）加一个回收工具，口径、检验和出图都在里面，问数 Skill 的日常取数不读这里。所有 SQL 都在 2026-12-02 生产实跑，核对记录见 `L5_evals/evidence/experiment_recovery_20261202.md`。

**结论：回收指标对齐你在火山建的 AB 指标组（付费 14、付费墙漏斗 5、创作 14），另补点位留存和 did 的登录 / 注册设备占比。uid 明细与修正后的 uid 标准回收 SQL 逐项一致；did 明细与「先算用户级指标再聚合到设备」的参照 SQL 21 个原子指标全部一致；回收行为放开到全端后与火山源表一致，只差你 12-02 指定的四处口径（续费只算自动扣费、积分只算成功任务、提交任务含厂商任务 ID、采纳按采纳日）。DS 12-02 已回复全部待确认事项，回收 SQL、工具、指标口径全部转为可试用，实验域完成。**

## 用到的表

| 表 | 真实表名 | 用来算什么 |
|---|---|---|
| AB 实验日志表 | `dwd_video_pollo_exp_log_dip` | 样本：谁、什么时间、分到哪组；按 `exp_id`、`p_date`、端取 |
| 订单明细（T-001） | `dwd_pollo_transaction_order_detail_view` | 支付UV、支付GMV（含截尾）、订单量；首订 / 积分包 / 续费按交易类型 `pay_type` 拆 |
| 付费墙日表（T-002） | `ads_pollo_transaction_paywall_user_daily_dip` | uid 实验的付费墙曝光、提交、访问（现成用户日标记） |
| 创作任务表（T-006） | `dwd_pollo_creation_task_dip` | 创作UV、创作 / 提交 / 成功任务数、作品数、积分、生成与排队耗时 |
| 用户采纳日表（T-012） | `dws_pollo_creation_user_adopt_daily_dip` | 采纳任务数（按采纳发生日，同当天采纳任务数卡） |
| 埋点事件表（T-007） | `ods_pollo_log_event_dip` | did 实验的访问、付费墙曝光 / 提交、登录（按设备，含未登录） |
| 设备关系表 | `dwd_pollo_user_device_relation_dip` | did 实验的用户—设备关联（与曝光日志里的 user_id 合并） |
| 用户画像表（T-009） | `ads_pollo_user_profile_dfp` | did 实验的注册（同注册用户数卡） |

## 回收流程

```text
回收明细 SQL（uid / did）→ 选分析口径（默认全周期）→ SRM 检验 → 假设检验（含 CUPED、BH 校正）→ 累积增量趋势图 → 报告
```

一次取数得到「实验单元 × 日」明细，后面全在这份明细上算。换口径重跑不用重新取数。工具 `experiment/tools/ab_recovery.py`，用法见 `experiment/README.md`。

## 所有指标共用的规则

| 规则 | 内容 |
|---|---|
| 指标定义 | 派生指标 = 原子指标 ÷ 原子指标，写在 `experiment/metrics.yaml`（可读版 `experiment/指标口径.md`）；分母是进组UV 时就是人均或渗透率（火山截图里的 DAU 就是进组UV） |
| 汇总到实验单元 | 原子指标在回收窗口内按单元汇总：0/1 标记取「是否发生过」，其余求和 |
| 默认分析口径 | 样本首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日；需求方明确指定才换 |
| 端 | 曝光、支付、付费墙、创作都限定在实验端（参数 `platforms`：Web 填 `'web'`，App 填 `'ios','android'`）：Web 实验看 Web、App 实验看 App（DS 12-02）；火山源表不分端 |
| 有效数据 | 订单 `is_valid_order = 1`、任务 `is_valid_task = 1`（只排除内部账号和内部 IP） |
| 时间 | 北京时间；分区与业务日期双约束；埋点表事件日 = 分区日 |
| 同名不同义 | 这里的付费墙曝光率、付费墙提交率分母是进组UV，与大盘指标卡（分母付费墙登录DAU、曝光用户）同名不同义，只在实验域内用 |

## 样本清洗

| 分流主键 | 一个实验单元 | 清洗规则 |
|---|---|---|
| uid | 一个登录用户 | 命中多个组的用户整户剔除，不进分母；首次命中日 = 最早曝光日 |
| did | 一台设备 | 设备命中多个组剔除；用户关联到的实验设备分属多个组时整户剔除（设备仍留在分母）；其余用户只归首次曝光最早的那台设备。支付、创作、注册先按「用户 × 日」汇总，再归到用户的归属设备；访问、付费墙、登录按埋点 did 直接算，含未登录 |

did 归一：Web 取前 32 位小写 hex（强制规则），App 取小写原值。`REGEXP_EXTRACT` 匹配不到时返回空串而不是 NULL，一律用 `NULLIF` 置空，否则所有非法 did 会被并成同一台「空设备」（旧 did 测算 SQL 有这个问题，`creation-default-reference-to-video-ab-test` 涉及 2,374 条曝光、172 个用户）。

付费墙曝光：Web 为 `sub_start` 加账单页 / 定价页浏览，App 为 `sub_start_expose`；提交两端都是 `sub_submit`，Web 另含账单页 `refresh_billing_click`。

## 分析口径

| 口径 | 行为日期条件 | 什么时候用 |
|---|---|---|
| 样本首次命中后全实验周期（默认） | 首次命中日 ≤ 行为日 ≤ 实验结束日（明细 `period = 'exp'`） | UI 改版、新功能，用户命中后行为持续受影响 |
| 样本首次命中后 N 天 | 首次命中日 ≤ 行为日 ≤ 首次命中日 + N − 1（命中日为第 1 天，DS 12-02 确认）；N = 1 即首次命中当天 | 领券 / 买券等有时效的策略；窗口没走完的单元剔除并报告人数 |
| 样本每次命中后当天 | 行为日 = 命中日，单元 = 单元 × 命中日 | 当日优惠、限时推荐等即时策略；同一用户多天的相关性未计入方差，区间偏窄 |

明细的 `period`：`pre` 是首次命中前 14 天（只作 CUPED 协变量），`exp` 是实验期，`post` 是实验结束后（只给 N 天口径和留存用）。

## SRM、假设检验、CUPED

| 环节 | 做法 |
|---|---|
| SRM | 所有实验都做，用你的 `SRMTest.py` 卡方检验，比较清洗后各组单元数与期望分流比例；p < 0.05 判为分流不均，报告结论段直接写「不下实验结论」 |
| 假设检验 | 原样调用你的 `experiment_analysis.py`：0/1 ÷ 进组UV 用比例 z 检验，数值 ÷ 进组UV 用 Welch t，分母是其他原子用 delta 方法（分子分母先汇总到同一实验单元） |
| 多重比较 | 全部指标 × 实验组一起做 BH 校正，只校正有效 p 值，无法检验的照实标出 |
| CUPED | 协变量 = 每个单元首次命中前 14 天的同一原子指标；θ = Cov(Y, X) ÷ Var(X)，在对照组与该实验组合并样本上估计；Y − θ(X − X̄) 再走 Welch t。报告并列原始与 CUPED 结果和方差缩减比例，结论优先看 CUPED。比率指标暂不做 |
| 点位留存 | 首次命中日 + N 天当天有行为记 1；这一天还没有数据的单元不进分母（标准 SQL 记 0，会低估） |

## 累积增量趋势图

每个点 = 截至当天已进组的单元、截至当天的行为，画实验组 − 对照组的绝对增量（率类为百分点），上下须为当天 95% 置信区间，有 CUPED 时画 CUPED 结果。实心点表示当天区间不含 0。每个指标最早的那个点样本太少、区间极宽，默认不画（你 12-02 的建议）。每个实验组单独一张图；逐日区间没做多重校正，只看趋势。

![submit_redirect 累积趋势](../experiment/examples/submit_redirect_trend_1_to_create.png)

## 速览

两次实跑：uid 用 `submit_redirect`（Web，2026-11-13 ~ 12-01，none 7,309 人 / to_create 7,377 人，SRM p = 0.575 通过）；did 用 `creation-default-reference-to-video-ab-test`（Web，2026-11-10 ~ 11-19 截取的一段，行为截至 12-01；control 179,087 台 / test_a 175,385 台）。did 这段是从实验中段截取的，设备的「首次命中」不是真实首次，SRM 未通过（p < 0.0001），数字只用来验证取数，不作实验结论。

| 指标 | 公式 | uid 实跑（submit_redirect：none / to_create） |
|---|---|---|
| 付费渗透率（火山 168816） | 支付UV ÷ 进组UV | 3.80% / 3.39% |
| 人均支付GMV（火山 168817） | 支付GMV ÷ 进组UV | 4.73 / 4.26 |
| 人均支付GMV（Capping）（火山 168818） | 支付GMV_95Capping ÷ 进组UV | 3.96 / 3.43 |
| 人均支付订单量（火山 168819） | 支付订单量 ÷ 进组UV | 0.0696 / 0.0606 |
| 积分包支付率（火山 168824） | 积分包支付UV ÷ 进组UV | 0.48% / 0.35% |
| 人均积分包支付GMV（火山 168825） | 积分包支付GMV ÷ 进组UV | 1.52 / 1.25 |
| 人均积分包支付订单量（火山 168826） | 积分包支付订单量 ÷ 进组UV | 0.0181 / 0.0153 |
| 续订率（火山 168827） | 续订UV ÷ 进组UV | 0.51% / 0.70% |
| 续费率（火山 168828） | 续费GMV ÷ 支付GMV | 7.61% / 11.27% |
| 人均续费GMV（火山 168829） | 续费GMV ÷ 进组UV | 0.3598 / 0.4797 |
| 人均续费订单量（火山 168830） | 续费订单量 ÷ 进组UV | 0.0051 / 0.0073 |
| 首订支付率（火山 168831） | 首订支付UV ÷ 进组UV | 1.86% / 1.82% |
| 人均首订支付GMV（火山 168832） | 首订支付GMV ÷ 进组UV | 0.8311 / 0.9560 |
| 人均首订支付订单量（火山 168833） | 首订支付订单量 ÷ 进组UV | 0.0186 / 0.0182 |
| 付费墙曝光率（火山 168885） | 付费墙曝光UV ÷ 进组UV | 81.20% / 82.54% |
| 付费墙提交率（火山 168886） | 付费墙提交UV ÷ 进组UV | 7.31% / 6.60% |
| 付费墙曝光提交率（火山 168887） | 付费墙提交UV ÷ 付费墙曝光UV | 9.00% / 8.00% |
| 付费墙提交支付率（火山 168888） | 支付UV ÷ 付费墙提交UV | 52.06% / 51.33% |
| 客单价（火山 168889） | 支付GMV ÷ 支付UV | 124.26 / 125.57 |
| 创作渗透率（火山 168884） | 创作UV ÷ 进组UV | 99.95% / 99.97% |
| 人均创作任务数（火山 168834） | 创作任务数 ÷ 进组UV | 12.45 / 9.70 |
| 人均提交任务数（火山 168835） | 提交任务数 ÷ 进组UV | 11.83 / 9.20 |
| 任务发起率（火山 168836） | 提交任务数 ÷ 创作任务数 | 95.05% / 94.87% |
| 人均创作成功任务数（火山 168837） | 创作成功任务数 ÷ 进组UV | 11.44 / 8.81 |
| 任务创作成功率（火山 168838） | 创作成功任务数 ÷ 创作任务数 | 91.89% / 90.80% |
| 人均创作作品数（火山 168839） | 成功输出作品数 ÷ 进组UV | 13.51 / 10.94 |
| 任务均生成耗时（火山 168840） | 任务生成总耗时 ÷ 创作成功任务数 | 53.08 / 54.42 |
| 人均任务生成耗时（火山 168841） | 任务生成总耗时 ÷ 进组UV | 607.35 / 479.24 |
| 任务均排队耗时（火山 168842） | 任务排队总耗时 ÷ 创作任务数 | 20.27 / 15.37 |
| 人均任务排队耗时（火山 168843） | 任务排队总耗时 ÷ 进组UV | 252.32 / 149.06 |
| 任务均积分消耗量（火山 168844） | 任务积分消耗量 ÷ 创作成功任务数 | 15.44 / 16.74 |
| 人均任务积分消耗量（火山 168845） | 任务积分消耗量 ÷ 进组UV | 176.66 / 147.43 |
| 人均采纳任务数（火山 168883） | 采纳任务数 ÷ 进组UV | 5.82 / 4.21 |
| 首次命中后第 1 天创作留存 | 首次命中后第 1 天有创作的单元 ÷ 进组UV | 8.89% / 7.73% |
| 首次命中后第 3 天创作留存 | 首次命中后第 3 天有创作的单元 ÷ 进组UV | 5.80% / 5.15% |
| 首次命中后第 7 天创作留存 | 首次命中后第 7 天有创作的单元 ÷ 进组UV | 5.49% / 5.55% |
| 首次命中后第 30 天创作留存 | 首次命中后第 30 天有创作的单元 ÷ 进组UV | 未到期 |
| 首次命中后第 1 天访问留存 | 首次命中后第 1 天有访问的单元 ÷ 进组UV | 17.91% / 16.39% |
| 首次命中后第 7 天访问留存 | 首次命中后第 7 天有访问的单元 ÷ 进组UV | 10.38% / 10.31% |
| 登录设备占比 | 登录设备UV（仅 did） ÷ 进组UV | 仅 did |
| 注册设备占比 | 注册设备UV（仅 did） ÷ 进组UV | 仅 did |


## 指标卡：付费

### 付费渗透率（火山 168816）

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，回收窗口内有过「支付UV」的比例 |
| 算法 | 支付UV ÷ 进组UV |
| 口径 | 分子 支付UV：当天支付GMV > 0（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 3.80% / to_create 3.39%，CUPED 增量 -0.23 pp，p（BH）0.738 |
| 实跑 did | control 1.26% / test_a 1.23%，CUPED 增量 -0.04 pp，p（BH）0.928 |

### 人均支付GMV（火山 168817）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的支付GMV |
| 算法 | 支付GMV ÷ 进组UV |
| 口径 | 分子 支付GMV：SUM(amount_received_usd)（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | USD |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 4.73 / to_create 4.26，CUPED 增量 -0.0170，p（BH）0.984 |
| 实跑 did | control 1.57 / test_a 1.55，CUPED 增量 -0.0546，p（BH）0.955 |

### 人均支付GMV（Capping）（火山 168818）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的支付GMV_95Capping |
| 算法 | 支付GMV_95Capping ÷ 进组UV |
| 口径 | 分子 支付GMV_95Capping：按天截尾：每天在当天付费单元里取 95 分位（线性插值），单元当天支付GMV 超过则取 95 分位，再按回收窗口累加（同火山）。uid 的分位在该端全部付费用户里算，did 在实验设备里算（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | USD |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 3.96 / to_create 3.43，CUPED 增量 +0.0155，p（BH）0.984 |
| 实跑 did | control 1.29 / test_a 1.29，CUPED 增量 -0.0281，p（BH）0.955 |

### 人均支付订单量（火山 168819）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的支付订单量 |
| 算法 | 支付订单量 ÷ 进组UV |
| 口径 | 分子 支付订单量：COUNT(DISTINCT payment_id)（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 个 |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 0.0696 / to_create 0.0606，CUPED 增量 +0.0022，p（BH）0.944 |
| 实跑 did | control 0.0204 / test_a 0.0198，CUPED 增量 -0.0008，p（BH）0.928 |

### 积分包支付率（火山 168824）

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，回收窗口内有过「积分包支付UV」的比例 |
| 算法 | 积分包支付UV ÷ 进组UV |
| 口径 | 分子 积分包支付UV：当天 pay_type = ADDON 的金额 > 0（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 0.48% / to_create 0.35%，CUPED 增量 -0.06 pp，p（BH）0.832 |
| 实跑 did | control 0.19% / test_a 0.17%，CUPED 增量 -0.02 pp，p（BH）0.928 |

### 人均积分包支付GMV（火山 168825）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的积分包支付GMV |
| 算法 | 积分包支付GMV ÷ 进组UV |
| 口径 | 分子 积分包支付GMV：pay_type = ADDON 的 SUM(amount_received_usd)（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | USD |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 1.52 / to_create 1.25，CUPED 增量 -0.3861，p（BH）0.738 |
| 实跑 did | control 0.5423 / test_a 0.4572，CUPED 增量 -0.0318，p（BH）0.955 |

### 人均积分包支付订单量（火山 168826）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的积分包支付订单量 |
| 算法 | 积分包支付订单量 ÷ 进组UV |
| 口径 | 分子 积分包支付订单量：pay_type = ADDON 的 COUNT(DISTINCT payment_id)（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 个 |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 0.0181 / to_create 0.0153，CUPED 增量 -0.0009，p（BH）0.944 |
| 实跑 did | control 0.0061 / test_a 0.0052，CUPED 增量 -0.0005，p（BH）0.928 |

### 续订率（火山 168827）

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，回收窗口内有过「续订UV」的比例 |
| 算法 | 续订UV ÷ 进组UV |
| 口径 | 分子 续订UV：当天 pay_type = RENEW 的金额 > 0。只算自动扣费（DS 2026-12-02），不含升级、重置周期、降级；火山实验表的续费是 sub_order_type = RENEWAL，范围更大（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 0.51% / to_create 0.70%，CUPED 增量 +0.20 pp，p（BH）0.326 |
| 实跑 did | control 0.27% / test_a 0.25%，CUPED 增量 -0.02 pp，p（BH）0.928 |

### 续费率（火山 168828）

| 项目 | 内容 |
|---|---|
| 含义 | 回收窗口内续费GMV与支付GMV之比，两组各自先汇总再相除 |
| 算法 | 续费GMV ÷ 支付GMV |
| 口径 | 分子 续费GMV：pay_type = RENEW 的 SUM(amount_received_usd)（T-001）；分母 支付GMV：SUM(amount_received_usd) |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | delta 方法（分子分母先汇总到同一实验单元）；暂不做 CUPED |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 7.61% / to_create 11.27%，增量 +3.66 pp，p（BH）0.568 |
| 实跑 did | control 15.62% / test_a 14.68%，增量 -0.94 pp，p（BH）0.975 |

### 人均续费GMV（火山 168829）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的续费GMV |
| 算法 | 续费GMV ÷ 进组UV |
| 口径 | 分子 续费GMV：pay_type = RENEW 的 SUM(amount_received_usd)（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | USD |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 0.3598 / to_create 0.4797，CUPED 增量 +0.1196，p（BH）0.738 |
| 实跑 did | control 0.2447 / test_a 0.2275，CUPED 增量 -0.0173，p（BH）0.955 |

### 人均续费订单量（火山 168830）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的续费订单量 |
| 算法 | 续费订单量 ÷ 进组UV |
| 口径 | 分子 续费订单量：pay_type = RENEW 的 COUNT(DISTINCT payment_id)（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 个 |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 0.0051 / to_create 0.0073，CUPED 增量 +0.0023，p（BH）0.326 |
| 实跑 did | control 0.0028 / test_a 0.0026，CUPED 增量 -0.0001，p（BH）0.928 |

### 首订支付率（火山 168831）

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，回收窗口内有过「首订支付UV」的比例 |
| 算法 | 首订支付UV ÷ 进组UV |
| 口径 | 分子 首订支付UV：当天 pay_type = NEW_SUB 的金额 > 0（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 1.86% / to_create 1.82%，CUPED 增量 -0.04 pp，p（BH）0.944 |
| 实跑 did | control 0.44% / test_a 0.44%，CUPED 增量 -0.00 pp，p（BH）0.960 |

### 人均首订支付GMV（火山 168832）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的首订支付GMV |
| 算法 | 首订支付GMV ÷ 进组UV |
| 口径 | 分子 首订支付GMV：pay_type = NEW_SUB 的 SUM(amount_received_usd)（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | USD |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 0.8311 / to_create 0.9560，CUPED 增量 +0.1253，p（BH）0.842 |
| 实跑 did | control 0.2187 / test_a 0.2163，CUPED 增量 -0.0024，p（BH）0.981 |

### 人均首订支付订单量（火山 168833）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的首订支付订单量 |
| 算法 | 首订支付订单量 ÷ 进组UV |
| 口径 | 分子 首订支付订单量：pay_type = NEW_SUB 的 COUNT(DISTINCT payment_id)（T-001）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 个 |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 0.0186 / to_create 0.0182，CUPED 增量 -0.0004，p（BH）0.944 |
| 实跑 did | control 0.0044 / test_a 0.0044，CUPED 增量 -0.0000，p（BH）0.960 |


## 指标卡：付费墙漏斗

### 付费墙曝光率（火山 168885）

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，回收窗口内有过「付费墙曝光UV」的比例 |
| 算法 | 付费墙曝光UV ÷ 进组UV |
| 口径 | 分子 付费墙曝光UV：uid：T-002 is_paywall_expose；did：Web 为 sub_start 或账单页 / 定价页 page_view，App 为 sub_start_expose（T-002 / T-007）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 81.20% / to_create 82.54%，CUPED 增量 +1.27 pp，p（BH）0.326 |
| 实跑 did | control 43.89% / test_a 43.85%，CUPED 增量 -0.06 pp，p（BH）0.955 |

### 付费墙提交率（火山 168886）

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，回收窗口内有过「付费墙提交UV」的比例 |
| 算法 | 付费墙提交UV ÷ 进组UV |
| 口径 | 分子 付费墙提交UV：uid：T-002 is_paywall_submit；did：sub_submit，Web 另含 refresh_billing_click（T-002 / T-007）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 7.31% / to_create 6.60%，CUPED 增量 -0.51 pp，p（BH）0.528 |
| 实跑 did | control 3.67% / test_a 3.74%，CUPED 增量 +0.04 pp，p（BH）0.955 |

### 付费墙曝光提交率（火山 168887）

| 项目 | 内容 |
|---|---|
| 含义 | 回收窗口内付费墙提交UV与付费墙曝光UV之比，两组各自先汇总再相除 |
| 算法 | 付费墙提交UV ÷ 付费墙曝光UV |
| 口径 | 分子 付费墙提交UV：uid：T-002 is_paywall_submit；did：sub_submit，Web 另含 refresh_billing_click（T-002 / T-007）；分母 付费墙曝光UV：uid：T-002 is_paywall_expose；did：Web 为 sub_start 或账单页 / 定价页 page_view，App 为 sub_start_expose |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | delta 方法（分子分母先汇总到同一实验单元）；暂不做 CUPED |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 9.00% / to_create 8.00%，增量 -1.00 pp，p（BH）0.235 |
| 实跑 did | control 8.35% / test_a 8.52%，增量 +0.16 pp，p（BH）0.975 |

### 付费墙提交支付率（火山 168888）

| 项目 | 内容 |
|---|---|
| 含义 | 回收窗口内支付UV与付费墙提交UV之比，两组各自先汇总再相除。支付UV 含不经付费墙直接支付和自动续费的人，比率可能超过 100% |
| 算法 | 支付UV ÷ 付费墙提交UV |
| 口径 | 分子 支付UV：当天支付GMV > 0（T-001）；分母 付费墙提交UV：uid：T-002 is_paywall_submit；did：sub_submit，Web 另含 refresh_billing_click |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | delta 方法（分子分母先汇总到同一实验单元）；暂不做 CUPED |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 52.06% / to_create 51.33%，增量 -0.73 pp，p（BH）0.914 |
| 实跑 did | control 34.26% / test_a 32.82%，增量 -1.44 pp，p（BH）0.975 |

### 客单价（火山 168889）

| 项目 | 内容 |
|---|---|
| 含义 | 回收窗口内支付GMV与支付UV之比，两组各自先汇总再相除 |
| 算法 | 支付GMV ÷ 支付UV |
| 口径 | 分子 支付GMV：SUM(amount_received_usd)（T-001）；分母 支付UV：当天支付GMV > 0 |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | USD |
| 检验 | delta 方法（分子分母先汇总到同一实验单元）；暂不做 CUPED |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 124.26 / to_create 125.57，增量 +1.32，p（BH）0.957 |
| 实跑 did | control 124.69 / test_a 126.44，增量 +1.75，p（BH）0.975 |


## 指标卡：创作

### 创作渗透率（火山 168884）

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，回收窗口内有过「创作UV」的比例 |
| 算法 | 创作UV ÷ 进组UV |
| 口径 | 分子 创作UV：当天创作任务数 > 0（T-006）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 99.95% / to_create 99.97%，CUPED 增量 +0.03 pp，p（BH）0.738 |
| 实跑 did | control 23.47% / test_a 22.39%，CUPED 增量 -1.06 pp，p（BH）0.000 |

### 人均创作任务数（火山 168834）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的创作任务数 |
| 算法 | 创作任务数 ÷ 进组UV |
| 口径 | 分子 创作任务数：COUNT(DISTINCT record_id)（T-006）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 个 |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 12.45 / to_create 9.70，CUPED 增量 -1.41，p（BH）0.326 |
| 实跑 did | control 4.12 / test_a 4.08，CUPED 增量 -0.0953，p（BH）0.928 |

### 人均提交任务数（火山 168835）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的提交任务数 |
| 算法 | 提交任务数 ÷ 进组UV |
| 口径 | 分子 提交任务数：COUNT(DISTINCT CASE WHEN submit_time IS NOT NULL OR provider_task_id IS NOT NULL THEN record_id END)（DS 2026-12-02；火山实验表只看 submit_time）（T-006）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 个 |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 11.83 / to_create 9.20，CUPED 增量 -1.38，p（BH）0.326 |
| 实跑 did | control 3.93 / test_a 3.90，CUPED 增量 -0.0796，p（BH）0.928 |

### 任务发起率（火山 168836）

| 项目 | 内容 |
|---|---|
| 含义 | 回收窗口内提交任务数与创作任务数之比，两组各自先汇总再相除 |
| 算法 | 提交任务数 ÷ 创作任务数 |
| 口径 | 分子 提交任务数：COUNT(DISTINCT CASE WHEN submit_time IS NOT NULL OR provider_task_id IS NOT NULL THEN record_id END)（DS 2026-12-02；火山实验表只看 submit_time）（T-006）；分母 创作任务数：COUNT(DISTINCT record_id) |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | delta 方法（分子分母先汇总到同一实验单元）；暂不做 CUPED |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 95.05% / to_create 94.87%，增量 -0.18 pp，p（BH）0.914 |
| 实跑 did | control 95.46% / test_a 95.68%，增量 +0.22 pp，p（BH）0.975 |

### 人均创作成功任务数（火山 168837）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的创作成功任务数 |
| 算法 | 创作成功任务数 ÷ 进组UV |
| 口径 | 分子 创作成功任务数：COUNT(DISTINCT CASE WHEN is_success_by_output = 1 THEN record_id END)（T-006）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 个 |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 11.44 / to_create 8.81，CUPED 增量 -1.50，p（BH）0.326 |
| 实跑 did | control 3.78 / test_a 3.76，CUPED 增量 -0.0800，p（BH）0.928 |

### 任务创作成功率（火山 168838）

| 项目 | 内容 |
|---|---|
| 含义 | 回收窗口内创作成功任务数与创作任务数之比，两组各自先汇总再相除 |
| 算法 | 创作成功任务数 ÷ 创作任务数 |
| 口径 | 分子 创作成功任务数：COUNT(DISTINCT CASE WHEN is_success_by_output = 1 THEN record_id END)（T-006）；分母 创作任务数：COUNT(DISTINCT record_id) |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | delta 方法（分子分母先汇总到同一实验单元）；暂不做 CUPED |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 91.89% / to_create 90.80%，增量 -1.10 pp，p（BH）0.617 |
| 实跑 did | control 91.81% / test_a 92.11%，增量 +0.31 pp，p（BH）0.975 |

### 人均创作作品数（火山 168839）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的成功输出作品数 |
| 算法 | 成功输出作品数 ÷ 进组UV |
| 口径 | 分子 成功输出作品数：SUM(success_output_cnt)（T-006）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 个 |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 13.51 / to_create 10.94，CUPED 增量 -1.88，p（BH）0.326 |
| 实跑 did | control 5.08 / test_a 5.09，CUPED 增量 -0.0346，p（BH）0.960 |

### 任务均生成耗时（火山 168840）

| 项目 | 内容 |
|---|---|
| 含义 | 回收窗口内任务生成总耗时与创作成功任务数之比，两组各自先汇总再相除 |
| 算法 | 任务生成总耗时 ÷ 创作成功任务数 |
| 口径 | 分子 任务生成总耗时：SUM(gen_duration_sec)，单任务为空不计（秒）（T-006）；分母 创作成功任务数：COUNT(DISTINCT CASE WHEN is_success_by_output = 1 THEN record_id END) |
| 时间 | 首次命中日 + N 天当天（与回收窗口无关，只看数据是否已到） |
| 单位 | 秒 / 任务 |
| 检验 | delta 方法（分子分母先汇总到同一实验单元）；暂不做 CUPED |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 53.08 / to_create 54.42，增量 +1.33，p（BH）0.914 |
| 实跑 did | control 62.83 / test_a 63.54，增量 +0.7115，p（BH）0.975 |

### 人均任务生成耗时（火山 168841）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的任务生成总耗时 |
| 算法 | 任务生成总耗时 ÷ 进组UV |
| 口径 | 分子 任务生成总耗时：SUM(gen_duration_sec)，单任务为空不计（秒）（T-006）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 首次命中日 + N 天当天（与回收窗口无关，只看数据是否已到） |
| 单位 | 秒 |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 607.35 / to_create 479.24，CUPED 增量 -63.11，p（BH）0.528 |
| 实跑 did | control 237.43 / test_a 238.78，CUPED 增量 -4.62，p（BH）0.955 |

### 任务均排队耗时（火山 168842）

| 项目 | 内容 |
|---|---|
| 含义 | 回收窗口内任务排队总耗时与创作任务数之比，两组各自先汇总再相除 |
| 算法 | 任务排队总耗时 ÷ 创作任务数 |
| 口径 | 分子 任务排队总耗时：SUM(queue_wait_sec)，单任务为空不计（秒）（T-006）；分母 创作任务数：COUNT(DISTINCT record_id) |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 秒 / 任务 |
| 检验 | delta 方法（分子分母先汇总到同一实验单元）；暂不做 CUPED |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 20.27 / to_create 15.37，增量 -4.90，p（BH）0.621 |
| 实跑 did | control 28.46 / test_a 28.08，增量 -0.3805，p（BH）0.975 |

### 人均任务排队耗时（火山 168843）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的任务排队总耗时 |
| 算法 | 任务排队总耗时 ÷ 进组UV |
| 口径 | 分子 任务排队总耗时：SUM(queue_wait_sec)，单任务为空不计（秒）（T-006）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 秒 |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 252.32 / to_create 149.06，CUPED 增量 +1.14，p（BH）0.984 |
| 实跑 did | control 117.17 / test_a 114.58，CUPED 增量 +3.21，p（BH）0.955 |

### 任务均积分消耗量（火山 168844）

| 项目 | 内容 |
|---|---|
| 含义 | 回收窗口内任务积分消耗量与创作成功任务数之比，两组各自先汇总再相除 |
| 算法 | 任务积分消耗量 ÷ 创作成功任务数 |
| 口径 | 分子 任务积分消耗量：SUM(CASE WHEN is_success_by_output = 1 THEN credit_consume END)：只算成功任务（DS 2026-12-02，同 M-CRE-007 临时口径；火山实验表为全部有效任务）（T-006）；分母 创作成功任务数：COUNT(DISTINCT CASE WHEN is_success_by_output = 1 THEN record_id END) |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 个 |
| 检验 | delta 方法（分子分母先汇总到同一实验单元）；暂不做 CUPED |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 15.44 / to_create 16.74，增量 +1.30，p（BH）0.885 |
| 实跑 did | control 16.77 / test_a 16.99，增量 +0.2180，p（BH）0.975 |

### 人均任务积分消耗量（火山 168845）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的任务积分消耗量 |
| 算法 | 任务积分消耗量 ÷ 进组UV |
| 口径 | 分子 任务积分消耗量：SUM(CASE WHEN is_success_by_output = 1 THEN credit_consume END)：只算成功任务（DS 2026-12-02，同 M-CRE-007 临时口径；火山实验表为全部有效任务）（T-006）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 个 |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 176.66 / to_create 147.43，CUPED 增量 -7.04，p（BH）0.944 |
| 实跑 did | control 63.39 / test_a 63.86，CUPED 增量 -2.31，p（BH）0.928 |

### 人均采纳任务数（火山 168883）

| 项目 | 内容 |
|---|---|
| 含义 | 平均每个进组单元在回收窗口内的采纳任务数 |
| 算法 | 采纳任务数 ÷ 进组UV |
| 口径 | 分子 采纳任务数：采纳日口径（DS 2026-12-02，同当天采纳任务数卡）：SUM(adopt_date_task_cnt)，按采纳发生日落进回收窗口，不限任务创建日；有效任务 is_valid_task = 1，端按任务所属端。跨日相加是「任务·天」，同一任务在不同日被采纳各算一次。火山实验表 adopt_task_cnt 是按创建日的 3 日采纳，口径不同（T-012 dws_pollo_creation_user_adopt_daily_dip）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | 个 |
| 检验 | Welch t 检验；CUPED 协变量为首次命中前 14 天同一原子指标 |
| 状态 | 可试用（火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 5.82 / to_create 4.21，CUPED 增量 -1.21，p（BH）0.326 |
| 实跑 did | control 1.76 / test_a 1.75，CUPED 增量 -0.0645，p（BH）0.928 |


## 指标卡：留存

### 首次命中后第 1 天创作留存

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，首次命中后第 1 天当天又有创作的比例；只算这一天已有数据的单元 |
| 算法 | 首次命中后第 1 天有创作的单元 ÷ 进组UV |
| 口径 | 分子 首次命中后第 1 天有创作的单元，「首次命中日 + N 天」当天有创作 / 访问记 1；这一天还没有数据的单元不进分母；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 首次命中日 + N 天当天（与回收窗口无关，只看数据是否已到） |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记（留存用实验前是否创作 / 访问） |
| 状态 | 可试用（补充指标，不在火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 8.89% / to_create 7.73%，CUPED 增量 -1.10 pp，p（BH）0.154 |
| 实跑 did | control 3.09% / test_a 3.03%，CUPED 增量 -0.06 pp，p（BH）0.928 |

### 首次命中后第 3 天创作留存

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，首次命中后第 3 天当天又有创作的比例；只算这一天已有数据的单元 |
| 算法 | 首次命中后第 3 天有创作的单元 ÷ 进组UV |
| 口径 | 分子 首次命中后第 3 天有创作的单元，「首次命中日 + N 天」当天有创作 / 访问记 1；这一天还没有数据的单元不进分母；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 首次命中日 + N 天当天（与回收窗口无关，只看数据是否已到） |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记（留存用实验前是否创作 / 访问） |
| 状态 | 可试用（补充指标，不在火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 5.80% / to_create 5.15%，CUPED 增量 -0.59 pp，p（BH）0.326 |
| 实跑 did | control 2.33% / test_a 2.30%，CUPED 增量 -0.02 pp，p（BH）0.955 |

### 首次命中后第 7 天创作留存

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，首次命中后第 7 天当天又有创作的比例；只算这一天已有数据的单元 |
| 算法 | 首次命中后第 7 天有创作的单元 ÷ 进组UV |
| 口径 | 分子 首次命中后第 7 天有创作的单元，「首次命中日 + N 天」当天有创作 / 访问记 1；这一天还没有数据的单元不进分母；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 首次命中日 + N 天当天（与回收窗口无关，只看数据是否已到） |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记（留存用实验前是否创作 / 访问） |
| 状态 | 可试用（补充指标，不在火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 5.49% / to_create 5.55%，CUPED 增量 +0.10 pp，p（BH）0.944 |
| 实跑 did | control 2.22% / test_a 2.12%，CUPED 增量 -0.09 pp，p（BH）0.563 |

### 首次命中后第 30 天创作留存

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，首次命中后第 30 天当天又有创作的比例；只算这一天已有数据的单元 |
| 算法 | 首次命中后第 30 天有创作的单元 ÷ 进组UV |
| 口径 | 分子 首次命中后第 30 天有创作的单元，「首次命中日 + N 天」当天有创作 / 访问记 1；这一天还没有数据的单元不进分母；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 首次命中日 + N 天当天（与回收窗口无关，只看数据是否已到） |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记（留存用实验前是否创作 / 访问） |
| 状态 | 可试用（补充指标，不在火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | —（行为数据截止日前还没有单元到期） |
| 实跑 did | —（行为数据截止日前还没有单元到期） |

### 首次命中后第 1 天访问留存

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，首次命中后第 1 天当天又有访问的比例；只算这一天已有数据的单元 |
| 算法 | 首次命中后第 1 天有访问的单元 ÷ 进组UV |
| 口径 | 分子 首次命中后第 1 天有访问的单元，「首次命中日 + N 天」当天有创作 / 访问记 1；这一天还没有数据的单元不进分母；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 首次命中日 + N 天当天（与回收窗口无关，只看数据是否已到） |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记（留存用实验前是否创作 / 访问） |
| 状态 | 可试用（补充指标，不在火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 17.91% / to_create 16.39%，CUPED 增量 -1.64 pp，p（BH）0.144 |
| 实跑 did | control 9.34% / test_a 9.40%，CUPED 增量 +0.00 pp，p（BH）0.981 |

### 首次命中后第 7 天访问留存

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，首次命中后第 7 天当天又有访问的比例；只算这一天已有数据的单元 |
| 算法 | 首次命中后第 7 天有访问的单元 ÷ 进组UV |
| 口径 | 分子 首次命中后第 7 天有访问的单元，「首次命中日 + N 天」当天有创作 / 访问记 1；这一天还没有数据的单元不进分母；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 首次命中日 + N 天当天（与回收窗口无关，只看数据是否已到） |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记（留存用实验前是否创作 / 访问） |
| 状态 | 可试用（补充指标，不在火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | none 10.38% / to_create 10.31%，CUPED 增量 -0.29 pp，p（BH）0.842 |
| 实跑 did | control 4.61% / test_a 4.52%，CUPED 增量 -0.13 pp，p（BH）0.563 |


## 指标卡：设备（仅 did）

### 登录设备占比

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，回收窗口内有过「登录设备UV（仅 did）」的比例 |
| 算法 | 登录设备UV（仅 did） ÷ 进组UV |
| 口径 | 分子 登录设备UV（仅 did）：设备当天有带 uid 的埋点（T-007）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记 |
| 状态 | 可试用（补充指标，不在火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | —（did 专用指标） |
| 实跑 did | control 60.45% / test_a 60.46%，CUPED 增量 +0.01 pp，p（BH）0.981 |

### 注册设备占比

| 项目 | 内容 |
|---|---|
| 含义 | 进组单元中，回收窗口内有过「注册设备UV（仅 did）」的比例 |
| 算法 | 注册设备UV（仅 did） ÷ 进组UV |
| 口径 | 分子 注册设备UV（仅 did）：归属该设备的用户当天注册（画像表注册日，排除内部用户，同 M-USR-001）（T-009）；分母进组UV：清洗后的实验单元数（火山截图里的 DAU） |
| 时间 | 默认首次命中后全实验周期：首次命中日 ≤ 行为日 ≤ 实验结束日（明细 period = 'exp'），北京时间 |
| 单位 | %（差值为百分点） |
| 检验 | 比例 z 检验；CUPED 协变量为首次命中前 14 天同一标记 |
| 状态 | 可试用（补充指标，不在火山指标组，DS 2026-12-02 确认） |
| 实跑 uid | —（did 专用指标） |
| 实跑 did | control 33.84% / test_a 33.84%，CUPED 增量 +0.03 pp，p（BH）0.960 |


## 原子指标与取数 SQL

原子指标的完整定义在 `experiment/指标口径.md`。下面是明细 SQL 里对应的片段（uid 版；did 版相同的计算先按用户 × 日算，再归到设备）。

```sql
-- 支付（订单明细，按付款日）：支付GMV 含 API、含税和服务费、不扣退款；续订 / 续费只算自动扣费 RENEW
pay_day AS (
    SELECT CAST(user_id AS STRING) AS user_id,
           pay_date AS stat_date,
           SUM(amount_received_usd) AS gmv_usd,
           COUNT(DISTINCT payment_id) AS pay_order_cnt,
           SUM(CASE WHEN UPPER(pay_type) = 'NEW_SUB' THEN amount_received_usd END) AS newsub_gmv_usd,
           COUNT(DISTINCT CASE WHEN UPPER(pay_type) = 'NEW_SUB' THEN payment_id END) AS newsub_order_cnt,
           SUM(CASE WHEN UPPER(pay_type) = 'ADDON' THEN amount_received_usd END) AS addon_gmv_usd,
           COUNT(DISTINCT CASE WHEN UPPER(pay_type) = 'ADDON' THEN payment_id END) AS addon_order_cnt,
           SUM(CASE WHEN UPPER(pay_type) = 'RENEW' THEN amount_received_usd END) AS renew_gmv_usd,
           COUNT(DISTINCT CASE WHEN UPPER(pay_type) = 'RENEW' THEN payment_id END) AS renew_order_cnt
    FROM mc_prd.dwd_pollo_transaction_order_detail_view
    WHERE p_date BETWEEN <首次命中前 14 天> AND '${metric_end_date}'
      AND TO_CHAR(pay_date, 'yyyymmdd') BETWEEN <首次命中前 14 天> AND '${metric_end_date}'
      AND is_valid_order = 1
      AND LOWER(pay_platform) IN (${platforms})
    GROUP BY CAST(user_id AS STRING), pay_date
),
-- 支付GMV 截尾：每天在当天付费单元里取 95 分位（线性插值，同火山实验表），当天金额超过就截到 95 分位
pay_p95 AS (
    SELECT stat_date,
           MAX(CASE WHEN rn = FLOOR(pos) THEN gmv_usd END)
           + (pos - FLOOR(pos)) * (MAX(CASE WHEN rn = CEIL(pos) THEN gmv_usd END) - MAX(CASE WHEN rn = FLOOR(pos) THEN gmv_usd END)) AS p95
    FROM (
        SELECT stat_date, gmv_usd,
               ROW_NUMBER() OVER (PARTITION BY stat_date ORDER BY gmv_usd) AS rn,
               1 + 0.95 * (COUNT(1) OVER (PARTITION BY stat_date) - 1) AS pos
        FROM pay_day
        WHERE gmv_usd > 0
    ) t
    GROUP BY stat_date, pos
),
-- 付费墙与访问（付费墙日表现成标记）
paywall_day AS (
    SELECT CAST(user_id AS STRING) AS user_id, stat_date,
           MAX(is_active) AS is_visit,
           MAX(is_paywall_expose) AS is_paywall_expose,
           MAX(is_paywall_submit) AS is_paywall_submit
    FROM mc_prd.ads_pollo_transaction_paywall_user_daily_dip
    WHERE p_date BETWEEN <首次命中前 14 天> AND '${metric_end_date}'
      AND p_date = TO_CHAR(stat_date, 'yyyymmdd')
      AND LOWER(platform_type) IN (${platforms})
    GROUP BY CAST(user_id AS STRING), stat_date
),
-- 创作（按任务创建日）：提交任务 = 提交时间或厂商任务 ID 非空；积分只算成功任务
creation_day AS (
    SELECT CAST(user_id AS STRING) AS user_id,
           CAST(created_time AS DATE) AS stat_date,
           COUNT(DISTINCT record_id) AS creation_task_cnt,
           COUNT(DISTINCT CASE WHEN submit_time IS NOT NULL OR provider_task_id IS NOT NULL THEN record_id END) AS submit_task_cnt,
           COUNT(DISTINCT CASE WHEN is_success_by_output = 1 THEN record_id END) AS success_task_cnt,
           SUM(success_output_cnt) AS success_output_cnt,
           SUM(CASE WHEN is_success_by_output = 1 THEN credit_consume END) AS credit_consume,
           SUM(gen_duration_sec) AS gen_duration_sec,
           SUM(queue_wait_sec) AS queue_wait_sec
    FROM mc_prd.dwd_pollo_creation_task_dip
    WHERE p_date BETWEEN <首次命中前 14 天> AND '${metric_end_date}'
      AND TO_CHAR(created_time, 'yyyymmdd') BETWEEN <首次命中前 14 天> AND '${metric_end_date}'
      AND is_valid_task = 1
      AND LOWER(platform_type) IN (${platforms})
    GROUP BY CAST(user_id AS STRING), CAST(created_time AS DATE)
),
-- 采纳（用户采纳日表，按采纳发生日）：当天至少一次下载 / 分享 / 复用的有效任务数，不限任务创建日；跨日相加是「任务·天」
adopt_day AS (
    SELECT CAST(user_id AS STRING) AS user_id, stat_date,
           SUM(adopt_date_task_cnt) AS adopted_task_cnt
    FROM mc_prd.dws_pollo_creation_user_adopt_daily_dip
    WHERE p_date BETWEEN <首次命中前 14 天> AND '${metric_end_date}'
      AND p_date = TO_CHAR(stat_date, 'yyyymmdd')
      AND is_valid_task = 1
      AND LOWER(platform_type) IN (${platforms})
    GROUP BY CAST(user_id AS STRING), stat_date
)
-- 默认口径（全周期）把明细里 period = 'exp' 的行按单元汇总：is_ 开头取 MAX，其余求和
```

完整 SQL：`experiment/sql/uid_实验回收明细.sql`、`experiment/sql/did_实验回收明细.sql`。

## 实跑核对

| 核对 | 结果 |
|---|---|
| uid 明细 vs 你给的 uid 标准回收 SQL（修正后） | `default_resolution`、`submit_redirect` 两个实验：进组用户、支付UV、GMV、首订 / 积分包 / 续费、创作 / 成功任务数、D1 留存人数全部一致；付费墙曝光差 0.03%（付费墙日表与埋点自算的加工差异）；积分差异是口径（只算成功任务） |
| did 明细 vs 「先用户级再设备级」参照 SQL | 21 个原子指标 × 2 组全部一致，例如 control 179,087 台、支付设备 2,250、GMV 280,545.98；采纳改为采纳日口径后再对一次，control 314,755 / test_a 306,793 一致 |
| 采纳日口径（uid） | `submit_redirect` 明细 none 42,508 / to_create 31,040，与直接从用户采纳日表按「首次命中日 ≤ 采纳日 ≤ 结束日」取的一致（3 日口径时为 39,763 / 28,836，差异来自实验期内对首次命中前创建任务的采纳） |
| 回收原子指标 vs 火山源表（`ads_pollo_platform_experiment_user_daily_dip`） | 行为放开到全端后，付费墙、支付UV、GMV、**GMV 截尾**、订单、首订、积分包、排队耗时完全一致；任务数差 0.01%；提交任务数 +0.16%、积分 −11% ~ −14%、续费 GMV 只有火山的 19% ~ 25%、采纳任务数按采纳日（火山按创建日 3 日采纳），都是你指定的口径差异 |
| App 端 did | `app-subscription-benefit-order-ab-test`：每组约 10.3 万台设备，付费墙曝光改用 `sub_start_expose` 后正常（此前按 Web 事件为 0） |

## 发现并已修正的问题

| 问题 | 影响 | 处理 |
|---|---|---|
| uid 标准 SQL 支付日期把 DATE 和 `'yyyymmdd'` 字符串比较 | 生产上支付指标全为 0 | 明细 SQL 用 `TO_CHAR(pay_date, 'yyyymmdd')` |
| uid 标准 SQL `submit_task_cnt` 写成了重复的 `creation_task_cnt` 别名 | 提交任务数取不到 | 已修正 |
| uid 标准 SQL 曝光不限端 | Web 实验混入 App 曝光用户（`default_resolution` 每组约 40 人） | 曝光按实验端过滤 |
| 留存窗口没走完记 0 | 实验后期进组用户的留存被低估 | 未到期不进分母 |
| did 的 `REGEXP_EXTRACT` 空串 | 非法 did 并成一台设备 | `NULLIF` 置空 |

## 已确认（DS 2026-12-02）

| 问题 | 结论 |
|---|---|
| 默认分析口径 | 样本首次命中后全实验周期，需求方明确指定才换 |
| 首次命中后 N 天 | 命中日算第 1 天，共 N 天（《实验分析口径》伪代码 `date_add(min_ymd, N)` 多算 1 天，以本库为准） |
| App 付费墙曝光 | `event_id = 'sub_start_expose'` |
| 回收指标 | 对齐火山 AB 指标组，原子 ÷ 原子，DAU 即进组UV |
| 续订 / 续费 | 只算自动扣费（pay_type = RENEW） |
| 任务积分消耗 | 只算成功任务 |
| 提交任务 | 提交时间或厂商任务 ID 非空 |
| 采纳任务数 | 采纳日口径：从用户采纳日表按采纳发生日取当天采纳任务数，不用创建日 3 日口径 |
| 支付GMV 截尾 | 按天在当天付费单元里取 95 分位截尾再累加（同火山） |
| 趋势图 | 去掉每个指标最早的那个点 |
| did 取数顺序 | 先用户级再设备级；SQL 改为显式两步，并与参照写法逐项对数 |

## 已确认（DS 2026-12-02 回复本总览）

| 问题 | 结论 |
|---|---|
| 回收行为的端 | Web 实验看 Web、App 实验看 App，分端做实验、分端看数；火山源表不分端，只在对火山数时临时放开 |
| did 的 GMV 截尾分位 | 保持在当天付费设备里取 95 分位 |
| 比率指标的 CUPED | 先不做，只给原始结果 |
| 旧 did 测算 SQL | 下线，移到 `experiment/archive/` 只作历史对照 |
| 回收明细 SQL、工具、指标口径 | 全部转为可试用，实验域完成 |

## 附：分析工具输出格式

维度下钻、LMDI 链路拆解、两因子 Shapley 的表格格式写在 `L3_analysis_patterns.md`「输出格式」，计算脚本 `scripts/decompose.py`，用你的三张样图回测：维度下钻、Shapley 逐行复现（Shapley 结构项 = 占比变化 × (该组平均率 − 整体平均率)，各行合计等于整体率变化）；样图 LMDI 的因子贡献合计比 GMV 变化少 $364，说明那条乘法链还原不了目标，脚本遇到这种情况会拒绝出表。待你一并审。
