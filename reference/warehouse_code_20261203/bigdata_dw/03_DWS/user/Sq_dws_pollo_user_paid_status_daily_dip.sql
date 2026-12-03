--MaxCompute SQL
--********************************************************************--
-- 用户域付费状态日快照（一行 = 统计日 × uid; 主体 = 当日处于付费状态的用户）
-- 目标表: dws_pollo_user_paid_status_daily_dip（不带项目前缀：开发环境写 mc_dev，生产写 mc_prd）
-- 调度: 每日, ${p_date}=统计日; 依赖 dwd_pollo_transaction_subscription_version_zip（订阅状态版本 DWD; 11-12 R29）、
--       mc_prd.dwd_video_pollo_sub_product_relation_dfp / dwd_video_pollo_addon_usage_dfp 当日分区、
--       dim_pollo_transaction_product_dfp、dim_pollo_user_account_dfp 当日分区
--
-- SSOT（规则登记 R18 付费状态）: 订阅、试用、档位、余额、付费状态只在本表判定;
--   取代 pollo/02_数仓/DWS/经营看板/Sq_dws_pollo_user_paid_profile_daily_dip.sql（逐行复刻, 列兼容）。
-- 与现行的差别（只换上游, 结果不变）:
--   - 档位读商品维（旧口径 plan_tier_profile_legacy: 名含 ultra→ULTRA、lite→LITE、其余 PRO; 只认非加量包商品,
--     与现行 products_sub is_add=false 相同）; 另存规范档位 has_*_sub（续费 DWS 规则, Q3）
--   - 注册属性读账号维（现行读用户镜像 max_pt; 并行期同日运行即同一快照）; 另带内部账号标识（Q2）
-- 口径:
--   is_subscribed = 当日在效订阅（custom_sub=0, active∪trialing, 版本在效, 周期覆盖当日）, 含试用（VPU 口径）
--   is_paid_population_legacy = 主体本身（订阅 ∪ 加量包余额 ∪ API 余额, 含试用）, 活跃标签 is_paid 用它（旧口径）
--   is_paid_user = 有 active 已付费订阅（排除试用）∪ 加量包 / API 余额（规范付费状态）
--
-- DDL:
-- CREATE TABLE IF NOT EXISTS dws_pollo_user_paid_status_daily_dip (
--   uid                           STRING     COMMENT '用户ID(主键)',
--   etl_time                      TIMESTAMP  COMMENT 'ETL写入时间',
--   stat_date                     DATE       COMMENT '统计日',
--   register_date                 DATE       COMMENT '注册日期(账号维; 未注册为NULL)',
--   is_new                        INT        COMMENT '1-是|0-否；注册日 = 统计日',
--   reg_country_code              STRING     COMMENT '注册国家代码(两位大写, 否则 XX)',
--   reg_source_raw                STRING     COMMENT '注册来源原值, 无为 UNKNOWN; 10-21 起不再使用(注册端统一读账号维 reg_platform_type), 保留列不删',
--   is_internal_account           INT        COMMENT '1-是|0-否；内部账号(账号维)',
--   is_subscribed                 INT        COMMENT '1-是|0-否；当日处于有效订阅(active∪trialing, 含试用; VPU 口径)',
--   is_trial                      INT        COMMENT '1-是|0-否；持有 trialing 试用订阅',
--   has_paid_sub                  INT        COMMENT '1-是|0-否；持有 active 已付费订阅',
--   is_lite_sub                   INT        COMMENT '1-是|0-否；持有 LITE 档订阅(旧口径档位)',
--   is_pro_sub                    INT        COMMENT '1-是|0-否；持有 PRO 档订阅(旧口径档位, 解析不出档位兜底 PRO)',
--   is_ultra_sub                  INT        COMMENT '1-是|0-否；持有 ULTRA 档订阅(旧口径档位)',
--   plan_tier_max                 STRING     COMMENT '规范档位(续费 DWS 规则)中最高的一档: ULTRA>PRO>LITE>FREE, 无为 NULL',
--   is_addon_balance              INT        COMMENT '1-是|0-否；当日加量包(credits)余额>0',
--   is_api_balance                INT        COMMENT '1-是|0-否；当日 API(api credits)余额>0',
--   is_paid_user                  INT        COMMENT '1-是|0-否；规范付费状态: active 已付费订阅∪加量包/API余额(排除纯试用)',
--   is_paid_population_legacy     INT        COMMENT '恒1；旧口径付费人群(订阅含试用∪余额)=本表主体, 活跃标签 is_paid 现行用; 切换后删除'
-- )
-- COMMENT '用户域付费状态日快照: 一行=统计日x uid(当日付费状态用户); 订阅/试用/档位/余额/付费状态的唯一实现'
-- PARTITIONED BY (p_date STRING COMMENT '统计日 yyyymmdd')
-- LIFECYCLE 400;
--********************************************************************--
SET odps.sql.hive.compatible = true
;

INSERT OVERWRITE TABLE dws_pollo_user_paid_status_daily_dip PARTITION (p_date = '${p_date}')
WITH sub_eff AS
(
    SELECT  user_id, subscription_id, status   -- 11-12 R29: 改读订阅状态版本 DWD（正常订阅、订阅 ID 非空、ID 清洗只在那里）
    FROM    dwd_pollo_transaction_subscription_version_zip
    WHERE   status IN ('active','trialing')
    AND     end_date >= '${p_date}'
    AND     DATE(version_start_date) <= TO_DATE('${p_date}','yyyymmdd')
    AND     TO_CHAR(period_start_time,'yyyymmdd') <= '${p_date}'
    AND     TO_CHAR(period_end_time,'yyyymmdd') >= '${p_date}'
    AND     user_id IS NOT NULL
)
,tier AS
(
    SELECT  spr.subscription_id
            ,p.plan_tier_profile_legacy
            ,p.plan_tier
    FROM    (
                SELECT  subscription_id, price_id
                FROM    mc_prd.dwd_video_pollo_sub_product_relation_dfp
                WHERE   p_date = '${p_date}'
                AND     enable = true
                AND     NULLIF(TRIM(subscription_id),'') IS NOT NULL
            ) spr
    JOIN    (
                SELECT  price_id, plan_tier_profile_legacy, plan_tier
                FROM    dim_pollo_transaction_product_dfp
                WHERE   p_date = '${p_date}'
                AND     is_add = 0
            ) p
    ON      spr.price_id = p.price_id
)
,sub_user AS
(
    SELECT  s.user_id
            ,MAX(IF(s.status = 'trialing',1,0)) AS is_trial
            ,MAX(IF(s.status = 'active',1,0)) AS has_paid_sub
            ,MAX(IF(t.plan_tier_profile_legacy = 'LITE',1,0)) AS is_lite_sub
            ,MAX(IF(t.plan_tier_profile_legacy = 'PRO' OR t.plan_tier_profile_legacy IS NULL,1,0)) AS is_pro_sub
            ,MAX(IF(t.plan_tier_profile_legacy = 'ULTRA',1,0)) AS is_ultra_sub
            ,MAX(CASE t.plan_tier WHEN 'ULTRA' THEN 4 WHEN 'PRO' THEN 3 WHEN 'LITE' THEN 2 WHEN 'FREE' THEN 1 END) AS tier_rank
    FROM    sub_eff s
    LEFT JOIN tier t
    ON      s.subscription_id = t.subscription_id
    GROUP BY s.user_id
)
,addon AS
(
    SELECT  user_id
            ,MAX(IF(usage_type = 'credits',1,0)) AS is_addon_balance
            ,MAX(IF(usage_type = 'api credits',1,0)) AS is_api_balance
    FROM    mc_prd.dwd_video_pollo_addon_usage_dfp
    WHERE   p_date = '${p_date}'
    AND     enable = true
    AND     (total_count - use_count) > 0
    AND     NULLIF(TRIM(user_id),'') IS NOT NULL
    GROUP BY user_id
)
,paid AS
(
    SELECT user_id FROM sub_user
    UNION
    SELECT user_id FROM addon
)
SELECT  p.user_id AS uid
        ,CURRENT_TIMESTAMP() AS etl_time
        ,TO_DATE('${p_date}','yyyymmdd') AS stat_date
        ,u.register_date
        ,IF(TO_CHAR(u.register_date,'yyyymmdd') = '${p_date}',1,0) AS is_new
        ,COALESCE(u.reg_country_code,'XX') AS reg_country_code
        ,COALESCE(u.reg_source_raw,'UNKNOWN') AS reg_source_raw
        ,COALESCE(u.is_internal_account,0) AS is_internal_account
        ,IF(su.user_id IS NOT NULL,1,0) AS is_subscribed
        ,COALESCE(su.is_trial,0) AS is_trial
        ,COALESCE(su.has_paid_sub,0) AS has_paid_sub
        ,COALESCE(su.is_lite_sub,0) AS is_lite_sub
        ,COALESCE(su.is_pro_sub,0) AS is_pro_sub
        ,COALESCE(su.is_ultra_sub,0) AS is_ultra_sub
        ,CASE su.tier_rank WHEN 4 THEN 'ULTRA' WHEN 3 THEN 'PRO' WHEN 2 THEN 'LITE' WHEN 1 THEN 'FREE' END AS plan_tier_max
        ,COALESCE(a.is_addon_balance,0) AS is_addon_balance
        ,COALESCE(a.is_api_balance,0) AS is_api_balance
        ,IF(COALESCE(su.has_paid_sub,0) = 1 OR COALESCE(a.is_addon_balance,0) = 1 OR COALESCE(a.is_api_balance,0) = 1,1,0) AS is_paid_user
        ,1 AS is_paid_population_legacy
FROM    paid p
LEFT JOIN sub_user su
ON      p.user_id = su.user_id
LEFT JOIN addon a
ON      p.user_id = a.user_id
LEFT JOIN (
            SELECT  user_id, register_date, reg_country_code, reg_source_raw, is_internal_account
            FROM    dim_pollo_user_account_dfp
            WHERE   p_date = '${p_date}'
            AND     is_registered = 1
        ) u
ON      p.user_id = u.user_id
;
