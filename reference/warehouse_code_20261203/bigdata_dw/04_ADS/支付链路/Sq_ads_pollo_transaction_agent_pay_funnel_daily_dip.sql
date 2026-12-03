--MaxCompute SQL
--********************************************************************--
-- Agent 支付链路日报 ADS（一行 = 日 × 端组 × Agent 新老 × 订阅状态, 各维含「汇总」）
-- 目标表: ads_pollo_transaction_agent_pay_funnel_daily_dip（不带项目前缀：开发环境写 mc_dev，生产写 mc_prd）
-- 调度: 每日, ${p_date}=业务日; 只写 p; 依赖用户支付漏斗日汇总 dws_pollo_transaction_user_funnel_daily_dip、
--       用户付费状态日汇总 dws_pollo_user_paid_status_daily_dip、账号维 dim_pollo_user_account_dfp 的 p 分区、
--       订单来源证据 dwd_pollo_transaction_order_source_dip、订单事实 dwd_pollo_transaction_order_dip 的 p 分区、
--       Agent 用户首次使用日快照 dws_pollo_creation_user_agent_first_use_dfp 的 p 分区（11-30 起, 原读运行事实全部分区）
-- 分层例外（读 DWD）: Agent 归因订单只在订单来源证据判定（跨域归因工作流, 在交易域之后）, 支付漏斗日汇总在交易域、读它会让工作流成环,
--   所以本表直接读订单来源证据 + 订单事实, 按用户 × 端组汇总后与漏斗日汇总合并。
--
-- 需求: 孙文《Pollo AI Agent 数据基建》《数仓表设计》（11-20）应用层「ads_pollo_agent_pay_funnel_d」, 字段按其字段清单, 表名按仓库规范。
--   商业化北极星: 归因 GMV = Agent 访问用户 × 付费墙触达率 × 支付转化率 × ARPPU; 比率由本行原子字段计算, 看板做周 / 月汇总时先汇总原子字段再相除。
-- 口径:
--   - 用户 = 登录 uid（漏斗日汇总 key_type = UID）; 应用层默认只看有效数据: 剔除内部账号（账号维 is_internal_account 与 DA 规则
--     is_internal_user_da, 11-24 Ray 定, 同支付链路漏斗日报）。Ray 参考 SQL 的邮箱名单不再使用, 差异见交付说明
--   - 端组: WEB = 端 WEB; APP = 其余端（iOS / Android / 未知, 同 Ray 参考 SQL「platform_type <> web」）; 用户同日两端各计一次, 汇总行去重
--   - Agent 访问: 访问过 Agent 页面（Web agent; App 新版 agentV2Chat 或旧版 aiAgentChat 任一, App 范围待业务确认, 新旧两版另给两列）
--   - 曝光 / 提交: 漏斗日汇总的 Agent 列（R40）; 归因订单: 订单来源证据 is_agent_attributed（R40, 订单级归因, 只含主动付费,
--     与参考 SQL 11-12~11-18 逐日比只差 4 笔自动续订）, 金额取实收 amount_received_usd, 端组按支付端;
--     按归因曝光页拆: agent / agentV2Chat 新版, aiAgentChat 旧版, creditPacks 积分包页, 其余其他页面（页面分组只在本表）
--   - 全站 GMV / 订单: 有效订单（is_valid_order = 1 且有支付时间、全部支付类型）实收, 收入占比分母
--   - Agent 新老 agent_user_type: 用户首次在新版 Agent 发消息日（首次使用日快照, SSOT R46; 运行事实 V2、submit_type = MESSAGE 的最早提交日, 跨端）= 当日 NEW,
--     早于当日 OLD, 从未发过 NA（Ray: new / old / none）
--   - 订阅状态 sub_status: 用户付费状态日汇总当日 is_subscribed = 1 为 PAID（在效订阅, 含试用）, 否则 FREE（Ray 待确认「快照规则」, 先按在效订阅）
--   - 活跃 UV 只用于和参考 SQL 对账（日活 DWD 口径, 排除 MCP 调用与机器流量, 与参考 SQL「任一事件」略有差异）
-- 已知限制: 只写当天, 不回写。网关 ODS 按 updated_at 日增量同步, 跨零点结束的 run 次日才进来, 当天最后几分钟首次发消息的用户
--   在当天分区记 NA、之后不修正（11-27 实查 3 人, QA 11-30）; 回刷本表要先保证首次使用日快照（保留 35 天）有对应日期分区
-- 变更记录: 2026-11-25 初版。2026-11-30 首次发消息日改读首次使用日快照（R46, 规则收到一处, 输出逐行不变）。
--
-- DDL:
-- CREATE TABLE IF NOT EXISTS ads_pollo_transaction_agent_pay_funnel_daily_dip (
--   stat_date                     DATE           COMMENT '日期',
--   etl_time                      TIMESTAMP      COMMENT 'ETL写入时间',
--   platform_group                STRING         COMMENT '端组: WEB|APP|汇总',
--   agent_user_type               STRING         COMMENT 'Agent 新老: NEW 当日首次发消息|OLD 之前发过|NA 从未发过|汇总',
--   sub_status                    STRING         COMMENT '订阅状态: PAID 当日在效订阅(含试用)|FREE|汇总',
--   agent_visit_uv                BIGINT         COMMENT 'Agent 访问用户数(新旧版任一)',
--   agent_visit_v2_uv             BIGINT         COMMENT '新版 Agent 访问用户数(Web agent / App agentV2Chat)',
--   agent_visit_v1_uv             BIGINT         COMMENT '旧版 Agent 访问用户数(App aiAgentChat)',
--   active_uv                     BIGINT         COMMENT '全站登录活跃用户数(仅对账用)',
--   paywall_expose_uv             BIGINT         COMMENT 'Agent 付费墙曝光用户数',
--   paywall_submit_uv             BIGINT         COMMENT 'Agent 付费墙提交用户数(提交连到同日 Agent 曝光)',
--   agent_pay_uv                  BIGINT         COMMENT 'Agent 支付用户数(有 Agent 归因订单)',
--   agent_pay_order_cnt           BIGINT         COMMENT 'Agent 归因订单数',
--   agent_gmv_usd                 DECIMAL(18,4)  COMMENT 'Agent 归因 GMV 美元(实收, 不扣退款; 商业化北极星)',
--   agent_gmv_v2_usd              DECIMAL(18,4)  COMMENT '其中曝光页为新版 Agent',
--   agent_gmv_v1_usd              DECIMAL(18,4)  COMMENT '其中曝光页为旧版 Agent',
--   agent_gmv_credit_page_usd     DECIMAL(18,4)  COMMENT '其中曝光页为积分包页',
--   agent_gmv_other_page_usd      DECIMAL(18,4)  COMMENT '其中曝光页为其他页面',
--   site_pay_order_cnt            BIGINT         COMMENT '全站有效订单数',
--   site_gmv_usd                  DECIMAL(18,4)  COMMENT '全站有效订单实收美元',
--   paywall_reach_rate            DECIMAL(9,6)   COMMENT '付费墙触达率 = 曝光用户 / Agent 访问用户; 分母 0 为NULL',
--   submit_rate                   DECIMAL(9,6)   COMMENT '提交率 = 提交用户 / 曝光用户',
--   submit_to_pay_rate            DECIMAL(9,6)   COMMENT '提交后支付率 = 支付用户 / 提交用户',
--   pay_conv_rate                 DECIMAL(9,6)   COMMENT '支付转化率 = 支付用户 / 曝光用户',
--   arppu_usd                     DECIMAL(18,4)  COMMENT 'ARPPU = Agent 归因 GMV / 支付用户',
--   agent_gmv_share               DECIMAL(9,6)   COMMENT 'Agent 收入占比 = Agent 归因 GMV / 全站 GMV',
--   expose_visit_cover_rate       DECIMAL(9,6)   COMMENT '曝光用户访问覆盖率 = 曝光用户中访问过 Agent 页面的比例(数据质量监控)'
-- )
-- COMMENT 'Agent 支付链路日报: 日x端组xAgent新老x订阅状态; 访问→曝光→提交→支付 UV、Agent 归因 GMV 与收入占比'
-- PARTITIONED BY (p_date STRING COMMENT '日期 yyyymmdd')
-- LIFECYCLE 3650;
--********************************************************************--
SET odps.sql.hive.compatible = true
;

INSERT OVERWRITE TABLE ads_pollo_transaction_agent_pay_funnel_daily_dip PARTITION (p_date = '${p_date}')
WITH f AS
(   -- 用户 × 端组（同日多端合并到端组）
    SELECT  user_key AS uid
            ,IF(platform_type = 'WEB','WEB','APP') AS platform_group
            ,MAX(is_agent_visit) AS is_agent_visit
            ,MAX(is_agent_visit_v2) AS is_agent_visit_v2
            ,MAX(is_agent_visit_v1) AS is_agent_visit_v1
            ,MAX(is_visit) AS is_visit
            ,MAX(IF(agent_expose_cnt > 0,1,0)) AS is_expose
            ,MAX(is_agent_submit) AS is_submit
            ,SUM(valid_pay_cnt) AS site_cnt
            ,SUM(valid_pay_amount_received_usd) AS site_gmv
    FROM    dws_pollo_transaction_user_funnel_daily_dip
    WHERE   p_date = '${p_date}'
    AND     key_type = 'UID'
    AND     is_internal_account = 0
    AND     user_key NOT IN (SELECT user_id FROM dim_pollo_user_account_dfp WHERE p_date = '${p_date}' AND is_internal_user_da = 1 AND user_id IS NOT NULL)
    GROUP BY user_key, IF(platform_type = 'WEB','WEB','APP')
)
,ag AS
(   -- Agent 归因订单（订单来源证据, R40）, 用户 × 端组（按支付端）
    SELECT  o.user_id AS uid
            ,IF(UPPER(o.pay_platform) = 'WEB','WEB','APP') AS platform_group
            ,COUNT(*) AS agent_pay_cnt
            ,SUM(o.amount_received_usd) AS agent_gmv
            ,SUM(IF(s.agent_expose_page IN ('agent','agentV2Chat'),o.amount_received_usd,0)) AS agent_gmv_v2
            ,SUM(IF(s.agent_expose_page = 'aiAgentChat',o.amount_received_usd,0)) AS agent_gmv_v1
            ,SUM(IF(s.agent_expose_page = 'creditPacks',o.amount_received_usd,0)) AS agent_gmv_credit
            ,SUM(IF(COALESCE(s.agent_expose_page,'') NOT IN ('agent','agentV2Chat','aiAgentChat','creditPacks'),o.amount_received_usd,0)) AS agent_gmv_other
    FROM    dwd_pollo_transaction_order_source_dip s
    JOIN    dwd_pollo_transaction_order_dip o
    ON      s.payment_id = o.payment_id
    WHERE   s.p_date = '${p_date}'
    AND     o.p_date = '${p_date}'
    AND     s.is_agent_attributed = 1
    GROUP BY o.user_id, IF(UPPER(o.pay_platform) = 'WEB','WEB','APP')
)
,fm AS
(   -- 首次在新版 Agent 发消息日（SSOT R46）
    SELECT  user_id, TO_CHAR(first_msg_date,'yyyymmdd') AS first_msg_ymd
    FROM    dws_pollo_creation_user_agent_first_use_dfp
    WHERE   p_date = '${p_date}'
)
,u AS
(
    SELECT  f.*
            ,COALESCE(a.agent_pay_cnt,0) AS agent_pay_cnt, COALESCE(a.agent_gmv,0) AS agent_gmv, COALESCE(a.agent_gmv_v2,0) AS agent_gmv_v2
            ,COALESCE(a.agent_gmv_v1,0) AS agent_gmv_v1, COALESCE(a.agent_gmv_credit,0) AS agent_gmv_credit, COALESCE(a.agent_gmv_other,0) AS agent_gmv_other
            ,CASE WHEN m.first_msg_ymd = '${p_date}' THEN 'NEW' WHEN m.first_msg_ymd < '${p_date}' THEN 'OLD' ELSE 'NA' END AS agent_user_type
            ,IF(s.is_subscribed = 1,'PAID','FREE') AS sub_status
    FROM    f
    LEFT JOIN ag a ON f.uid = a.uid AND f.platform_group = a.platform_group
    LEFT JOIN fm m ON f.uid = m.user_id
    LEFT JOIN (SELECT uid, is_subscribed FROM dws_pollo_user_paid_status_daily_dip WHERE p_date = '${p_date}') s ON f.uid = s.uid
)
,g AS
(
    SELECT  COALESCE(platform_group,'汇总') AS platform_group
            ,COALESCE(agent_user_type,'汇总') AS agent_user_type
            ,COALESCE(sub_status,'汇总') AS sub_status
            ,COUNT(DISTINCT IF(is_agent_visit = 1,uid,NULL)) AS agent_visit_uv
            ,COUNT(DISTINCT IF(is_agent_visit_v2 = 1,uid,NULL)) AS agent_visit_v2_uv
            ,COUNT(DISTINCT IF(is_agent_visit_v1 = 1,uid,NULL)) AS agent_visit_v1_uv
            ,COUNT(DISTINCT IF(is_visit = 1,uid,NULL)) AS active_uv
            ,COUNT(DISTINCT IF(is_expose = 1,uid,NULL)) AS paywall_expose_uv
            ,COUNT(DISTINCT IF(is_submit = 1,uid,NULL)) AS paywall_submit_uv
            ,COUNT(DISTINCT IF(agent_pay_cnt > 0,uid,NULL)) AS agent_pay_uv
            ,SUM(agent_pay_cnt) AS agent_pay_order_cnt
            ,SUM(agent_gmv) AS agent_gmv_usd
            ,SUM(agent_gmv_v2) AS agent_gmv_v2_usd
            ,SUM(agent_gmv_v1) AS agent_gmv_v1_usd
            ,SUM(agent_gmv_credit) AS agent_gmv_credit_page_usd
            ,SUM(agent_gmv_other) AS agent_gmv_other_page_usd
            ,SUM(site_cnt) AS site_pay_order_cnt
            ,SUM(site_gmv) AS site_gmv_usd
            ,COUNT(DISTINCT IF(is_expose = 1 AND is_agent_visit = 1,uid,NULL)) AS expose_visit_uv
    FROM    u
    GROUP BY platform_group, agent_user_type, sub_status
    GROUPING SETS ((platform_group, agent_user_type, sub_status), (platform_group, agent_user_type), (platform_group, sub_status), (platform_group)
                  ,(agent_user_type, sub_status), (agent_user_type), (sub_status), ())
)
SELECT  TO_DATE('${p_date}','yyyymmdd') AS stat_date
        ,CURRENT_TIMESTAMP() AS etl_time
        ,platform_group
        ,agent_user_type
        ,sub_status
        ,agent_visit_uv
        ,agent_visit_v2_uv
        ,agent_visit_v1_uv
        ,active_uv
        ,paywall_expose_uv
        ,paywall_submit_uv
        ,agent_pay_uv
        ,agent_pay_order_cnt
        ,CAST(agent_gmv_usd AS DECIMAL(18,4)) AS agent_gmv_usd
        ,CAST(agent_gmv_v2_usd AS DECIMAL(18,4)) AS agent_gmv_v2_usd
        ,CAST(agent_gmv_v1_usd AS DECIMAL(18,4)) AS agent_gmv_v1_usd
        ,CAST(agent_gmv_credit_page_usd AS DECIMAL(18,4)) AS agent_gmv_credit_page_usd
        ,CAST(agent_gmv_other_page_usd AS DECIMAL(18,4)) AS agent_gmv_other_page_usd
        ,site_pay_order_cnt
        ,CAST(site_gmv_usd AS DECIMAL(18,4)) AS site_gmv_usd
        ,CAST(IF(agent_visit_uv > 0,paywall_expose_uv / agent_visit_uv,NULL) AS DECIMAL(9,6)) AS paywall_reach_rate
        ,CAST(IF(paywall_expose_uv > 0,paywall_submit_uv / paywall_expose_uv,NULL) AS DECIMAL(9,6)) AS submit_rate
        ,CAST(IF(paywall_submit_uv > 0,agent_pay_uv / paywall_submit_uv,NULL) AS DECIMAL(9,6)) AS submit_to_pay_rate
        ,CAST(IF(paywall_expose_uv > 0,agent_pay_uv / paywall_expose_uv,NULL) AS DECIMAL(9,6)) AS pay_conv_rate
        ,CAST(IF(agent_pay_uv > 0,agent_gmv_usd / agent_pay_uv,NULL) AS DECIMAL(18,4)) AS arppu_usd
        ,CAST(IF(site_gmv_usd > 0,agent_gmv_usd / site_gmv_usd,NULL) AS DECIMAL(9,6)) AS agent_gmv_share
        ,CAST(IF(paywall_expose_uv > 0,expose_visit_uv / paywall_expose_uv,NULL) AS DECIMAL(9,6)) AS expose_visit_cover_rate
FROM    g
;
