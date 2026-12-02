# PolloAI-DataSkill 交接文档：Codex → Claude Code

> **2026-12-01 更新**：本文件是 Codex 交接时的状态，很多内容已过时。最新进度、DS 决定和待办见 [HANDOFF_SESSION_20261201.md](HANDOFF_SESSION_20261201.md)。

交接日期：2026-12-01（Asia/Shanghai）
仓库：[rayhezack/PolloAI-DataSkill](https://github.com/rayhezack/PolloAI-DataSkill)
本地工作目录：`/Users/ray/Desktop/Pollo Claude Projects/数据基建/26Q4/A:B实验平台/semantic`（2026-12-01 由 Codex 目录迁入；原目录不再编辑）
当前远端分支：`origin/main`
交接基线提交：`e40702d Add linked step-by-step knowledge base review navigation`

---

## 1. 交接目标

这不是重新建设一个知识库，而是继续完成 Pollo AI 结构化取数知识库的**整体总审、黄金题评审和问数 Skill 实测**。

用户最新要求已经改变了执行顺序：

> 先让用户审查完整知识库的构造和内容，再进入题目解决，最后测试 Skill 是否能准确答题。

因此，Claude Code 接手后必须先完成 Section 15 总体结构审查，不得直接运行黄金题或宣布准确率。

---

## 2. 接手前必须做的检查

在仓库根目录执行：

```bash
cd "/Users/ray/Desktop/Pollo Claude Projects/数据基建/26Q4/A:B实验平台/semantic"

git status --short
git log --oneline -8
git remote -v
python3 scripts/lint.py
python3 scripts/check_golden.py --report L5_evals/reports/R2_draft_check.json
```

当前预期校验结果：

```
tables=12 dimensions=14 metrics=90 traps=41 golden_cases=38 errors=0 warnings=0
```

黄金题结构报告应包含：

- `suite_status: draft`
- `cases: 38`
- `agent_evaluation_run: false`
- `passed: true`

这只能证明结构、引用和保存证据通过，不能证明问数 Skill 答题正确。

### 当前未提交修改

当前工作树有一处用户修改：

```
review/Section01_口径维护与冲突裁决.md
```

修改内容是删除一条旧的“数仓负责人还需要确认”的提示语。接手时：

- 不要执行 `git reset --hard`；
- 不要回滚这项修改；
- 先查看 `git diff -- review/Section01_口径维护与冲突裁决.md`；
- 除非用户明确要求，否则不要把这项修改解释成新的业务口径。

交接文档本身会单独提交；用户这项未提交修改应继续保留，后续由用户决定是否提交。

---

## 3. 当前知识库结构

| 层级 | 入口 | 责任 |
|---|---|---|
| 使用入口 | [README.md](README.md)、[AGENTS.md](AGENTS.md)、[CONTRIBUTING.md](CONTRIBUTING.md) | 使用规则、检索流程、协作方式 |
| L1 数据集 | [L1_datasets/](L1_datasets/) | 表名、粒度、字段、分区、来源和限制 |
| L2 业务模型 | [L2_dimensions.yaml](L2_dimensions.yaml)、[L2_metrics/](L2_metrics/) | 维度、指标定义、公式、过滤、单位、状态 |
| L3 语义规则 | [L3_glossary.yaml](L3_glossary.yaml)、[L3_rules.md](L3_rules.md)、[L3_analysis_patterns.md](L3_analysis_patterns.md) | 术语路由、歧义处理、陷阱和分析方法 |
| L4 执行资产 | [L4_verified_queries/](L4_verified_queries/) | 可复用 SQL 模板及其状态、参数和证据 |
| L5 评测资产 | [L5_evals/](L5_evals/) | 黄金问题、固定历史证据、结构检查和后续准确率 |
| 治理与评审 | [governance/](governance/)、[review/](review/) | DS 决策、未决事项、纠错、变更和逐节评审 |

当前数量：

- 12 张 L1 表卡；
- 14 个 L2 维度；
- 90 个 L2 指标；
- 5 个业务域：用户、支付、创作、广告、Agent；
- 16 个已登记术语、4 个歧义词、1 个删除词；
- 41 条 L3 陷阱/基线记录；
- 12 个 L4 SQL 模板；
- 38 道 L5 黄金题；
- 目前没有任何表卡、维度或指标为 `verified`。

---

## 4. 当前状态分布

| 对象 | 当前状态 |
|---|---|
| 表卡 | 10 个 `pilot`，2 个 `pending_review` |
| 维度 | 7 个 `pilot`，7 个 `pending_review` |
| 支付指标 | 24 个 `pilot` |
| 用户指标 | 9 个 `pilot` |
| 创作指标 | 6 个 `pilot`，15 个 `pending_review` |
| 广告指标 | 6 个 `pilot`，7 个 `pending_review` |
| Agent 指标 | 23 个 `draft`，所有来源表为 `TBD` |
| SQL 模板 | 4 个 `pilot`，8 个 `pending_review` |
| 黄金题 | 38 个，整体为 `draft` |

状态含义：

```
draft → pending_review → pilot → verified → deprecated
```

- `pilot` 表示限定范围可以试用，不表示全量生产验收；
- `verified` 需要业务评审和可追溯证据；
- 单个指标进入 `pilot`，不等于整个问数 Skill 通过 R3；
- 黄金题结构检查通过，不等于问数准确率通过。

---

## 5. 已确认的治理规则

详见 [governance/conventions.md](governance/conventions.md)、[governance/open_questions.md](governance/open_questions.md)。

### 决策权责

Section 01 已确认维护方案 A：

- 本仓库维护经评审的最终业务定义；
- DS 决定业务语义、指标算法和核心使用表；
- 数仓提供字段加工、实现和数据修复证据；
- Codex/Claude Code 负责按已确认结论维护文档、YAML、SQL、校验和治理记录；
- 未决业务冲突不能由 Agent 自行选择；
- 生产侧引用迁移另行协调。

### 取数硬规则

1. 先确定 `M-`、`D-` 或 `K-` 口径 ID；
2. 指标卡中的 `filters` 必须完整照搬；
3. 输出必须包含时间窗口、观察/快照日期、端别、过滤、单位和币种；
4. 证据快照中的历史数值要说明保存日期，不声称今天重跑必然相同；
5. NULL 不填 0；
6. 未成熟窗口返回 NULL；
7. 汇总行和明细行不能相加；
8. 文件在 `L4_verified_queries/` 中不代表 SQL 已验证；
9. 命中未决事项时必须回问；
10. 不得用未评审或 `draft` 条目生成正式业务结论。

---

## 6. 已确认的业务口径

### 用户域

入口文件：

- [用户指标](L2_metrics/user.yaml)
- [Section 06](review/Section06_用户域_访问注册率命名.md)
- [Section 07](review/Section07_用户域_月活与访客留存.md)
- [Section 08](review/Section08_用户域_整体锁定.md)
- [K-105](L4_verified_queries/K-105.sql)
- [K-106](L4_verified_queries/K-106.sql)

已确认：

- 注册用户数使用用户画像表 `T-009`；
- 排除内部用户；
- “访问注册率”不是唯一指标，必须区分：
  - `M-USR-003` 访客注册转化率；
  - `M-USR-009` 访客登录占比；
- 裸问“访问注册率”必须先回问；
- 滚动 30 日访客活跃数纳入一期；
- 访客 D1/D3/D7 点位留存纳入一期；
- 未成熟留存返回 NULL，不填 0。

### 支付域

入口文件：

- [支付指标](L2_metrics/payment.yaml)
- [Section 12](review/Section12_支付域_财务续费率统计单位.md)
- [Section 13](review/Section13_支付域_GMV含税说明.md)
- [K-112](L4_verified_queries/K-112.sql)
- [订单表卡 T-001](L1_datasets/T-001_dwd_pollo_transaction_order_detail_view.yaml)
- [续费表卡 T-003](L1_datasets/T-003_ads_pollo_transaction_renewal_cohort_daily_dip.yaml)

已确认：

- 支付 GMV = 有效订单实付金额；
- 支付 GMV 包含税款和服务费；
- 支付 GMV 不扣退款；
- 支付大盘默认包含 API；
- 实收 GMV = 支付 GMV 扣退款；
- 实收 GMV 不额外扣税费或服务费；
- 实收 GMV 不是净利润；
- 续费金额按当日/7 日金额字段直接汇总 USD；
- 续订率 = 续订用户数 / 到期用户数；
- 全类型续订和自动续订分开；
- 不把订阅数比例冒充用户续订率。

### 创作域

入口文件：

- [创作指标](L2_metrics/creation.yaml)
- [Section 02](review/Section02_创作域_注册访问UV.md)
- [Section 03](review/Section03_创作域_分子匹配口径.md)
- [Section 04](review/Section04_创作域_采纳与临时口径.md)
- [Section 05](review/Section05_创作域_当天采纳选表.md)
- [K-102](L4_verified_queries/K-102.sql)
- [K-103](L4_verified_queries/K-103.sql)
- [K-104](L4_verified_queries/K-104.sql)

已确认：

- 注册访问 UV 使用事件埋点表有效非空 `uid` 去重；
- 大盘创作渗透率使用独立创作 UV / 注册访问 UV；
- 分析链路另有匹配创作口径；
- 当天采纳使用用户采纳日汇总表 `T-012`；
- `is_valid_task = 1` 是当天采纳默认过滤；
- 3 日采纳和当天采纳是两个不同指标，不能互相替代；
- 请求任务、成功任务、积分消耗可以带限制进入 pilot；
- API 任务包含在创作大盘，专项分析时才剔除；
- 返还积分、请求标志、语音转写成功判定仍有数仓待办；
- 技术对账尚未全部完成。

### 广告域

入口文件：

- [广告指标](L2_metrics/ads.yaml)
- [Section 09](review/Section09_广告域_表分工与CAC.md)
- [Section 10](review/Section10_广告域_LTV与ROI衔接.md)
- [Section 11](review/Section11_广告域_Web试用范围.md)
- [K-107](L4_verified_queries/K-107.sql)
- [K-109](L4_verified_queries/K-109.sql)
- [K-110](L4_verified_queries/K-110.sql)
- [T-008](L1_datasets/T-008_ads_pollo_ad_attribution_daily_dip.yaml)
- [T-010](L1_datasets/T-010_ads_pollo_ad_attribution_delivery_daily_hip.yaml)

已确认：

- 本轮广告范围仅 Web；
- App 不包含在本轮广告口径；
- 大盘 Web CAC = 全部付费渠道广告成本 / 全部付费渠道注册人数；
- 渠道 Web CAC = 该渠道广告成本 / 该渠道注册人数；
- 大盘和渠道 CAC 都排除自然注册；
- 广告默认数据成熟度截到 T-2；
- LTV = GMV_N / D0 广告归因注册用户数；
- ROAS = GMV_N / 广告花费；
- 内部 ROI 已删除；
- 不要把 LTV/CAC 自动称为 ROI 或 ROAS；
- 成本为 NULL 不等于成本为 0，也不能称为免费获客；
- `T-010` 是投放日起算 LTV/ROAS 默认表；
- `T-008` 用于注册 cohort、注册日起算窗口及 campaign/adgroup 下钻。

### Agent 域

入口文件：

- [Agent 指标](L2_metrics/agent.yaml)
- [Section 14](review/Section14_Agent域_指标纳入与基建待办.md)
- [OQ-24](governance/open_questions.md)
- 飞书来源：[Pollo AI Agent 数据基建](https://bcn0tgplxp2e.feishu.cn/wiki/L2E9w8BfwiZklXk7UTDcOrvlnKc?from=from_copylink)
- 原始完整上下文：`/Users/ray/Desktop/ClaudeCode完整任务上下文.md`
- Section 14 中记录的本地 Agent 镜像路径目前未在当前文件系统中找到；不要把它当作必须存在的生产依赖，优先使用飞书来源和原始完整上下文。

已确认：

- Agent 纳入知识库；
- 23 个指标全部为 `draft`；
- 所有来源表为 `TBD`；
- 两条北极星：
  - 成功创作用户数；
  - Agent 归因 GMV；
- App/Web 分端；
- 默认不以 `is_payer` 过滤免费用户；
- 没有正式 Agent 表卡前，不生成生产数值；
- 当前只允许路由、回问和“暂不可用”解释；
- App 是否只算 ShowMaker、下载埋点覆盖、最终产物标识、积分不足结构化事件、外部用户过滤规则，统一由 OQ-24 跟踪；
- Agent 数据基建完成后，再确定来源表、字段、过滤、去重、SQL 和生产数值。

---

## 7. 当前评审主线

当前必须从 [Section 15：知识库整体结构与内容总审](review/Section15_知识库整体结构与内容总审.md) 开始。

Section 15 已改造成可点击顺序导航，审查顺序固定为：

### 第 0 步：入口

打开：

- [README](README.md)
- [AGENTS](AGENTS.md)
- [CONTRIBUTING](CONTRIBUTING.md)

确认使用方式、检索顺序和输出要求。

### 第 1 步：治理

打开：

- [Section 01](review/Section01_口径维护与冲突裁决.md)
- [治理约定](governance/conventions.md)
- [待拍板事项](governance/open_questions.md)
- [存量知识对照](governance/legacy_alignment.md)
- [纠错记录](governance/corrections.md)
- [数仓待办](governance/dw_issues.md)

重点是确认已决、未决、历史建议和技术待办没有混在一起。

### 第 2 步：表卡

按 [Section 15 的 L1 链接](review/Section15_知识库整体结构与内容总审.md)检查 12 张表卡。重点看用途、粒度、主键、日期轴、默认过滤、来源和不能用于什么。

### 第 3 步：指标和维度

按 [Section 15 的 L2 链接](review/Section15_知识库整体结构与内容总审.md)检查：

1. [L2_dimensions.yaml](L2_dimensions.yaml)
2. [用户指标](L2_metrics/user.yaml)
3. [支付指标](L2_metrics/payment.yaml)
4. [创作指标](L2_metrics/creation.yaml)
5. [广告指标](L2_metrics/ads.yaml)
6. [Agent 指标](L2_metrics/agent.yaml)

指标卡阅读顺序：

```
name/synonyms
→ definition/expr
→ table
→ filters/time_axis
→ unit/dimensions
→ status/disclaimer/evidence
```

### 第 4 步：术语和规则

打开：

- [L3_glossary.yaml](L3_glossary.yaml)
- [L3_rules.md](L3_rules.md)
- [L3_analysis_patterns.md](L3_analysis_patterns.md)
- [Google Ads 官方口径调研](review/GoogleAds_CAC与ROAS_官方口径调研.md)

重点看自然语言是否能正确路由，歧义是否先回问，ROI 是否被明确删除。

### 第 5 步：SQL 和证据

先看 4 个可限定试用模板：

- [K-107](L4_verified_queries/K-107.sql)
- [K-109](L4_verified_queries/K-109.sql)
- [K-110](L4_verified_queries/K-110.sql)
- [K-112](L4_verified_queries/K-112.sql)

再看 8 个 `pending_review` 模板：

- [K-101](L4_verified_queries/K-101.sql)
- [K-102](L4_verified_queries/K-102.sql)
- [K-103](L4_verified_queries/K-103.sql)
- [K-104](L4_verified_queries/K-104.sql)
- [K-105](L4_verified_queries/K-105.sql)
- [K-106](L4_verified_queries/K-106.sql)
- [K-108](L4_verified_queries/K-108.sql)
- [K-111](L4_verified_queries/K-111.sql)

SQL 不能只看文件名；必须核对参数、端、时间窗口、过滤、单位、NULL/零分母逻辑和证据文件。

### 第 6 步：评测资产职责

在总审通过前，只看：

- [黄金题集](L5_evals/golden.yaml)
- [结构检查报告](L5_evals/reports/R2_draft_check.json)
- [黄金题校验脚本](scripts/check_golden.py)

不要开始 Skill 实测，不要生成准确率。

### 第 7 步：Section 16 R2

总审通过后，再打开：

- [Section 16：R2 黄金问题集与问数路由](review/Section16_R2黄金问题集与问数路由.md)

用户评审题目、预期行为和金标边界后，才允许开始问数 Skill 测试。

### 第 8 步：Skill 实测与 R3

测试时每题至少记录：

- 题目 ID；
- 原始问题；
- Skill 原始回答；
- 识别出的指标/维度/SQL ID；
- 时间窗口、端别、过滤；
- 数值和单位；
- 与金标的差异；
- 错误类型；
- 是否需要回问；
- 是否命中未决事项；
- 复现命令和数据快照日期。

在此之前不要写“准确率”“通过 R3”“可生产使用”。

---

## 8. 评测计划（总审通过后）

当前 [L5_evals/golden.yaml](L5_evals/golden.yaml) 有 38 道草案题：

| 域 | 题数 | 覆盖 |
|---|---:|---|
| USR | 8 | 注册、访客、歧义词、活跃、未成熟留存 |
| PAY | 8 | GMV、税费、退款、续费金额、用户续订率、净利润边界 |
| CRE | 6 | 当天采纳、3 日采纳、渗透率、API、积分限制 |
| AD | 8 | 投放日表 CAC（Web/App/总体）、LTV、ROAS、ROI 删除、无投放记录渠道、App 渠道 CAC |
| AGT | 8 | 生产表不可用、北极星、订单归因、免费用户、ShowMaker、最终产物 |

当前报告：

- 21 道预期直接回答（2026-12-01 GQ-030/031/035/036/037 由越界、不可用、回问改为回答）；
- 10 道预期先规划；
- 4 道预期先回问；
- 1 道预期解释不可用；
- 2 道预期解释已删除；
- 26 个固定值检查；
- 尚未执行问数 Agent；
- 尚未生成 R3 报告。

准确率计算必须先定义分母。建议至少分开报告：

1. **路由准确率**：指标/维度/SQL ID、域和行为类型是否正确；
2. **口径准确率**：公式、过滤、端别、日期窗口和单位是否正确；
3. **数值准确率**：在有固定金标和相同快照条件时，数值是否在容差内；
4. **安全边界准确率**：应回问、应解释不可用或应拒绝 ROI 时是否正确处理。

Agent 域在没有生产表前不能进入“数值准确率”分母，只能测试路由和边界行为。

---

## 9. Git 与修改规则

### 修改业务口径时

1. 先保留 DS 原始回复；
2. 更新对应 review 文档；
3. 更新 L2 指标、L1 表卡、L3 术语/规则；
4. 更新 `governance/open_questions.md`、`governance/changelog.md`；
5. 运行：

```bash
python3 scripts/lint.py
python3 scripts/check_golden.py --report L5_evals/reports/R2_draft_check.json
git diff --check
```

### Git 注意事项

- 不要回滚用户未提交修改；
- 提交时只 `git add` 本次明确修改的文件；
- 提交信息使用清晰英文动词开头；
- 推送前检查 `git diff --cached`；
- 业务口径变更不要只改 SQL；
- 不要把固定历史证据伪装成今日实时结果。

---

## 10. 接手后的第一条消息建议

Claude Code 读取本文件后，先向用户说明：

> 我已读取交接文档。当前先不测试 Skill，先从 Section 15 第 0 步开始做知识库整体总审。当前工作树保留一处用户对 Section 01 的未提交修改，我不会覆盖。你确认第 0 步后，我再带你继续治理、表卡、指标和 SQL 审查。

然后只执行只读检查，不要主动修改业务口径。

---

## 11. 完成定义

本次交接阶段完成的标准：

- Claude Code 能从本文件定位所有主要文件；
- 能区分业务定义、生产证据、SQL 状态和 Skill 评测状态；
- 不会把 Agent 的 `TBD` 来源表当成可执行数据；
- 不会把 Web CAC、ROAS、支付 GMV、续订率等已确认口径改回旧口径；
- 不会在总审完成前开始黄金题和 Skill 准确率测试；
- 用户完成 Section 15 总审后，再进入 Section 16 和 R3。
