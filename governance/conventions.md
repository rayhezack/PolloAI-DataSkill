# 规范

## 维护位置与评审权责

2026-11-26，DS 在 `review/Section01_口径维护与冲突裁决.md` 选择方案 A，并明确：

- 本库维护经评审的最终业务定义，口径只认本库（DS 2026-12-02）。数仓旧登记表、SSOT 规则登记表只作实现证据参考，与本库冲突时以本库为准；不把旧登记表改为引用本库作为本库的待办。
- DS 决定业务语义、指标算法及核心使用表。数仓提供字段加工、实现和数据修复证据，核心表选择仍由 DS 决定。
- AI 维护者（Codex / Claude Code）按已确认结论维护文档、配置和 SQL，补证据、运行核验、跟踪待办；选表建议提交 DS 评审。
- 存量口径有冲突时，先列明定义、证据和影响，再交 DS 裁决；未决冲突须明确说明。已经评审且适用范围明确的其他条目可独立使用。
- 维护方案通过不等于具体指标、SQL 或表卡通过；各条目继续遵循以下状态机。

## ID
| 前缀 | 含义 | 例子 | 文件 |
|---|---|---|---|
| `T-nnn` | 表卡 | T-001 | `L1_datasets/T-001_<表名>.yaml` |
| `D-nnn` | 维度 | D-001 | `L2_dimensions.yaml` |
| `M-<域>-nnn` | 指标，域 ∈ PAY / CRE / USR / AD / AGT / MKT | M-PAY-001 | `L2_metrics/<域>.yaml` |
| `G-nn` / `P-nn` | 基线 / 陷阱，沿用 v1 编号续排 | P-19 | `L3_rules.md` |
| `K-nnn` | SQL 模板，本库从 K-101 起编号；v1 的 K-0xx 未收录，规则中出现时仅作历史出处 | K-107 | `L4_verified_queries/K-107.sql` |

- ID 一经发布不再复用。废弃条目时，把状态改为 `deprecated`，并填写 `superseded_by`。
- 条目名称用业务词，例如「支付GMV」。字段名写进 `expr`，不写进名称。

## 状态机
`draft` → `pending_review` → `pilot` → `verified` → `deprecated`，另有 `rejected`。

- AI 自行新建或修改条目（没有 DS 新结论）后，状态只能是 `draft` 或 `pending_review`。
- 晋升到 `pilot`/`verified` 需要 DS 评审，并在条目里写上 `reviewed_by`、`reviewed_at`。
- DS 已明确确认公式、来源与适用范围后，直接落实对应业务评审状态；不为同一结论另设“有限试用”重复审批。按 DS 新结论修改已评审条目时，保留原状态，把 `reviewed_at` 更新为 DS 回复日期。SQL 实际执行进度单独记录，未取得生产结果不能写成 verified 或已实跑。
- `verified` 条目必须有 `evidence`（仓库路径@commit，或核验 SQL 加结果），`lint.py` 会检查。

## SQL 模板头注释
- 每个 `K-*.sql` 头注释必须写 `status`、对应 M/T ID、参数、证据文件；状态取值与 YAML 相同。
- 废弃模板写 `status: deprecated` 和 `superseded_by: K-xxx`，文件保留作历史，问数不得使用。
- 模板状态与指标卡状态分开：指标卡 pilot 不代表模板已 pilot。

## 变更流程
1. 发现口径问题，或者被人纠错时，先记到 `corrections.md`。
2. 改 YAML：AI 自行发现的问题，状态回到 `pending_review`；DS 已给出新结论的，按上文保留状态并更新 `reviewed_at`。
3. 在 `changelog.md` 记一行：日期、ID、改了什么、为什么。
4. 下次 DS 例行评审时确认。
5. 需要业务拍板的事项，进 `open_questions.md` 第一张表（未决事项），注明 owner。拍板之前，AI 遇到相关问题都要回问；拍板后移到已决归档。

## 表分区后缀
| 后缀 | 含义 | 读法 |
|---|---|---|
| `_dip` | 日增量分区 | `p_date` 和业务日双约束（G-02） |
| `_dfp` | 日全量快照 | 取昨日分区 `p_date = TO_CHAR(DATEADD(GETDATE(),-1,'dd'),'yyyymmdd')`；回溯时显式指定快照日。禁止 `MAX(p_date)` |
| `_view` | 视图 | 按底表分区规则读 |
