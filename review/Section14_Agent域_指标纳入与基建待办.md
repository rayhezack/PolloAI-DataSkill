# Section 14：Agent 域——指标体系纳入知识库与基建待办

日期：2026-11-27。状态：**已评审通过；业务定义已纳入，数据基建待建设。**来源：飞书 [Pollo AI Agent 数据基建](https://bcn0tgplxp2e.feishu.cn/wiki/L2E9w8BfwiZklXk7UTDcOrvlnKc?from=from_copylink) 及原始完整上下文 `/Users/ray/Desktop/ClaudeCode完整任务上下文.md`。历史记录中的本地 Agent 镜像路径需重新确认，不作为生产依赖。

**核心结论：Agent 域现在纳入知识库的指标层，暂不指定生产表。等基建完成后，再把 `TBD` 替换为经过评审的表卡和 SQL。**

## 已纳入的业务结构

Agent 有两条北极星链路，共用 Agent 访问用户作为起点：

- **创作北极星：成功创作用户数（M-AGT-004）。** 拆为访问用户 → 发消息用户 → 生成发起用户 → 生成成功用户，分别对应 M-AGT-001、002、003、004 及转化率 M-AGT-005~007。
- **商业化北极星：Agent 归因 GMV（M-AGT-010）。** 拆为访问用户 → 付费墙触达 → 付费墙提交 → Agent 支付 GMV，并配套支付用户、订单、ARPPU、支付转化率和收入占比。

Agent 创作链路按用户×日统计主漏斗；会话采纳率按 session×生成日统计；订单归因按同端、同用户、同支付日、支付前最近一次订阅提交回连 Agent 曝光，不能把用户历史上曾进入 Agent 后的所有支付都算作 Agent 收入。

## 当前指标范围

[Agent 指标卡](../L2_metrics/agent.yaml)已收录 M-AGT-001~023，分为：

- 创作北极星及漏斗：访问用户、发消息用户、生成发起用户、生成成功用户及三段转化率。
- 支付北极星及漏斗：付费墙触达、付费墙提交、支付用户、支付订单、归因 GMV、触达率、支付转化率、ARPPU、收入占比。
- 质量、诊断与护栏：session 采纳率、生成失败任务、积分不足占比、生成任务时长 P90、单成功创作用户积分消耗。

当前所有 Agent 指标均为 `draft`，`table: TBD`，不作为现有取数口径。App/Web需要分端输出；`is_payer` 是分层维度，不默认过滤掉免费用户。

## 基建落地前的五项待确认

1. App Agent 是否只包含 ShowMaker（`agentV2Chat`），这会影响 App 访问用户、付费墙曝光和归因 GMV。
2. App/Web 下载埋点是否完整覆盖；未确认前，session 采纳率只能作为候选指标。
3. `delivery_role = 'final'` 是否稳定且历史完整，决定最终作品采纳率和中间作品下载占比能否上线。
4. 积分不足是否改为结构化事件；当前文案匹配只能作为临时识别。
5. 外部用户过滤规则是否继续使用参考 SQL 的邮箱域名和用户 ID 排除条件，需用真实数据复核。

这些问题统一登记为 OQ-24。来源表、字段和生产分区待基建文档落地后，再建立 T-013 之后的 Agent 表卡和 K-113 之后的执行模板；当前不把候选源表写成正式表卡。

## 评审结论

1. App Agent 包含新老架构，不只是有 ShowMaker
2. 下载埋点并不完整，当前只有Agent页面的下载埋点准确，但是用户在Pollo主页下载追踪不到。
3. 稳定且完整。
4. 当前已经有埋点能追踪弹窗的具体原因，已经结构化了。（DS 2026-12-01 补充埋点定义：Web `sub_start` 订阅弹窗曝光事件的 `sub_passive_reason='insufficient_credits'`，入口 `entry_name='insufficient_credits_modal'` 为“创作内积分不足触发”；Agent 用 `page_name='agent'` 限定，**不用 `source_function`**。）
5. 不要参考飞书里的SQL，这个排除规则和Web端统一。由于数据基建没做好，所以用的还是邮箱过滤规则。建议统一就行。

## 落地记录（2026-12-01）

| 问题 | 落地 |
|---|---|
| App 范围 | App Agent 包含新老架构，不只 ShowMaker（agentV2Chat）；M-AGT-001 及 App 付费墙/归因按全部 Agent 架构统计；GQ-036 改为直接说明 |
| 下载埋点 | 只有 Agent 页面内下载可追踪，Pollo 主页下载缺失；M-AGT-019 只能表示“Agent 页面内下载”的会话采纳率，会低估真实采纳，继续 draft；GQ-035 更新理由 |
| 最终产物 | `delivery_role='final'` 稳定且历史完整，可用于识别最终作品；GQ-037 改为直接说明 |
| 积分不足 | M-AGT-021 改用 Web `sub_start` 事件：`sub_open_type='passive'` 且 `sub_passive_reason='insufficient_credits'`，`page_name='agent'` 限定 Agent（不用 `source_function`）；`entry_name='insufficient_credits_modal'` 作交叉核对。不再用文案匹配。App 侧对应字段待确认 |
| Agent 页面识别（Web） | DS 提供参考 SQL：付费墙曝光 = `sub_start` 且 `page_name='agent'`，或 billing/pricing 页 `page_view` 且 `referrer_page_name='agent'`；提交 = `sub_submit`/`refresh_billing_click`，按同用户、同 `sub_start_id` 回连 Agent 曝光，提交不早于曝光和活跃、提交日=活跃日；非 Agent 提交也参与订单归因竞争。落到 M-AGT-011/012 |
| 内部用户 | 不用飞书参考 SQL 的邮箱域名/ID 名单；与 Web 端统一，按 T-009 `is_internal_user_da=1` 排除（同 M-USR-001） |

五项业务边界已全部回复；剩余的是数据基建本身：Agent 来源表、字段和生产分区仍为 TBD，指标继续 draft，不出生产数值。

## 交付边界

本次已完成业务指标卡和待办登记，没有执行 Agent 生产 SQL，也没有把候选来源表标成可用口径。下一步进入 R2 黄金问题集评审：先验证路由和回问行为，待基建有表后再补生产金标。
