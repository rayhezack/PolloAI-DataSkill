# Pollo 取数业务知识库（semantic）

一套给 AI 和人共用的取数口径，目标是形成统一事实源（SSOT）。协作仓库：[rayhezack/PolloAI-DataSkill](https://github.com/rayhezack/PolloAI-DataSkill)。DS 已确定由本库维护经评审的最终业务定义，口径只认本库（DS 2026-12-02：不以数仓旧登记表为准，冲突时以本库为准）；当前进入知识库整体结构总审阶段（Section 15），尚未开始问数 Skill 准确率测试。

## 协作入口

- 新成员先读 [最新会话交接](HANDOFF_SESSION_20261201.md) 和 [Section 15：总审导航](review/Section15_知识库整体结构与内容总审.md)，了解当前状态、已确认口径和文件导航；[Codex 交接文档](HANDOFF_TO_CLAUDE_CODE.md) 只作背景。
- [接续与评审路线](review/00_Codex接续与评审路线.md) 是 2026-11-26 的历史盘点，部分结论已过时，只作背景参考。
- 本轮整体总审请从 [Section 15：顺序导航](review/Section15_知识库整体结构与内容总审.md)第 0 步开始，按“入口→治理→表卡→指标维度→术语规则→SQL与证据”检查；导航中已逐一链接实际文件。
- 逐节评审从 [Section 01：口径维护与冲突裁决](review/Section01_口径维护与冲突裁决.md) 开始，每节说明现状、需要的决定和评审内容。
- 当前阶段见下文「当前阶段」；各节历史结论见对应 Section 文档，不在 README 重复。
- 环境安装、分支和 Pull Request 流程见 [协作指南](CONTRIBUTING.md)。
- 安装校验依赖：`python3 -m pip install -r requirements.txt`；在仓库根目录执行 `python3 scripts/lint.py`。
- 提交文件不代表口径已通过评审，使用前必须检查条目状态。

## 当前阶段

| 阶段 | 状态 |
|---|---|
| 五域业务口径评审（Section 01~14） | 已完成；Agent 域 2026-12-01 已接入数仓漏斗日报，少数指标待数仓补齐 |
| 知识库整体总审（Section 15） | 进行中 |
| R2 黄金题评审（Section 16） | 总审后开始 |
| 问数 Skill 实测与 R3 验收 | 未开始；在此之前不报告准确率 |

## 给 AI 的硬规则（优先级最高）

**评审权责**：DS 决定业务语义、指标算法及核心使用表；AI 维护者（Codex / Claude Code）按结论维护文档、配置、SQL 和核验。生产代码与数仓说明用于提供实现证据，不能自动替代 DS 的选表与口径决定。

**裁决顺序**：在条目已评审且适用于当前问题的前提下，本库 L2 指标/维度与 L4 核验 SQL > L3 陷阱条款 > 生产代码与源 SQL > 个人习惯和历史报表。仍未裁决的冲突须明确说明并提交 DS，不得自行选一方覆盖；个人习惯和历史报表不能作为口径依据。

| # | 规则 |
|---|---|
| R1 | 取数前先定口径 ID（`M-`/`D-`/`K-`），结论里必须写明。没有 ID 的数字一律不可采信。 |
| R2 | 指标卡里的 `filters` 必须照搬，不得自行增删。 |
| R3 | 支付大盘默认**包含** API；只有做支付转化漏斗分析（主动付费漏斗、自动续订漏斗）时才剔除 `pay_type='API'`（R1 创作域 Q1 DS 修订，推翻 v1 和 R0 B-08 的「排除 API」）。App = `IN ('IOS','ANDROID')`，UNKNOWN 单独列出。 |
| R4 | 汇总行（ALL / 合计）不能和明细行相加。续费表是 CUBE 结构，每个维度都要钉死取值（见 P-20）。 |
| R5 | 总量和日均要显式标注。日均分母用自然日数。 |
| R6 | 去重键：账号用户用 `COUNT(DISTINCT user_id)`，访客用 `anon_id`（M-USR-002），登录活跃用埋点 `uid`（M-USR-008），订单用 `COUNT(DISTINCT payment_id)`，任务用 `COUNT(DISTINCT record_id)`。漏斗按人日累加。 |
| R7 | 口径没覆盖到的问题：可以借用最接近的 ID，但必须写「沿用 X + 假设」。涉及决策级指标，或命中 `governance/open_questions.md` 里的事项时，必须回问，不能自己定口径。 |
| R8 | 交付物必须写明五项：口径 ID、时间窗（UTC+8）、端别范围、过滤条件、单位和币种。 |
| R9 | 「新用户」「付费用户」这类裸词按 L3 术语表映射（维度词在 `dimension_terms`，`scripts/lookup.py` 也能查维度卡）。映射不到的要回问。 |

## 检索流程（指标优先，schema 兜底）
0. AB 实验回收问题（实验 ID、对照组 / 实验组、显著性、SRM、CUPED）走实验域：读 [experiment/README.md](experiment/README.md)，用回收明细 SQL 与回收工具，指标口径以 `experiment/metrics.yaml` 为准；实验指标与大盘同名不同义，不套大盘指标卡。
0b. 指标为什么变化、拆解、归因、贡献度、维度下钻：读 [analysis/README.md](analysis/README.md)，标准乘法链用 `analysis/run_chain.py`，其余用 `scripts/decompose.py`，输出格式按 `L3_analysis_patterns.md`。
1. 先查 `L3_glossary.yaml`（可用 `python3 scripts/lookup.py '词'`）：已删除术语按删除说明处理；歧义词按条目的 action 回问或按默认处理；收入、DAU、续费/续订、留存等泛称的默认口径以术语表为准，不自行理解。未命中再查指标卡 synonyms，仍未命中按 R7 处理。
2. 命中 `L4_verified_queries/K-*.sql` 的，先读SQL状态及对应执行证据，再填参数执行。模板未实跑或执行失败时如实说明，不因目录名就标注「已核验」。
3. 只命中 M/D 的，读指标卡里的 `expr`/`filters`，再读对应的 `L1_datasets` 表卡，然后组装 SQL。
4. 都没命中的，读 L1 表卡写 SQL，并按 R7 处理。
5. 输出时附上 R8 要求的四项。

## 目录
```
README.md                 本文件
review/                   DS 评审包（R0 已锁定，R1 按域逐个进行）
governance/               conventions / open_questions / corrections / changelog
_schema/                  YAML 的 JSON Schema
L1_datasets/T-*.yaml      表卡
L2_dimensions.yaml        D-*
L2_metrics/<域>.yaml      M-*
L3_rules.md               G 基线 + P 陷阱
L3_glossary.yaml          术语映射、默认口径与歧义规则
L3_analysis_patterns.md   贡献拆解方法与输出格式（维度下钻 / LMDI / Shapley，脚本 scripts/decompose.py）
analysis/                 分析工具：标准拆解链路 chains.yaml、两期取数模板 sql/、run_chain.py、回归检查 check_tools.py
experiment/               实验域：AB 实验回收（README 为入口；sql/ 回收明细、tools/ 回收工具、metrics.yaml 回收指标口径、evals.yaml 实验题）
L4_verified_queries/      K-*.sql
L5_evals/golden.yaml      黄金问题集（R2 草案）
L5_evals/evidence/        已执行的样本查询及聚合结果（不等于黄金题集验收）
scripts/lint.py           结构与引用校验
scripts/check_golden.py   黄金题结构与固定值校验（不等于 Agent 实测）
scripts/lookup.py         术语/指标精确检索
scripts/build_catalog.py  生成全库指标卡总览 review/Section15_全库指标卡总览.md（口径改动后重跑）
HANDOFF_TO_CLAUDE_CODE.md 系统交接文档
```

## 状态
条目状态按 `draft → pending_review → pilot → verified → deprecated` 流转。AI 最多只能把条目推进到 `pending_review`，后续状态由 DS 评审后改。只有 `verified`/`pilot` 状态的条目可以作为口径依据，其余状态的条目引用时都要标注「未评审」。
