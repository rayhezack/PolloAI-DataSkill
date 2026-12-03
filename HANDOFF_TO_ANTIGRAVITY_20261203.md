# 交接给 Antigravity：评测题写标准答案（2026-12-03）

本文件是 Claude Code → Antigravity 的交接。DS（Ray）接下来用 Antigravity 逐道题取数、写标准答案；写完再回到 Claude Code 继续设计。**你的任务只有一件：协助 DS 给每道题算出标准答案并留存证据，不改知识库口径。**

## 一、知识库是什么、现在在哪个阶段

这是 Pollo 取数知识库，最终做成同事用的内部取数 Skill。分层：第 1 层表卡（`L1_datasets/`）、第 2 层指标卡（`L2_metrics/`）、第 3 层术语与规则（`L3_glossary.yaml`、`L3_rules.md`、`L3_analysis_patterns.md`）、第 4 层 SQL 模板（`L4_verified_queries/`）、第 5 层评测题（`L5_evals/`）。实验回收在 `experiment/`，拆解分析工具在 `analysis/`。

当前阶段：总审第 6 步“评测资产”。题目设计已经由 DS 定稿，现在进入**写标准答案**。之后才是把题写进题库、封装 Skill、做“用 / 不用 Skill”的对照评测。

## 二、先读这些（按顺序）

1. `AGENTS.md`：取数入口流程，答题时照它走。
2. `review/Section15_第6步_题目重设计.md`：**本轮要写答案的题目清单**，含默认规则（第二节）和各域新题（第三节）。
3. `review/Section15_第6步_题目总览.md`：原题库全部题目和 DS 各域结论。重设计里写“保留”的原题，题面以这里为准。
4. 按题目所在域读指标卡和规则：`L3_glossary.yaml`（泛称默认口径）、`L3_rules.md`、对应 `L2_metrics/*.yaml`。
5. 拆解类题读 `analysis/README.md`；实验题读 `experiment/README.md`。

`HANDOFF_SESSION_20261201.md` 第四节有 DS 已确认的关键口径，遇到口径疑问先查那里。

## 三、答题默认规则（DS 已定）

| 规则 | 内容 |
|---|---|
| 周度对比 | 业务周 = 上周六到本周五；比日均，不比总值 |
| 采纳类指标 | 同时给当天采纳和 3 日采纳，并说明区别 |
| 风控拦截任务 | 算创作任务，不算成功发起的任务 |
| 变化怎么写 | 金额、人数写相对差 %，率写绝对差 pp；贡献 = 分项变化 ÷ 总净变化 |
| 新老用户 | 新用户 = 当天注册；老用户 = 注册日早于行为日 |
| 全站人数 | 同用户同日跨端去重；金额、订单、任务直接相加 |

题目里的日期统一为：单日 11/30（周一），上周同期 11/23；整周 11/21（六）至 11/27（五）对比 11/14 至 11/20；月度 11 月对比 10 月。

分析题的标准答案要写三样：关键数字、拆分维度、结论（哪一项贡献最大，有没有被掩盖的反向信号）。

## 四、怎么取数

只读查询 MaxCompute（项目 `mc_prd`，表名写 `mc_prd.表名`）。本机已有查询脚本（需要 Cloudflare WARP 连接）：

```bash
PY=/Users/ray/Downloads/pollo-ask-data-20261112-0d7c902/.mcp_server/.venv/bin/python
Q=/Users/ray/.codex/skills/aliyun-maxcompute-warehouse/scripts/pollo_mcp_query.py
$PY $Q execute_sql --arguments '{"sql":"SELECT 1"}'
```

注意：
- 一次最多返回 1000 行，在 SQL 里聚合，不要拉明细。
- 跑模板时去掉 `--` 注释行、替换 `${参数}`。
- 两张表无关联条件的交叉连接会被拒，用 `/*+ MAPJOIN(小表别名) */`。
- 表结构用 `SELECT * FROM 表 LIMIT 0` 看。
- 偶发 SSL 错误重试即可。

优先用已有模板：`L4_verified_queries/` 的 SQL、`analysis/run_chain.py`（乘法链 LMDI）、`experiment/sql/` + `experiment/tools/ab_recovery.py`（实验回收）。没有模板时按指标卡的 expr 和 filters 自己写，SQL 头注释写清口径。

## 五、答案记在哪、怎么记

全部写在 `L5_evals/answers/`，格式见该目录的 `README.md`：
- 每个域一个文件：`用户域.md`、`支付域.md`、`创作域.md`、`广告域.md`、`Agent域.md`、`实验.md`。
- 每道题记题目原文、标准答案、拆分与结论、用到的指标卡和表、SQL 文件路径、结果文件路径、口径备注。
- SQL 存 `L5_evals/answers/sql/`，结果存 `L5_evals/answers/results/`（json 或 csv）。
- 题号：新题按重设计文档各域表格的行顺序，记“支付-1、支付-2……”；保留的原题沿用总览里括号中的编号。

## 六、不要做的事

- 不改 `L2_metrics/`、`L3_*`、`L4_verified_queries/`、`L5_evals/golden.yaml`、`experiment/evals.yaml`。题目写进题库、规则写进规则层，回到 Claude Code 再做。
- 发现口径缺口、指标卡没覆盖、数据异常，记在对应域答案文件末尾的“待回 Claude 处理”，不自行定口径。
- 营销域题目和第八节通用问题 DS 还没写结论，这轮不做。
- `L3_marketing_playbook.md` 是没和 DS 对齐的草稿，没有提交，不要当规则用。
- 不要编数：查不到、表没数据就如实写，不填 0。
- 提交由 DS 决定，不要自行 commit 或 push。

## 七、DS 写答案时要顺手补的

- 新增实验题的分流主键（uid / did）和分流比例：日志里看不出，按实验配置补到答案文件里。submit_redirect 和 creation-default-reference-to-video-ab-test 两道原本就有，不用补。
- default_resolution 实验：480p、720p 哪组是对照。

## 八、回到 Claude Code 后接着做

1. 把 64 道总题和 11 道实验题写进 `L5_evals/golden.yaml`、`experiment/evals.yaml`，引用 `L5_evals/answers/` 的结果作标准答案；按需要放开题库校验对 Agent 支付链路卡带数值的限制。
2. 把第三节的默认规则写进规则层和术语表。
3. 营销域：题目评审、指标卡 DS 评审、营销复盘方法论（已搁置，先和 DS 对齐）。
4. Agent 创作链路评审结论出来后，补 Agent 创作类题的答案。
5. Skill 封装 → 对照评测 → 试点。
