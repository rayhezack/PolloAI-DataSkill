--MaxCompute SQL
--********************************************************************--
-- 交易域支付类型字典（静态维, 一行 = 一种支付类型）
-- 目标表: dim_pollo_transaction_pay_type_nfn（不带项目前缀：开发环境写 mc_dev，生产写 mc_prd）
-- 调度: 无周期调度, 字典变更时手工重跑
--
-- 支付事实 pay_type 的取值说明与是否计入各口径 GMV 的唯一定义（DA §5 支付类型字典、Ray 看板付费类型）。
--   pay_type 的判定在 dwd_pollo_transaction_order_dip 实现（首订与重新订阅要看用户历史）, 本表只做说明与口径开关。
--   DA 叫法（pay_type_name_da）也只在本表定义, 事实表不存（10-22 起订单事实去掉 pay_type_da, DA 明细视图关联本表取）; 注意 DA 原规则把 pollo credits（925 单, 最晚 2025-12-25）记「其他」, 本表按类型码记「积分包」, 待 DA 确认。
--   10-20 实查 description 共 7 种: subscription_create / subscription_cycle / subscription_update / addon / pollo credits /
--   api credits / free trial（DA 文档写的 'trial'、'api_credits' 在数据里不存在）。
-- 10-22 拆套餐变更（DA 订单明细表 10-22 改、Ray 群里定「用原始货币的定价区分」）: subscription_update 与该用户上一笔订阅类实付比 SKU 标价,
--   相同 = CYCLE_RESET 周期重置, 更高 = UPGRADE 套餐升级, 更低 = DOWNGRADE 套餐降级; 判定在订单事实实现。
--   中文名与 DA 叫法对齐: 一对一的类型两边同名, 只有「新单」(首订 + 重新订阅)、「其他」(试用 + 其他) 是 DA 合并的分组。
--   三类都计主动付费、大盘 GMV、订阅收入（与拆分前 UPGRADE 一致, 主动付费合计不变）。
-- 10-27 加收入类别 revenue_category（R21, Ray GMV 收入下钻: 主动付费 / API / 自动续订）: RENEW → AUTO_RENEWAL、API → API、TRIAL → EXCLUDED(不计),
--   其余 → ACTIVE_PAYMENT（Ray 原 SQL 口径, 积分包、OTHER 都算主动付费; 积分包是否单列待 Ray 确认, 改这里一行即可）。
--
-- DDL:
-- CREATE TABLE IF NOT EXISTS dim_pollo_transaction_pay_type_nfn (
--   pay_type                      STRING     COMMENT '支付类型码(主键): NEW_SUB|RESUBSCRIBE|UPGRADE|CYCLE_RESET|DOWNGRADE|ADDON|RENEW|API|TRIAL|OTHER(10-22 拆出 CYCLE_RESET、DOWNGRADE)',
--   etl_time                      TIMESTAMP  COMMENT 'ETL写入时间',
--   pay_type_name                 STRING     COMMENT '中文名',
--   source_description            STRING     COMMENT '对应业务 description 原值',
--   judge_rule                    STRING     COMMENT '判定规则说明',
--   is_active_pay                 INT        COMMENT '1-是|0-否；主动付费(Ray 看板: 首订、重新订阅、套餐变更(升级/周期重置/降级)、积分包)',
--   is_gmv_overall                INT        COMMENT '1-是|0-否；计入大盘 GMV(Ray 看板: 不含 API)',
--   is_subscription_revenue       INT        COMMENT '1-是|0-否；计入订阅收入(DA §5: create/cycle/update)',
--   sort_no                       INT        COMMENT '展示顺序',
--   pay_type_name_da              STRING     COMMENT 'DA 付费类型分组: 新单|套餐升级|周期重置|套餐降级|积分包|续费|API积分|其他(DA 订单明细表 pay_type, 粒度比类型码粗); 10-21 新增',
--   revenue_category              STRING     COMMENT '收入类别(R21, GMV 归因): ACTIVE_PAYMENT 主动付费|API|AUTO_RENEWAL 自动续订|EXCLUDED 不计(试用); 10-27 新增',
--   attempt_type                  STRING     COMMENT '对应支付尝试事实的付款类型大类(码表 PAYMENT_ATTEMPT_TYPE): SUBSCRIBE|RENEW|CHANGE|ADDON|API|UNKNOWN; 失败的扣款只能判断到大类; 11-02 新增'
-- )
-- COMMENT '交易域支付类型字典: 支付事实 pay_type 的说明与各口径 GMV 开关'
-- LIFECYCLE 36500;
--********************************************************************--
SET odps.sql.hive.compatible = true
;

INSERT OVERWRITE TABLE dim_pollo_transaction_pay_type_nfn
SELECT  pay_type, CURRENT_TIMESTAMP() AS etl_time, pay_type_name, source_description, judge_rule
        ,is_active_pay, is_gmv_overall, is_subscription_revenue, sort_no, pay_type_name_da
        ,CASE pay_type WHEN 'RENEW' THEN 'AUTO_RENEWAL' WHEN 'API' THEN 'API' WHEN 'TRIAL' THEN 'EXCLUDED' ELSE 'ACTIVE_PAYMENT' END AS revenue_category
        ,CASE WHEN pay_type IN ('NEW_SUB','RESUBSCRIBE','TRIAL') THEN 'SUBSCRIBE'
              WHEN pay_type IN ('UPGRADE','CYCLE_RESET','DOWNGRADE') THEN 'CHANGE'
              WHEN pay_type IN ('ADDON','RENEW','API') THEN pay_type
              ELSE 'UNKNOWN' END AS attempt_type
FROM    (
            SELECT 'NEW_SUB' AS pay_type, '首订' AS pay_type_name, 'subscription_create / subscription_update' AS source_description, '新订且此前没有任何订阅类实付; 12-01 起此前没有任何订阅类实付的 subscription_update 也记此类(App 商店等首购回调记成 update)' AS judge_rule, 1 AS is_active_pay, 1 AS is_gmv_overall, 1 AS is_subscription_revenue, 1 AS sort_no, '新单' AS pay_type_name_da
            UNION ALL SELECT 'RESUBSCRIBE', '重新订阅', 'subscription_create', '新订且此前有过订阅类实付(新订、续费、套餐变更)', 1, 1, 1, 2, '新单'
            UNION ALL SELECT 'UPGRADE', '套餐升级', 'subscription_update', '本单 SKU 标价高于上一笔订阅单(依次比订单币种标价、标准标价、积分); 三种都比不出来也记此类', 1, 1, 1, 3, '套餐升级'
            UNION ALL SELECT 'CYCLE_RESET', '周期重置', 'subscription_update / subscription_cycle', '本单 SKU 标价与上一笔订阅单相同(同上顺序比较); 10-22 新增. Payinsider 周期扣款前后 10 分钟内有重置订阅周期记录也记此类(业务把主动重置记成 subscription_cycle); 11-24 新增', 1, 1, 1, 4, '周期重置'
            UNION ALL SELECT 'DOWNGRADE', '套餐降级', 'subscription_update', '本单 SKU 标价低于上一笔订阅单(同上顺序比较; 每月几十单); 10-22 新增', 1, 1, 1, 5, '套餐降级'
            UNION ALL SELECT 'ADDON', '积分包', 'addon / pollo credits', 'description IN (addon, pollo credits)', 1, 1, 0, 6, '积分包'
            UNION ALL SELECT 'RENEW', '续费', 'subscription_cycle', 'description = subscription_cycle(自动续订扣款), 不含按重置记录改判为周期重置的 Payinsider 单(11-24)', 0, 1, 1, 7, '续费'
            UNION ALL SELECT 'API', 'API积分', 'api credits', 'description = api credits', 0, 0, 0, 8, 'API积分'
            UNION ALL SELECT 'TRIAL', '免费试用', 'free trial', 'description = free trial(历史全部 0 元)', 0, 0, 0, 9, '其他'
            UNION ALL SELECT 'OTHER', '其他', '其余', '以上都不是', 0, 0, 0, 10, '其他'
        ) t
;
