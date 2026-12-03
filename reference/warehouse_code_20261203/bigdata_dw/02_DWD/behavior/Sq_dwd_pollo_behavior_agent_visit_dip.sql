--MaxCompute SQL
--********************************************************************--
-- 行为域 Agent 页面访问事实（一行 = 登录用户 × 日 × 端 × Agent 页面）
-- 目标表: dwd_pollo_behavior_agent_visit_dip（不带项目前缀：开发环境写 mc_dev，生产写 mc_prd）
-- 调度: 每日, ${p_date}=业务日; 只写 p; 依赖 mc_prd.ods_pollo_log_event_dip 当日分区
--
-- Agent 访问用户是创作、支付两条 Agent 链路共用的漏斗起点（Ray《Agent 数据基建：数仓表设计》11-20「Agent 访问只在一处实现」）,
--   只在本表识别（SSOT R40）; Agent 支付 / 创作汇总都读本表。
-- 口径:
--   - 页面: Web page_name = agent; App page_name = agentV2Chat（新版 ShowMaker）或 aiAgentChat（旧版 Agent）。
--     App 只算新版还是两版都算待业务确认（Ray 待确认 1）, 本表按页面分行保留, 范围在汇总层组合
--   - 用户: 登录用户 uid（与订单 user_id 同一套 ID）; 没有 uid 的访客浏览不进本表（Ray 参考 SQL 同）
--   - 只取 ODS 分区 = p 且事件日 = p 的事件（与 Ray 参考 SQL 一致, 晚到的不计）
--   - 端: 埋点 platform_type 规范码 WEB / IOS / ANDROID（空为 UNKNOWN, 其他为 OTHER）
-- 变更记录: 2026-11-25 初版。
--
-- DDL:
-- CREATE TABLE IF NOT EXISTS dwd_pollo_behavior_agent_visit_dip (
--   uid                           STRING     COMMENT '登录用户ID',
--   etl_time                      TIMESTAMP  COMMENT 'ETL写入时间',
--   platform_type                 STRING     COMMENT '端: WEB|IOS|ANDROID|OTHER|UNKNOWN(码表 PLATFORM)',
--   page_name                     STRING     COMMENT 'Agent 页面名原值: agent(Web)|agentV2Chat(App 新版)|aiAgentChat(App 旧版)',
--   first_visit_time              DATETIME   COMMENT '当日该页面首次浏览时间',
--   page_view_cnt                 BIGINT     COMMENT '当日该页面浏览次数'
-- )
-- COMMENT '行为域 Agent 页面访问事实: 一行=登录用户x日x端xAgent页面; Agent 访问识别的唯一实现'
-- PARTITIONED BY (p_date STRING COMMENT '事件日 yyyymmdd(= ODS 分区日)')
-- LIFECYCLE 3650;
--********************************************************************--
SET odps.sql.hive.compatible = true
;

INSERT OVERWRITE TABLE dwd_pollo_behavior_agent_visit_dip PARTITION (p_date = '${p_date}')
SELECT  uid
        ,CURRENT_TIMESTAMP() AS etl_time
        ,platform_type
        ,page_name
        ,MIN(event_time) AS first_visit_time
        ,COUNT(*) AS page_view_cnt
FROM    (
            SELECT  NULLIF(TRIM(uid),'') AS uid
                    ,CASE WHEN NULLIF(UPPER(TRIM(platform_type)),'') IS NULL THEN 'UNKNOWN' WHEN UPPER(TRIM(platform_type)) IN ('WEB','IOS','ANDROID') THEN UPPER(TRIM(platform_type)) ELSE 'OTHER' END AS platform_type
                    ,page_name
                    ,CAST(event_time AS DATETIME) AS event_time
            FROM    mc_prd.ods_pollo_log_event_dip
            WHERE   p_date = '${p_date}'
            AND     TO_CHAR(event_time,'yyyymmdd') = '${p_date}'
            AND     event_id = 'page_view'
            AND     (   (UPPER(TRIM(platform_type)) = 'WEB' AND page_name = 'agent')
                     OR (COALESCE(UPPER(TRIM(platform_type)),'') <> 'WEB' AND page_name IN ('agentV2Chat','aiAgentChat')))
        ) t
WHERE   uid IS NOT NULL
GROUP BY uid, platform_type, page_name
;
