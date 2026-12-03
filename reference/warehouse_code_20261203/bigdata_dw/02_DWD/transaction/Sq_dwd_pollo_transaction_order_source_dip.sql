--MaxCompute SQL
--********************************************************************--
-- 交易域订单来源证据事实（一行 = 一笔主动付费订单）
-- 目标表: dwd_pollo_transaction_order_source_dip（不带项目前缀：开发环境写 mc_dev，生产写 mc_prd）
-- 调度: 每日, ${p_date}=业务日（支付日）; 只写 p（证据只看支付前的数据, 之后不变）;
--       依赖 dwd_pollo_transaction_order_dip 当日分区、dim_pollo_transaction_pay_type_nfn、
--       dwd_pollo_behavior_paywall_event_dip [p-30, p]、dwd_pollo_creation_form_submit_dip [p-30, p]
--
-- GMV 归因（Ray《GMV 收入下钻与创作链路》, R20）的「直接归因证据」只在本表判定, 订单归因桥接表 dws_pollo_transaction_order_attribution_dip
--   读本表; 排查「这单为什么归到这个功能」看本表即可（命中哪条埋点、什么端、离支付多久）。10-28 由订单归因 ADS 拆出（数仓分层: 证据事实 → 桥接表 → 应用汇总）。
-- 订单范围: 订单事实有效实付（is_valid_order = 1 且 is_paid_amount = 1）且收入类别为主动付费 ACTIVE_PAYMENT（支付类型字典 R21）;
--   直接归因只对主动付费, 自动续订 / API 不进本表。
-- 证据 1 来源功能事件 source_*: 同一用户支付前 30 天内（含支付时刻）最近一条带来源功能码的付费墙曝光 / 账单定价页事件（event_step EXPOSE / PAGE）;
--   按端分开（10-28 Ray 答复）: Web 订单只看 Web 事件、功能码取 source_function; App 订单（iOS / Android）只看 App 事件、功能码取 sub_feature_code
--   （App 付费墙没有 source_function; 10-29 Ray / Joe 定 App 用 sub_feature_code）。功能码类型记在 source_code_source, 映射功能名时按它查功能维。
-- 证据 2 最近提交 submit_*: 同一用户支付前 30 天内最近一次关到任务的 Web 表单提交（同 Ray 原 SQL 只取 Web）; 不参与归因, 供参考与排查。
-- 功能名不在本表映射（同一信息只存一列）: 来源功能原值 → 统一功能名在入口 / 功能维 dim_pollo_creation_entry_dfp（code_source = SOURCE_FUNCTION）。
-- 证据 3 Agent 订单归因（11-25, SSOT R40, Ray《Agent 数据基建：数仓表设计》参考 SQL agent_payment 原样, 11-12~11-18 两端逐日对平）:
--   取同一用户、同端（Web 订单看 Web 事件, 其余订单看非 Web 事件）、支付日当天（事件日 = 接收日 = 支付日）、不晚于支付时刻的全部提交
--   （付费墙事件 SUBMIT / BILLING, 按 时刻 × sub_start_id 去重）, 只看最晚的那一刻; 这一刻的每条提交都能按 sub_start_id 连到同一用户、同端、
--   当天、曝光时间不晚于提交的 Agent 付费墙曝光（付费墙事件 is_agent_expose = 1, 同一 sub_start_id 取最早曝光）才算 Agent 归因;
--   同一时刻混有非 Agent 提交、或没有 sub_start_id 的提交（如账单页点击）, 不归因。宁可低估不高估（Ray 定）。
--
-- DDL:
-- CREATE TABLE IF NOT EXISTS dwd_pollo_transaction_order_source_dip (
--   payment_id                    STRING     COMMENT '支付记录ID(主键, 订单事实)',
--   etl_time                      TIMESTAMP  COMMENT 'ETL写入时间',
--   user_id                       STRING     COMMENT '用户ID',
--   pay_time                      DATETIME   COMMENT '支付时间(订单事实, 北京时间)',
--   pay_platform                  STRING     COMMENT '付费端: WEB|IOS|ANDROID|UNKNOWN(订单事实 R04)',
--   is_source_matched             INT        COMMENT '1-是|0-否；支付前 30 天内同端有带来源功能的付费墙事件',
--   source_record_id              STRING     COMMENT '命中的付费墙事件埋点记录ID(付费墙事件事实主键); 未命中为NULL',
--   source_event_time             DATETIME   COMMENT '命中事件时间; 未命中为NULL',
--   source_event_step             STRING     COMMENT '命中事件链路步骤: EXPOSE|PAGE; 未命中为NULL',
--   source_platform_type          STRING     COMMENT '命中事件端: WEB|IOS|ANDROID; 未命中为NULL',
--   source_function               STRING     COMMENT '命中事件的来源功能码原值(去空格): Web 为 source_function, App 为 sub_feature_code(10-29 起); 未命中为NULL',
--   source_gap_minutes            BIGINT     COMMENT '命中事件距支付分钟数; 未命中为NULL',
--   is_submit_matched             INT        COMMENT '1-是|0-否；支付前 30 天内有关到任务的 Web 表单提交',
--   submit_form_id                STRING     COMMENT '最近一次提交的表单ID(createflow_form_id); 未命中为NULL',
--   submit_time                   DATETIME   COMMENT '最近一次提交时间; 未命中为NULL',
--   submit_form_type              STRING     COMMENT '最近一次提交的表单类型原值; 未命中为NULL',
--   submit_task_record_id         STRING     COMMENT '最近一次提交关到的任务ID(record_id); 未命中为NULL',
--   submit_gap_minutes            BIGINT     COMMENT '最近一次提交距支付分钟数; 未命中为NULL',
--   source_code_source            STRING     COMMENT '来源功能码类型(对应入口 / 功能维 code_source): SOURCE_FUNCTION(Web)|SUB_FEATURE_CODE(App); 未命中为NULL; 10-29 新增',
--   agent_last_submit_time        DATETIME   COMMENT 'Agent 归因: 支付日当天、支付前同端最近一次付费墙提交时间(sub_submit / refresh_billing_click); 无提交为NULL(11-25 新增)',
--   agent_last_submit_cnt         BIGINT     COMMENT 'Agent 归因: 最近一次提交时刻的提交条数(按 sub_start_id 去重); 无提交为 0(11-25 新增)',
--   is_agent_attributed           INT        COMMENT '1-是|0-否；Agent 归因订单(SSOT R40): 最近一次提交时刻的每条提交都能按 sub_start_id 连到当天、不晚于提交的 Agent 付费墙曝光(11-25 新增)',
--   agent_expose_page             STRING     COMMENT 'Agent 归因订单所连曝光的页面名原值(App 区分新版 agentV2Chat / 旧版 aiAgentChat / 积分包页等; 多条取最早曝光); 非 Agent 归因为NULL(11-25 新增)'
-- )
-- COMMENT '交易域订单来源证据事实: 一行=一笔主动付费订单; 支付前 30 天同端最近来源功能事件、最近关到任务的 Web 提交(GMV 归因 R20 直接归因证据)'
-- PARTITIONED BY (p_date STRING COMMENT '支付日 yyyymmdd')
-- LIFECYCLE 3650;
--********************************************************************--
SET odps.sql.hive.compatible = true
;

INSERT OVERWRITE TABLE dwd_pollo_transaction_order_source_dip PARTITION (p_date = '${p_date}')
WITH o AS
(
    SELECT  o.payment_id, CAST(o.user_id AS STRING) AS user_id, o.pay_time, o.pay_platform
    FROM    dwd_pollo_transaction_order_dip o
    JOIN    dim_pollo_transaction_pay_type_nfn d
    ON      o.pay_type = d.pay_type
    WHERE   o.p_date = '${p_date}'
    AND     o.is_valid_order = 1
    AND     o.is_paid_amount = 1
    AND     d.revenue_category = 'ACTIVE_PAYMENT'
)
,src AS
(   -- 支付前 30 天内同端最近一条带来源功能码的付费墙事件（Web: source_function, App: sub_feature_code）
    SELECT  payment_id, event_record_id, event_time, event_step, platform_type, source_function, code_source, pay_time
    FROM    (
                SELECT  o.payment_id, o.pay_time, e.event_record_id, e.event_time, e.event_step, e.platform_type, e.source_function, e.code_source
                        ,ROW_NUMBER() OVER (PARTITION BY o.payment_id ORDER BY e.event_time DESC, e.event_record_id DESC) AS rn
                FROM    o
                JOIN    (
                            SELECT  event_record_id, uid, event_time, event_step, platform_type, source_function, code_source
                            FROM    (
                                        SELECT  event_record_id, uid, event_time, event_step, platform_type
                                                ,IF(platform_type = 'WEB',NULLIF(TRIM(source_function),''),NULLIF(TRIM(GET_JSON_OBJECT(properties,'$.sub_feature_code')),'')) AS source_function
                                                ,IF(platform_type = 'WEB','SOURCE_FUNCTION','SUB_FEATURE_CODE') AS code_source
                                        FROM    dwd_pollo_behavior_paywall_event_dip
                                        WHERE   p_date BETWEEN TO_CHAR(DATEADD(TO_DATE('${p_date}','yyyymmdd'),-30,'dd'),'yyyymmdd') AND '${p_date}'
                                        AND     event_step IN ('EXPOSE','PAGE')
                                        AND     uid IS NOT NULL
                                    ) t
                            WHERE   source_function IS NOT NULL
                        ) e
                ON      o.user_id = e.uid
                WHERE   e.event_time <= o.pay_time
                AND     e.event_time >= DATEADD(o.pay_time,-30,'dd')
                AND     (   (o.pay_platform = 'WEB' AND e.platform_type = 'WEB')
                         OR (o.pay_platform IN ('IOS','ANDROID') AND e.platform_type IN ('IOS','ANDROID')))
            ) x
    WHERE   rn = 1
)
,ag_sub AS
(   -- 11-25 R40: 支付日当天的付费墙提交（不分场景, 非 Agent 提交也参与「最近一次」比较）
    SELECT  DISTINCT uid, IF(platform_type = 'WEB',1,0) AS is_web, event_time AS submit_time, sub_start_id
    FROM    dwd_pollo_behavior_paywall_event_dip
    WHERE   p_date = '${p_date}'
    AND     event_date = '${p_date}'
    AND     event_step IN ('SUBMIT','BILLING')
    AND     uid IS NOT NULL
)
,ag_exp AS
(   -- 11-25 R40: 支付日当天的 Agent 付费墙曝光, 同一用户同端同 sub_start_id 取最早一条
    SELECT  uid, is_web, sub_start_id, expose_time, page_name
    FROM    (
                SELECT  uid, IF(platform_type = 'WEB',1,0) AS is_web, sub_start_id, event_time AS expose_time, page_name
                        ,ROW_NUMBER() OVER (PARTITION BY uid, IF(platform_type = 'WEB',1,0), sub_start_id ORDER BY event_time, event_record_id) AS rn
                FROM    dwd_pollo_behavior_paywall_event_dip
                WHERE   p_date = '${p_date}'
                AND     event_date = '${p_date}'
                AND     is_agent_expose = 1
                AND     uid IS NOT NULL
                AND     sub_start_id IS NOT NULL
            ) x
    WHERE   rn = 1
)
,ag_ps AS
(   -- 每笔订单: 同端、支付前的当天提交, 标出最近一次提交时刻
    SELECT  o.payment_id, s.uid, s.is_web, s.submit_time, s.sub_start_id
            ,MAX(s.submit_time) OVER (PARTITION BY o.payment_id) AS last_submit_time
    FROM    o
    JOIN    ag_sub s
    ON      o.user_id = s.uid
    AND     IF(o.pay_platform = 'WEB',1,0) = s.is_web
    WHERE   s.submit_time <= o.pay_time
)
,ag AS
(
    SELECT  p.payment_id
            ,MAX(p.last_submit_time) AS last_submit_time
            ,COUNT(*) AS last_submit_cnt
            ,IF(COUNT(*) = SUM(IF(e.expose_time <= p.submit_time,1,0)),1,0) AS is_agent_attributed
            ,MIN_BY(e.page_name,e.expose_time) AS expose_page
    FROM    ag_ps p
    LEFT JOIN ag_exp e
    ON      p.uid = e.uid AND p.is_web = e.is_web AND p.sub_start_id = e.sub_start_id
    WHERE   p.submit_time = p.last_submit_time
    GROUP BY p.payment_id
)
,sub AS
(   -- 支付前 30 天内最近一次关到任务的 Web 提交
    SELECT  payment_id, createflow_form_id, event_time, form_type, matched_record_id, pay_time
    FROM    (
                SELECT  o.payment_id, o.pay_time, f.createflow_form_id, f.event_time, NULLIF(TRIM(f.form_type),'') AS form_type, f.matched_record_id
                        ,ROW_NUMBER() OVER (PARTITION BY o.payment_id ORDER BY f.event_time DESC, f.createflow_form_id DESC) AS rn
                FROM    o
                JOIN    (
                            SELECT  createflow_form_id, uid, event_time, form_type, matched_record_id
                            FROM    dwd_pollo_creation_form_submit_dip
                            WHERE   p_date BETWEEN TO_CHAR(DATEADD(TO_DATE('${p_date}','yyyymmdd'),-30,'dd'),'yyyymmdd') AND '${p_date}'
                            AND     is_task_matched = 1
                            AND     platform_type = 'WEB'
                        ) f
                ON      o.user_id = f.uid
                WHERE   f.event_time <= o.pay_time
                AND     f.event_time >= DATEADD(o.pay_time,-30,'dd')
            ) x
    WHERE   rn = 1
)
SELECT  o.payment_id
        ,CURRENT_TIMESTAMP() AS etl_time
        ,o.user_id
        ,o.pay_time
        ,o.pay_platform
        ,IF(s.payment_id IS NULL,0,1) AS is_source_matched
        ,s.event_record_id AS source_record_id   -- 列名 P2 改 source_event_record_id（列名字典第四节）
        ,s.event_time AS source_event_time
        ,s.event_step AS source_event_step
        ,s.platform_type AS source_platform_type
        ,s.source_function
        ,DATEDIFF(o.pay_time,s.event_time,'mi') AS source_gap_minutes
        ,IF(f.payment_id IS NULL,0,1) AS is_submit_matched
        ,f.createflow_form_id AS submit_form_id
        ,f.event_time AS submit_time
        ,f.form_type AS submit_form_type
        ,f.matched_record_id AS submit_task_record_id
        ,DATEDIFF(o.pay_time,f.event_time,'mi') AS submit_gap_minutes
        ,s.code_source AS source_code_source
        ,g.last_submit_time AS agent_last_submit_time
        ,COALESCE(g.last_submit_cnt,0) AS agent_last_submit_cnt
        ,COALESCE(g.is_agent_attributed,0) AS is_agent_attributed
        ,IF(g.is_agent_attributed = 1,g.expose_page,NULL) AS agent_expose_page
FROM    o
LEFT JOIN src s ON o.payment_id = s.payment_id
LEFT JOIN sub f ON o.payment_id = f.payment_id
LEFT JOIN ag g ON o.payment_id = g.payment_id
;
