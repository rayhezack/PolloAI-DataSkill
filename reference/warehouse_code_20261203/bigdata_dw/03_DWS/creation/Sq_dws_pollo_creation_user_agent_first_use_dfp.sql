--MaxCompute SQL
--********************************************************************--
-- 创作域 Agent 用户首次使用日（每日快照: 一行 = 快照日 × 用户）
-- 目标表: dws_pollo_creation_user_agent_first_use_dfp（不带项目前缀：开发环境写 mc_dev，生产写 mc_prd）
-- 调度: 每日, ${p_date}=快照日; 依赖 dwd_pollo_creation_agent_run_dip [20260701, p]; 保留 35 天
--
-- 需求: 孙文《Agent 数据基建：数仓表设计》（11-20）第 1 节第 4 条「新老用户需要全历史最早消息日, 另外维护一张用户首次使用日累计表」。
-- 口径（SSOT R46, 下游只读本表）:
--   - 首次使用 = 首次在新版 Agent（V2）发消息: 运行事实 agent_arch = 'V2' 且 submit_type = 'MESSAGE' 的最早提交时间 submit_time, 跨端
--     （运行事实 V2 07-16 起有数据, 读 20260701 起即全历史）
--   - 收录截至快照日发过消息的用户; 没发过的不在本表（下游记 NA）
--   - Agent 新老 agent_user_type 由下游按「首次使用日 = 当日 NEW / 早于当日 OLD / 无 NA」判断（Agent 支付链路日报、Agent 用户日汇总都读本表）
-- 设计: research/数仓重构/Agent创作侧_数仓设计_2026-11-30.md
-- 变更记录: 2026-11-30 初版（原规则在支付链路日报与 Agent 用户日汇总各写一份, 收到本表, 两处输出不变）。
--
-- DDL:
-- CREATE TABLE IF NOT EXISTS dws_pollo_creation_user_agent_first_use_dfp (
--   user_id                       STRING     COMMENT '用户ID(主键)',
--   etl_time                      TIMESTAMP  COMMENT 'ETL写入时间',
--   first_msg_time                DATETIME   COMMENT '首次在新版 Agent 发消息时间(跨端)',
--   first_msg_date                DATE       COMMENT '首次在新版 Agent 发消息日'
-- )
-- COMMENT '创作域 Agent 用户首次使用日: 每日快照, 一行=用户; 首次在新版 Agent 发消息的唯一实现'
-- PARTITIONED BY (p_date STRING COMMENT '快照日 yyyymmdd')
-- LIFECYCLE 35;
--********************************************************************--
SET odps.sql.hive.compatible = true
;

INSERT OVERWRITE TABLE dws_pollo_creation_user_agent_first_use_dfp PARTITION (p_date = '${p_date}')
SELECT  user_id
        ,CURRENT_TIMESTAMP() AS etl_time
        ,MIN(submit_time) AS first_msg_time
        ,TO_DATE(TO_CHAR(MIN(submit_time),'yyyymmdd'),'yyyymmdd') AS first_msg_date
FROM    dwd_pollo_creation_agent_run_dip
WHERE   p_date BETWEEN '20260701' AND '${p_date}'
AND     agent_arch = 'V2'
AND     submit_type = 'MESSAGE'
AND     submit_time IS NOT NULL
AND     user_id IS NOT NULL
GROUP BY user_id
;
