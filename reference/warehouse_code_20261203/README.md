# 数仓生产代码快照（2026-12-03）

来源：数仓仓库 CNB `awesomeaicode/pollo/bigdata_etl`，main 分支，2026-12-03 拉取（合并请求 #669 之后）。只读参考，不在这里修改；以数仓仓库为准。

收录 Agent 支付漏斗日报 `ads_pollo_transaction_agent_pay_funnel_daily_dip` 链路上的 11 个文件，供评审 [Agent 支付日报生产口径](../../review/Section15_Agent支付日报生产口径.md) 时对照代码：

| 层 | 文件 | 产出的表 |
|---|---|---|
| 应用 | `bigdata_dw/04_ADS/支付链路/Sq_ads_pollo_transaction_agent_pay_funnel_daily_dip.sql` | Agent 支付漏斗日报 |
| 汇总 | `bigdata_dw/03_DWS/transaction/Sq_dws_pollo_transaction_user_funnel_daily_dip.sql` | 用户支付漏斗日汇总 |
| 汇总 | `bigdata_dw/03_DWS/user/Sq_dws_pollo_user_paid_status_daily_dip.sql` | 用户付费状态日汇总（订阅状态） |
| 汇总 | `bigdata_dw/03_DWS/creation/Sq_dws_pollo_creation_user_agent_first_use_dfp.sql` | Agent 首次使用日快照（Agent 新老） |
| 明细 | `bigdata_dw/02_DWD/transaction/Sq_dwd_pollo_transaction_order_source_dip.sql` | 订单来源证据（Agent 归因） |
| 明细 | `bigdata_dw/02_DWD/transaction/Sq_dwd_pollo_transaction_order_dip.sql` | 订单事实 |
| 明细 | `bigdata_dw/02_DWD/behavior/Sq_dwd_pollo_behavior_paywall_event_dip.sql` | 付费墙事件事实（Agent 曝光） |
| 明细 | `bigdata_dw/02_DWD/behavior/Sq_dwd_pollo_behavior_agent_visit_dip.sql` | Agent 页面访问事实 |
| 明细 | `bigdata_dw/02_DWD/behavior/Sq_dwd_pollo_behavior_user_active_dip.sql` | 登录用户日活事实 |
| 维度 | `bigdata_dw/01_DIM/Sq_dim_pollo_user_account_dfp.sql` | 账号维（内部账号） |
| 维度 | `bigdata_dw/01_DIM/Sq_dim_pollo_transaction_pay_type_nfn.sql` | 支付类型字典（主动付费） |
