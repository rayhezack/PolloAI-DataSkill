--MaxCompute SQL
--********************************************************************--
-- 行为域付费墙事件事实（一行 = 一条付费墙相关埋点）
-- 目标表: dwd_pollo_behavior_paywall_event_dip（不带项目前缀：开发环境写 mc_dev，生产写 mc_prd）
-- 调度: 每日, ${p_date}=业务日; 依赖 mc_prd.ods_pollo_log_event_dip 当日分区、公共枚举映射表 dim_pollo_common_enum_map_nfn（11-24）
--
-- 支付链路的原子事件: 曝光、提交、发起、收银台、账单页点击, 以及 DA 计入曝光的 Web 账单页 / 定价页浏览。
--   现行订阅 base DWD 只有曝光事件, 提交类事件只在 ODS（《分析需求清单》P3 缺口）; 本表一次补齐并解析常用属性。
-- 事件与步骤（10-19 实查事件与属性）:
--   EXPOSE    sub_start（Web 付费墙, 带 sub_start_id）、sub_start_expose（App, 带 sub_start_id 约 94%~99%）
--   PAGE      page_view 且 page_name IN (account/billing, pricing)（DA 计入曝光, 仓库现行不计; 由下游按口径取舍）
--   SUBMIT    sub_submit（两端, 带 prebook_id, Web 带 sub_start_id）
--   BILLING   refresh_billing_click（Web 账单页, 无 sub_start_id / prebook_id）
--   INITIATE  sub_Initiate（App 发起商店支付, 带 prebook_id、结果）
--   CART      sub_cart_load_result（Web 收银台加载, 带 prebook_id、结果）
-- 分区 = ODS 分区日（0801 起为接收日）; event_date 另存事件日, 下游按事件日归属。
-- 11-24 Web 子端 web_client_type（SSOT R36, TAPD 1015650）: 逐事件判, 原值转码只查映射表, 判定顺序与两张日活 DWD 同一段写法。
-- 11-25 Agent 付费墙曝光 is_agent_expose（SSOT R40, Ray《Agent 数据基建：数仓表设计》参考 SQL agent_exposure 原样）:
--   App（端不是 WEB, 含 UNKNOWN）: sub_start_expose 且 sub_feature_code = ai_agent; Web: sub_start 且 page_name = agent,
--   或 page_view 且 page_name 为 account/billing、pricing 且 referrer_page_name = agent。只在本表判定, 订单来源证据与漏斗汇总读它。
--
-- DDL:
-- CREATE TABLE IF NOT EXISTS dwd_pollo_behavior_paywall_event_dip (
--   event_record_id               STRING     COMMENT '埋点记录ID(主键; 11-12 由 record_id 改名, 列名字典)',
--   etl_time                      TIMESTAMP  COMMENT 'ETL写入时间',
--   event_id                      STRING     COMMENT '事件原值',
--   event_step                    STRING     COMMENT '链路步骤: EXPOSE|PAGE|SUBMIT|BILLING|INITIATE|CART',
--   event_time                    DATETIME   COMMENT '事件时间',
--   event_date                    STRING     COMMENT '事件日 yyyymmdd',
--   uid                           STRING     COMMENT '登录用户ID(去空格, 空为NULL)',
--   anon_id                       STRING     COMMENT '访客ID(去空格; null/undefined/空为NULL)',
--   device_id                     STRING     COMMENT '设备ID',
--   platform_type                 STRING     COMMENT '端: WEB|IOS|ANDROID; 空为 UNKNOWN, 其他有值为 OTHER(10-30)',
--   platform_group                STRING     COMMENT '端组: WEB|APP(IOS/ANDROID)|OTHER|UNKNOWN',
--   page_name                     STRING     COMMENT '页面名',
--   sub_start_id                  STRING     COMMENT '付费墙会话ID(曝光、Web 提交带)',
--   prebook_id                    STRING     COMMENT '下单预约ID(提交、发起、收银台带; 网页订单可按它关联)',
--   sub_type                      STRING     COMMENT '订阅类型属性(subscription/upgrade/credits 等)',
--   subscribe_scene               STRING     COMMENT '订阅场景(new/upgrade 等)',
--   sub_open_type                 STRING     COMMENT '打开方式(passive/active)',
--   widget_name                   STRING     COMMENT '弹窗/组件名',
--   source_module                 STRING     COMMENT '来源模块',
--   source_function               STRING     COMMENT '来源功能(Ray 功能归因用; 9 月及以前多为空)',
--   default_plan_type             STRING     COMMENT '默认选中套餐',
--   plan_type                     STRING     COMMENT '提交的套餐档位(sub_plan_type)',
--   plan_period_type              STRING     COMMENT '提交的套餐周期(sub_plan_period_type)',
--   payment_channel               STRING     COMMENT '支付渠道(payment_channel, 无则 sub_payment_methods), 小写',
--   button_name                   STRING     COMMENT '按钮名',
--   result                        STRING     COMMENT '结果(发起 / 收银台: success/fail 等)',
--   failure_reason                STRING     COMMENT '失败原因',
--   usd_price                     DECIMAL(18,4) COMMENT '提交套餐美元价(sub_usd_price, 埋点上报值, 仅参考)',
--   referrer_createflow_form_id   STRING     COMMENT '来源创作表单ID(从创作页弹出的付费墙)',
--   referrer_createflow_id        STRING     COMMENT '来源创作流程ID',
--   referrer_form_type            STRING     COMMENT '来源表单类型',
--   referrer_page_name            STRING     COMMENT '来源页面',
--   properties                    STRING     COMMENT '属性原文(备查)',
--   sub_passive_reason            STRING     COMMENT '被动弹出原因(sub_passive_reason, 小写; 仅曝光且被动时有值): insufficient_credits|insufficient_permission|product_design; App 的 insufficient_entitlement 统一为 insufficient_permission(Ray/Joe 10-28 定); 10-28 新增',
--   web_client_type               STRING     COMMENT 'Web 子端(11-24 新增, R36): PC|H5|MCP|NA(端不是 WEB)|UNKNOWN|OTHER; 埋点 client_type 经映射表转码, 11-05 前按机型 / 系统近似',
--   sub_feature_code              STRING     COMMENT 'App 付费墙来源功能码(properties.sub_feature_code, 去空格); 无为NULL(11-25 新增)',
--   is_agent_expose               INT        COMMENT '1-是|0-否；Agent 付费墙曝光(SSOT R40): App sub_start_expose 且 sub_feature_code = ai_agent; Web sub_start 且 page_name = agent, 或从 agent 页跳到账单 / 定价页的 page_view(11-25 新增)'
-- )
-- COMMENT '行为域付费墙事件事实: 一行=一条付费墙相关埋点; 曝光/提交/发起/收银台/账单页点击/账单定价页浏览'
-- PARTITIONED BY (p_date STRING COMMENT 'ODS 分区日 yyyymmdd(0801 起为接收日)')
-- LIFECYCLE 3650;
--********************************************************************--
SET odps.sql.hive.compatible = true
;

INSERT OVERWRITE TABLE dwd_pollo_behavior_paywall_event_dip PARTITION (p_date = '${p_date}')
WITH wct_map AS
(   -- 11-24 R36: Web 子端映射（原值已小写去空格）
    SELECT  source_system, source_value, code
    FROM    dim_pollo_common_enum_map_nfn
    WHERE   enum_type = 'WEB_CLIENT_TYPE'
)
SELECT  /*+ MAPJOIN(mc, mm, mo) */
        e.record_id AS event_record_id
        ,CURRENT_TIMESTAMP() AS etl_time
        ,event_id
        ,CASE   WHEN event_id IN ('sub_start','sub_start_expose') THEN 'EXPOSE'
                WHEN event_id = 'page_view' THEN 'PAGE'
                WHEN event_id = 'sub_submit' THEN 'SUBMIT'
                WHEN event_id = 'refresh_billing_click' THEN 'BILLING'
                WHEN event_id = 'sub_Initiate' THEN 'INITIATE'
                WHEN event_id = 'sub_cart_load_result' THEN 'CART'
        END AS event_step
        ,CAST(event_time AS DATETIME) AS event_time
        ,TO_CHAR(event_time,'yyyymmdd') AS event_date
        ,NULLIF(TRIM(uid),'') AS uid
        ,IF(LOWER(TRIM(anon_id)) IN ('','null','undefined'),NULL,TRIM(anon_id)) AS anon_id
        ,NULLIF(TRIM(device_id),'') AS device_id
        ,CASE WHEN NULLIF(UPPER(TRIM(platform_type)),'') IS NULL THEN 'UNKNOWN' WHEN UPPER(TRIM(platform_type)) IN ('WEB','IOS','ANDROID') THEN UPPER(TRIM(platform_type)) ELSE 'OTHER' END AS platform_type   -- 10-30 端: 空为 UNKNOWN, 不在码表为 OTHER
        ,CASE WHEN NULLIF(UPPER(TRIM(platform_type)),'') IS NULL THEN 'UNKNOWN' WHEN UPPER(TRIM(platform_type)) = 'WEB' THEN 'WEB' WHEN UPPER(TRIM(platform_type)) IN ('IOS','ANDROID') THEN 'APP' ELSE 'OTHER' END AS platform_group
        ,page_name
        ,NULLIF(GET_JSON_OBJECT(properties,'$.sub_start_id'),'') AS sub_start_id
        ,NULLIF(GET_JSON_OBJECT(properties,'$.prebook_id'),'') AS prebook_id
        ,GET_JSON_OBJECT(properties,'$.sub_type') AS sub_type
        ,GET_JSON_OBJECT(properties,'$.subscribe_scene') AS subscribe_scene
        ,GET_JSON_OBJECT(properties,'$.sub_open_type') AS sub_open_type
        ,GET_JSON_OBJECT(properties,'$.widget_name') AS widget_name
        ,GET_JSON_OBJECT(properties,'$.source_module') AS source_module
        ,GET_JSON_OBJECT(properties,'$.source_function') AS source_function
        ,GET_JSON_OBJECT(properties,'$.default_plan_type') AS default_plan_type
        ,GET_JSON_OBJECT(properties,'$.sub_plan_type') AS plan_type
        ,GET_JSON_OBJECT(properties,'$.sub_plan_period_type') AS plan_period_type
        ,LOWER(COALESCE(GET_JSON_OBJECT(properties,'$.payment_channel'),GET_JSON_OBJECT(properties,'$.sub_payment_methods'))) AS payment_channel
        ,GET_JSON_OBJECT(properties,'$.button_name') AS button_name
        ,COALESCE(GET_JSON_OBJECT(properties,'$.sub_Initiate_result'),GET_JSON_OBJECT(properties,'$.result')) AS result
        ,GET_JSON_OBJECT(properties,'$.sub_Initiate_failure_reason') AS failure_reason
        ,CAST(GET_JSON_OBJECT(properties,'$.sub_usd_price') AS DECIMAL(18,4)) AS usd_price
        ,NULLIF(GET_JSON_OBJECT(properties,'$.referrer_createflow_form_id'),'') AS referrer_createflow_form_id
        ,NULLIF(GET_JSON_OBJECT(properties,'$.referrer_createflow_id'),'') AS referrer_createflow_id
        ,GET_JSON_OBJECT(properties,'$.referrer_form_type') AS referrer_form_type
        ,GET_JSON_OBJECT(properties,'$.referrer_page_name') AS referrer_page_name
        ,properties
        ,CASE   WHEN LOWER(TRIM(GET_JSON_OBJECT(properties,'$.sub_passive_reason'))) = 'insufficient_entitlement' THEN 'insufficient_permission' -- App 叫法, 10-28 Ray / Joe 定统一
                ELSE NULLIF(LOWER(TRIM(GET_JSON_OBJECT(properties,'$.sub_passive_reason'))),'')
        END AS sub_passive_reason
        ,CASE   WHEN COALESCE(UPPER(TRIM(e.platform_type)),'') <> 'WEB' THEN 'NA'
                WHEN NULLIF(LOWER(TRIM(e.client_type)),'') IS NOT NULL THEN COALESCE(mc.code,'OTHER')
                WHEN mm.code IS NOT NULL THEN mm.code
                WHEN NULLIF(LOWER(TRIM(e.os)),'') IS NULL THEN 'UNKNOWN'
                ELSE COALESCE(mo.code,'OTHER')
        END AS web_client_type   -- 11-24 R36 Web 子端（判定顺序同两张日活 DWD）
        ,NULLIF(TRIM(GET_JSON_OBJECT(properties,'$.sub_feature_code')),'') AS sub_feature_code
        ,CASE   WHEN COALESCE(UPPER(TRIM(e.platform_type)),'') <> 'WEB'
                     AND event_id = 'sub_start_expose' AND GET_JSON_OBJECT(properties,'$.sub_feature_code') = 'ai_agent' THEN 1
                WHEN UPPER(TRIM(e.platform_type)) = 'WEB' AND event_id = 'sub_start' AND page_name = 'agent' THEN 1
                WHEN UPPER(TRIM(e.platform_type)) = 'WEB' AND event_id = 'page_view' AND page_name IN ('account/billing','pricing')
                     AND GET_JSON_OBJECT(properties,'$.referrer_page_name') = 'agent' THEN 1
                ELSE 0
        END AS is_agent_expose   -- 11-25 R40 Agent 付费墙曝光
FROM    mc_prd.ods_pollo_log_event_dip e
LEFT JOIN wct_map mc ON mc.source_system = 'TRACKING_CLIENT_TYPE' AND NULLIF(LOWER(TRIM(e.client_type)),'') = mc.source_value
LEFT JOIN wct_map mm ON mm.source_system = 'TRACKING_MODEL' AND NULLIF(LOWER(TRIM(e.model)),'') = mm.source_value
LEFT JOIN wct_map mo ON mo.source_system = 'TRACKING_OS' AND NULLIF(LOWER(TRIM(e.os)),'') = mo.source_value
WHERE   e.p_date = '${p_date}'
AND     (
            event_id IN ('sub_start','sub_start_expose','sub_submit','refresh_billing_click','sub_Initiate','sub_cart_load_result')
            OR (event_id = 'page_view' AND page_name IN ('account/billing','pricing'))
        )
;
