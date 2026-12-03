# 会话交接：Section 15 总审（2026-12-01）

上一个 Claude Code 会话上下文将满，在此交接。新会话先读本文件，再按“接下来做什么”继续。旧的 `HANDOFF_TO_CLAUDE_CODE.md`（Codex → Claude Code）只作背景，其中很多状态已过时。

## 一、仓库状态

| 项目 | 状态 |
|---|---|
| 工作目录 | `/Users/ray/Desktop/Pollo Claude Projects/数据基建/26Q4/A:B实验平台/semantic`（2026-12-01 从 Codex 目录迁入，Codex 原目录不再编辑） |
| 分支 | `review/section15-total-audit`，从 `main@307bfc5` 切出，已推送到 cac6daf（2026-12-02） |
| 已提交 | `d540842` 支付域与全库清理；`dda6b17` 创作域；`7a15055` 广告域；Agent 域重建与本交接文档（本分支最新一次提交） |
| 未提交 | 无（Section01 用户改动已于 2026-12-02 按 DS 指示提交） |
| 校验 | `python3 scripts/lint.py`、`python3 scripts/check_golden.py --report L5_evals/reports/R2_draft_check.json`、`git diff --check` 全部通过 |

指标状态：支付 40 pilot；创作 23 pilot；广告 16 pilot + 1 暂停（CPM）；用户 10 pilot；用户属性维度 9 个 pilot（D-015~D-023）；Agent 46 pilot + 6 draft。

## 二、用户的工作偏好（必须遵守）

- 全程中文回复，代码和字段名保持原样。
- **给用户看的内容不用裸编号**（T-/M-/OQ-/K-/GQ-），写中文指标名 + 真实表名；编号最多放括号里。表格最多 3 列。
- **SQL 原则**：简洁、可读；多表用按先后顺序的 CTE 串联并加中文注释；不加没有指标用到的辅助列；计数按业务主键去重；有现成加工字段优先用。
- 每个口径改动都要**在生产上实跑验证**，再和已有证据对数，结果写进指标卡 evidence 和 `L5_evals/evidence/`。
- 用户逐张阅读指标卡：每个域产出一份“指标卡全览”（含义、算法、用表、口径、时间、单位、状态、限制、实跑值、同义词、一段 SQL）。
- DS（即用户）口头确认的结论直接落地为 pilot，记 `reviewed_by: DS`、`reviewed_at`，并写 changelog；AI 自己新增的条目只能是 draft / pending_review。
- 最终目标：把知识库做成同事用的**内部取数 Skill**（同事用 Codex / Antigravity，MaxCompute 权限自理）。总审完 → R2 黄金题 → Skill 封装 → 对照评测（不用 vs 用 Skill）→ 试点。

## 三、Section 15 总审进度

| 步骤 | 状态 |
|---|---|
| 第 0 步 入口（README / AGENTS / CONTRIBUTING） | 完成 |
| 第 1 步 治理（规范、待拍板、纠错、数仓待办、存量对照） | 完成；待拍板表已无未决事项 |
| 第 2 步 表卡 | 完成；新增退款流水表（T-013）和 4 张 Agent 表（T-014~T-017） |
| 第 3 步 指标与维度 | 支付、创作、广告已逐卡确认并提交；**Agent 全览多人评审：支付链路已通过（12-03），创作链路待评审**；用户域全览已逐卡确认（10 指标、9 个用户属性维度全部 pilot） |
| 第 4 步 术语与规则（`L3_glossary.yaml`、`L3_rules.md`、分析方法） | 完成，评审文档 `review/Section15_第4步_术语与规则通读.md`，DS 已确认全部问题 |
| 第 5 步 SQL 与证据 | 完成（DS 2026-12-02）：所有在用模板分端（G-20）并转 pilot；采纳两种口径一起给（G-21）；实验模板移到 `experiment/`（实验域待建）；创作域 23 张卡改为分端；支付域补 4 个模板（K-118~121，待审）；全库指标卡总览由 `scripts/build_catalog.py` 生成 |
| 第 6 步 评测资产 | 题目设计已定稿（DS 2026-12-03）：`review/Section15_第6步_题目重设计.md`，总题 43 → 64（基本问数 + 18 道分析题），实验题 11 道覆盖多个真实实验；DS 正用 Antigravity 写标准答案，存 `L5_evals/answers/`，交接见 `HANDOFF_TO_ANTIGRAVITY_20261203.md`；营销域题目和通用问题待 DS 结论；题库文件 `L5_evals/golden.yaml` 还是旧 43 道 |

各域全览文档：`review/Section15_支付域口径总览.md`、`review/Section15_创作域指标卡全览.md`、`review/Section15_广告域指标卡全览.md`、`review/Section15_Agent域指标卡全览.md`、`review/Section15_用户域指标卡全览.md`。

## 四、本次 DS 已确认的关键口径（新会话不要改回）

**支付**
- 收入/营收 = 支付GMV；净收入 = 当天实收GMV = 当日支付GMV − 当日退款金额；退款按退款完成日（财务退款流水表 `dwd_pollo_finance_refund_event_dip`）；分析某批订单才按支付日追踪退款。
- 付费用户 = 当天有支付的去重用户（与是否在订无关）。
- 续订/续费默认只看自动扣费；财务口径（用户明确要求）才给四类合计，只按到期批次，当期与 7 日都输出。
- 当日续费金额/订单/用户：订单明细表按付款日的全部 RENEW；当日续订率、当日金额续费率、7 日指标：续费表到期批次（数仓确认维持）。
- 端别按客户端：iPad 用 App 算 iOS，iPad 浏览器算 Web；Web-H5 是 Web 子端。
- 积分包、套餐升级、首订订单量单独建卡，同时保留交易类型维度。

**用户**
- DAU/日活 = 访客UV（anon_id）；明确要登录用户时 = 埋点 uid 去重（付费墙表 is_active 同口径）。
- 留存须先问访问留存还是创作留存；访问留存给访客、登录两种口径。
- 新老按参考口径：截止日前注册为老用户，否则新用户，画像表里没有为未识别用户；付费墙日表只用于支付链路，不用来区分新老。注册与新老统一用画像表 `ads_pollo_user_profile_dfp`（与用户表逐账号一致）。
- 埋点表一律“事件日 = 分区日”；注册用户数按注册端 `reg_platform` 分端；登录用户访问留存按埋点自算（不用留存表 register 人群）。
- 用户属性维度（擦边、近30日创作分层、近30日付费分层等）取画像表，见 D-015~D-023。

**创作**
- 有效任务只排除内部账号和内部 IP，被风控拦截也算一次创作。
- 采纳率 = 任务采纳率（3 日）；成功率 = 任务成功率；作品数 = 成功作品；渗透率 = 大盘口径；另有当天采纳作品数和当日作品采纳率。

**广告**
- 只用投放日表 `ads_pollo_ad_attribution_delivery_daily_hip`，注册日表暂停。
- 所有指标按 Web、App、总体给；不做平台限制；CAC = 花费 ÷ 当天广告归因注册（`reg_user_cnt_d0`）。
- 新增 CTR、CPC、点击注册率（只用展示/点击有值的行）；CPM 暂停观测；ROI 已删除。

**转化率**
- 转化必须写明环节，没有笼统的“支付转化率”：付费墙提交后叫提交支付率，付费墙曝光后叫曝光支付率；裸词先回问（DS 2026-12-01）。

**治理**
- 口径只认本库（DS 2026-12-02）：数仓旧登记表只作实现证据，冲突以本库为准，不跟进旧登记表改引用。
- 流量指标默认剔机器访客（R34）和 MCP 程序调用（R33）；Web 子端活跃两边各算，创作按任务、付费按支付前最后一次提交；App 内嵌网页属于 App（DW-17）。

**Agent**
- 口径以用户提供的 `/Users/ray/Desktop/Agent创作链路口径.xlsx`、`/Users/ray/Desktop/Agent付费链路.xlsx` 为准。
- 用户视角为主，任务 / session 视角并列；与大盘同名的 Agent 卡一律带“Agent”前缀；App 含新旧两版；内部账号任一规则命中即剔除；端按知识库规则。

## 五、待办

| 事项 | 说明 |
|---|---|
| 实验域 | 2026-12-02 建立并完成：`experiment/README.md` 为入口，uid / did 回收明细 SQL + `experiment/tools/ab_recovery.py`；N 天口径已确认（含命中日共 N 天）；回收 SQL、工具、`metrics.yaml` 全部 pilot（DS 2026-12-02，实验域完成）；K-101 下线移到 `experiment/archive/`；问数入口已接入（AGENTS.md 第 0 步、术语表 experiment_terms、lookup.py 实验指标检索），实验题草案 `experiment/evals.yaml` 11 道（单独存放，Section 16 并入总题集）；总览 `review/Section15_实验域总览.md`；分析工具输出格式见 `L3_analysis_patterns.md` 与 `scripts/decompose.py` |
| 分析工具 | 2026-12-03 建设并完成（pilot）：`analysis/README.md` 为入口，4 条标准链路（大盘 2 条可出数、Agent 2 条只有公式）+ 2 个标准分组拆解（交易类型下钻、支付渠道 Shapley），两期模板、`run_chain.py`、回归检查 54 项；新卡 M-PAY-041~045；数仓待办 DW-18；总览 `review/Section15_分析工具总览.md` |
| Agent 全览 | 支付链路 13 张卡 2026-12-03 评审通过（访问口径自算 DW-35、归因模板 K-135 含账单页点击补充 DW-36）；创作链路待评审 |
| 第 4~6 步 | 术语规则通读 → 旧 SQL 复查 → 黄金题评审 → Section 16 |
| 数仓待办 | DW-01/04/05 回刷、DW-07 广告成本缺失、DW-09 iOS 首订误判为升级、DW-10~14 Agent（端组、积分不足、session 列、下载数、留存只含新版且偏低）、DW-15 留存表 register 人群。对外页面：https://claude.ai/artifact/AjPyb8ZeUsG5y2Z2NqaBtS（源文件 `../deliverables/数仓待办清单.html`，更新后用同一路径重新发布） |
| 留存数值核对 | Agent 11/20 cohort D7 仅 0.18%，已写数仓待办，结论前需核实 |

## 六、工作方法

**查生产（MaxCompute）**：需要 Cloudflare WARP 已连接，Bash 调用需关闭沙箱。连接偶尔报 SSL 错误，重试即可。

```bash
PY=/Users/ray/Downloads/pollo-ask-data-20261112-0d7c902/.mcp_server/.venv/bin/python
Q=/Users/ray/.codex/skills/aliyun-maxcompute-warehouse/scripts/pollo_mcp_query.py
$PY $Q execute_sql --arguments '{"sql":"SELECT 1"}'
```

跑模板时去掉 `--` 注释行、替换 `${参数}`；表名写两段式 `mc_prd.表名`；表结构用 `SELECT * ... LIMIT 0` 看。

**读数仓生产代码（CNB）**：git 克隆不通，用 API 下载归档到 scratchpad 再解压：

```bash
npx -y @cnbcool/cnb-cli git get-archive --repo awesomeaicode/pollo/bigdata_etl --ref-with-path main.tar.gz
```

常用目录：`bigdata_dw/02_DWD`、`03_DWS`、`04_ADS`（每个 SQL 文件头有口径和 DDL 注释）。Agent 相关：`04_ADS/创作链路/Sq_ads_pollo_creation_agent_funnel_daily_dip.sql`、`04_ADS/支付链路/Sq_ads_pollo_transaction_agent_pay_funnel_daily_dip.sql`。

**检索自测**：`python3 scripts/lookup.py '词'`，改术语后逐个测默认路由。
