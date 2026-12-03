# 分析工具：两期对比的拆解

状态：大盘两条链（公式、取数模板、`run_chain.py`、`chains.yaml`）与两个标准分组拆解模板均为 pilot（DS 2026-12-03 确认）；Agent 两条链只登记公式（Agent 数据基建未完成）。

用来回答「某个指标为什么涨 / 跌、哪个环节或哪类贡献最大」。三种方法都是基准期对比分析期，输出表格格式固定，见 `L3_analysis_patterns.md`「输出格式」。拆解只解释算术变化，不证明因果；不同人群或时间轴的贡献不能相加。

| 方法 | 用在哪 | 工具 |
|---|---|---|
| LMDI 链路拆解 | 目标能严格写成乘法链（标准链路见 `chains.yaml`） | `python3 analysis/run_chain.py <链路> --base … --current …` |
| 维度下钻 | 可加的量（GMV、订单数）按维度拆 | `python3 scripts/decompose.py drilldown <csv>` |
| 两因子 Shapley | 率类指标按分组拆成效率（组内率）和结构（占比） | `python3 scripts/decompose.py shapley <csv>` |

## 标准链路（`chains.yaml`）

| 链路 | 公式 | 状态 |
|---|---|---|
| 大盘主动付费GMV | 主动付费GMV = 登录访问UV × 付费墙曝光率 × 付费墙提交率 × 提交支付率 × 客单价 | 模板已生产实跑，Web / App / 总体 |
| 自动续费GMV | 自动续费GMV = 到期用户数 × 续订率（UV 口径） × 续订客单价；默认 7 日窗口（DS 2026-12-03），当日窗口用 `--window same_day` | 模板已生产实跑，Web / App / 总体 |
| Agent 成功创作用户数 | 登录访问UV × Agent 访问率 × 发消息率 × 生成发起率 × 生成成功率 | 只有公式 |
| Agent 归因订单金额 | 登录访问UV × Agent 访问率 × 付费墙曝光率 × 付费墙提交率 × 提交后支付率 × 客单价 | 只有公式 |

每条链的每一环 = 明细列 ÷ 明细列，后一环的分母就是前一环的分子，连乘严格等于目标；工具会校验还原误差，还原不了就拒绝出表。两期都折成日均（多天为人日 ÷ 天数），基准期必须在分析期之前。

链里与指标卡的差异（DS 2026-12-03）：
- 主动付费GMV = 大盘支付GMV 剔除自动扣费和 API（订单表，新卡「主动付费GMV」）；提交支付率的分子和客单价的分母都用订单表的主动支付用户（新卡「主动支付用户数」），不用付费墙日表的支付字段——付费墙日表漏约 2% 的当天支付用户，已记数仓待办 DW-18。
- 付费墙曝光率的分母用登录访问UV（埋点 uid），卡片分母是付费墙登录DAU，两者同口径，2026-11 两周差 0.05%。
- 自动续费链按到期批次（续费表），只看自动扣费；默认 7 日窗口，只拆观察期已结束的到期日（最近 7 天的到期批次要等）。它与主动付费链时间轴不同，不能相加成大盘GMV。

## 标准分组拆解（`chains.yaml` 的 splits）

| 拆解 | 方法 | 说明 |
|---|---|---|
| 支付GMV 按交易类型 | 维度下钻 | 首订、自动续订、积分包、套餐升级等 8 类；Web / App / 总体各出一张，不做端 × 类型两层下钻（DS 2026-12-03） |
| 提交支付率按支付渠道 | 两因子 Shapley | 支付用户取订单表（整体率 = 主动付费链的提交支付率）；没有提交的支付用户单独一行「不经提交直接支付」记未归因，空渠道只留真正的提交（DS 2026-12-03）；Web、App 各自拆，不出总体 |

## 用法

```bash
python3 analysis/run_chain.py --list
python3 analysis/run_chain.py active_pay_gmv --base 20261116-20261122 --current 20261123-20261129
python3 analysis/run_chain.py auto_renew_gmv --base 20261109-20261115 --current 20261116-20261122 --ends 总体
python3 analysis/run_chain.py gmv_by_pay_type --base 20261116-20261122 --current 20261123-20261129
python3 analysis/run_chain.py submit_pay_by_channel --base 20261116-20261122 --current 20261123-20261129
```

维度下钻与 Shapley 的输入 CSV 列名见 `scripts/decompose.py` 文件头；下钻维度直接用库里的维度卡（端、交易类型、新老、国家分层等）。

## 校验

`python3 analysis/check_tools.py`（54 项）：DS 三张样图回测（下钻、Shapley 逐行复现；LMDI 样图显示值取整后连乘还原不了，必须拒绝）+ 两条链和两个分组拆解用已保存的生产结果复算 + 交叉核对（渠道 Shapley 整体率 = 主动付费链提交支付率；交易类型下钻剔除自动续订与 API = 主动付费GMV）+ 无分母组记未归因 + 7 日窗口未成熟时拒绝出表。改了 `decompose.py`、`run_chain.py` 或 `chains.yaml` 后都要跑。

## 文件

| 文件 | 说明 |
|---|---|
| `chains.yaml` | 标准链路：公式、因子、对应指标卡、与卡片的差异 |
| `sql/大盘主动付费链.sql`、`sql/自动续费链.sql` | 两条链的两期取数模板，按 Web / App / 总体（pilot） |
| `sql/支付GMV_交易类型.sql`、`sql/提交支付率_支付渠道.sql` | 两个标准分组拆解的两期取数模板（pilot） |
| `run_chain.py` | 执行模板、逐端出表：链路走 LMDI 并校验还原，分组拆解走下钻 / Shapley |
| `../scripts/decompose.py` | 三种方法的计算与固定输出格式 |
| `check_tools.py`、`backtests/` | 回归检查与样图回测输入 |
