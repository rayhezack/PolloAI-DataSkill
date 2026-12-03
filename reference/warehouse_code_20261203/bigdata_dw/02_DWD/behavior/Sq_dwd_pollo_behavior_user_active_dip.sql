--MaxCompute SQL
--********************************************************************--
-- 行为域登录用户日活事实（一行 = 事件日 × uid × 端；10-28 由「× 端组」细化到端）
-- 目标表: dwd_pollo_behavior_user_active_dip（不带项目前缀：开发环境写 mc_dev，生产写 mc_prd）
-- 调度: 每日, ${p_date}=业务日; 依赖 mc_prd.ods_pollo_log_event_dip 当日分区、公共枚举映射表 dim_pollo_common_enum_map_nfn（11-24, Web 子端）
--
-- 与访客日活事实（anon 粒度）互补: 本表按登录 uid 计活跃, 服务 DA「登录活跃用户」（R1）、支付链路分母（首访时刻）、
--   用户日宽表。一个 uid 一天可能用多个 anon / 多端, 访客日活事实的代表行只保留一个 uid, 不能替代本表。
-- 口径: ODS 分区 = p 且事件日 = p（与 DA SQL-01/13 相同: 分区与事件时间双限）; uid 去空格非空; event_id 非空; 任何事件都算活跃,
--   但程序调用不算（11-20 SSOT R33: 排除 mcp_tool_call。该事件 11-18 17:07 起出现, 标 web 端、不带 anon_id; 只调 MCP 的账号
--   原来被算成登录活跃, 与小时表对账出现差异）。
--   端组: WEB / APP（IOS、ANDROID）/ OTHER（未登记的新端）/ UNKNOWN（空）; 10-30 枚举规范。
--   10-28: 粒度细化到端 platform_type（WEB / IOS / ANDROID / OTHER / UNKNOWN, 追加在表尾; 10-30 空值由 OTHER 改为 UNKNOWN）, 服务 DA 4.4 支付链路按 iOS / Android 拆;
--     同日同时用 iOS 和 Android 的用户各一行（10-27 实查只占 App 活跃的极小比例）。下游按端组用的须 GROUP BY 或去重。
-- 11-24 Web 子端 web_client_type（SSOT R36）: 不改粒度, 取该 uid 该端当天最后一个非 MCP 事件的子端（按各子端最晚事件时刻比, 同时刻再按该子端最大事件名、子端码排序, 结果确定）;
--   当天 WEB 事件全是 MCP 小组件（widget_view 等, client_type = mcp）才记 MCP。原值转码只查映射表, 判定顺序与访客日活 DWD 同一段写法:
--   端不是 WEB → NA; client_type 有值 → TRACKING_CLIENT_TYPE（未登记 OTHER）; 为空（2026-11-05 中午前）→ 机型 TRACKING_MODEL, 再系统 TRACKING_OS
--   （近似; 系统为空 UNKNOWN, 未登记 OTHER）。
--
-- DDL:
-- CREATE TABLE IF NOT EXISTS dwd_pollo_behavior_user_active_dip (
--   uid                           STRING     COMMENT '登录用户ID',
--   etl_time                      TIMESTAMP  COMMENT 'ETL写入时间',
--   platform_group                STRING     COMMENT '端组: WEB|APP|OTHER|UNKNOWN',
--   first_event_time              DATETIME   COMMENT '当日首个事件时间(支付链路「首访时刻」)',
--   last_event_time               DATETIME   COMMENT '当日最后事件时间',
--   event_cnt                     BIGINT     COMMENT '事件数',
--   page_view_cnt                 BIGINT     COMMENT 'page_view 事件数',
--   anon_cnt                      BIGINT     COMMENT '不同 anon_id 数',
--   device_cnt                    BIGINT     COMMENT '不同 device_id 数',
--   platform_type                 STRING     COMMENT '端: WEB|IOS|ANDROID|OTHER|UNKNOWN(含空); 10-28 新增, 主键之一',
--   web_client_type               STRING     COMMENT 'Web 子端(11-24 新增, R36): PC|H5|MCP|NA(端不是 WEB)|UNKNOWN|OTHER; 当天最后一个非 MCP 事件的子端, 全是 MCP 小组件事件才为 MCP; 11-05 前按机型 / 系统近似'
-- )
-- COMMENT '行为域登录用户日活事实: 一行=事件日x uid x 端; 分区与事件日双限'
-- PARTITIONED BY (p_date STRING COMMENT '事件日 yyyymmdd(= ODS 分区日)')
-- LIFECYCLE 3650;
--********************************************************************--
SET odps.sql.hive.compatible = true
;

INSERT OVERWRITE TABLE dwd_pollo_behavior_user_active_dip PARTITION (p_date = '${p_date}')
WITH ev AS
(
    SELECT  NULLIF(TRIM(uid),'') AS uid
            ,CASE WHEN NULLIF(UPPER(TRIM(platform_type)),'') IS NULL THEN 'UNKNOWN' WHEN UPPER(TRIM(platform_type)) = 'WEB' THEN 'WEB' WHEN UPPER(TRIM(platform_type)) IN ('IOS','ANDROID') THEN 'APP' ELSE 'OTHER' END AS platform_group
            ,CASE WHEN NULLIF(UPPER(TRIM(platform_type)),'') IS NULL THEN 'UNKNOWN' WHEN UPPER(TRIM(platform_type)) IN ('WEB','IOS','ANDROID') THEN UPPER(TRIM(platform_type)) ELSE 'OTHER' END AS platform_type   -- 10-30 端: 空为 UNKNOWN, 不在码表为 OTHER
            ,event_time
            ,event_timestamp
            ,event_id
            ,anon_id
            ,device_id
            ,NULLIF(LOWER(TRIM(client_type)),'') AS client_type_raw   -- 11-24 R36 Web 子端原值
            ,NULLIF(LOWER(TRIM(model)),'') AS model_raw
            ,NULLIF(LOWER(TRIM(os)),'') AS os_raw
    FROM    mc_prd.ods_pollo_log_event_dip
    WHERE   p_date = '${p_date}'
    AND     TO_CHAR(event_time,'yyyymmdd') = '${p_date}'
    AND     event_id IS NOT NULL
    AND     event_id <> 'mcp_tool_call'   -- 11-20 R33: 程序调用（MCP 工具调用）不算活跃
    AND     NULLIF(TRIM(uid),'') IS NOT NULL
)
,wct_map AS
(   -- 11-24 R36: Web 子端映射（原值已小写去空格）
    SELECT  source_system, source_value, code
    FROM    dim_pollo_common_enum_map_nfn
    WHERE   enum_type = 'WEB_CLIENT_TYPE'
)
,ev_wct AS
(   -- 11-24 R36: 逐事件判 Web 子端（判定顺序见文件头, 与访客日活 DWD 同一段写法）
    SELECT  /*+ MAPJOIN(mc, mm, mo) */
            e.uid, e.platform_type, e.event_timestamp, e.event_id
            ,CASE   WHEN e.platform_type <> 'WEB' THEN 'NA'
                    WHEN e.client_type_raw IS NOT NULL THEN COALESCE(mc.code,'OTHER')
                    WHEN mm.code IS NOT NULL THEN mm.code
                    WHEN e.os_raw IS NULL THEN 'UNKNOWN'
                    ELSE COALESCE(mo.code,'OTHER')
            END AS web_client_type
    FROM    ev e
    LEFT JOIN wct_map mc ON mc.source_system = 'TRACKING_CLIENT_TYPE' AND e.client_type_raw = mc.source_value
    LEFT JOIN wct_map mm ON mm.source_system = 'TRACKING_MODEL' AND e.model_raw = mm.source_value
    LEFT JOIN wct_map mo ON mo.source_system = 'TRACKING_OS' AND e.os_raw = mo.source_value
)
,wct AS
(   -- 11-24 R36: 每个 uid × 端取最后一个非 MCP 事件的子端; 先按子端汇总再排序, 少排几千万行
    SELECT  uid, platform_type, web_client_type
    FROM    (
                SELECT  uid, platform_type, web_client_type
                        ,ROW_NUMBER() OVER (PARTITION BY uid, platform_type ORDER BY IF(web_client_type = 'MCP',1,0)
                                                                         ,max_ts DESC, max_event_id DESC, web_client_type ASC) AS rn
                FROM    (
                            SELECT  uid, platform_type, web_client_type, MAX(event_timestamp) AS max_ts, MAX(event_id) AS max_event_id
                            FROM    ev_wct
                            GROUP BY uid, platform_type, web_client_type
                        ) g
            ) t
    WHERE   rn = 1
)
,agg AS
(
    SELECT  uid
            ,platform_group
            ,platform_type
            ,CAST(MIN(event_time) AS DATETIME) AS first_event_time
            ,CAST(MAX(event_time) AS DATETIME) AS last_event_time
            ,COUNT(*) AS event_cnt
            ,SUM(IF(event_id = 'page_view',1,0)) AS page_view_cnt
            ,COUNT(DISTINCT NULLIF(TRIM(anon_id),'')) AS anon_cnt
            ,COUNT(DISTINCT NULLIF(TRIM(device_id),'')) AS device_cnt
    FROM    ev
    GROUP BY uid, platform_group, platform_type
)
SELECT  a.uid
        ,CURRENT_TIMESTAMP() AS etl_time
        ,a.platform_group
        ,a.first_event_time
        ,a.last_event_time
        ,a.event_cnt
        ,a.page_view_cnt
        ,a.anon_cnt
        ,a.device_cnt
        ,a.platform_type
        ,w.web_client_type   -- 11-24 R36
FROM    agg a
LEFT JOIN wct w
ON      a.uid = w.uid
AND     a.platform_type = w.platform_type
;
