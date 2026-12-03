--MaxCompute SQL
--********************************************************************--
-- 交易域用户支付漏斗日汇总（一行 = 自然日 × 用户 × 端；10-28 由「× 端组」细化到端）
-- 目标表: dws_pollo_transaction_user_funnel_daily_dip（不带项目前缀：开发环境写 mc_dev，生产写 mc_prd）
-- 调度: 每日, ${p_date}=业务日; 依赖 dwd_pollo_behavior_user_active_dip、dwd_pollo_behavior_paywall_event_dip、
--       dwd_pollo_transaction_order_dip、dwd_pollo_transaction_paywall_order_match_dip、dim_pollo_user_account_dfp、
--       dwd_pollo_transaction_payment_attempt_dip、dim_pollo_transaction_product_dfp、dim_pollo_common_fx_rate_dip（11-02）的 p 分区
--
-- 访问 → 付费墙曝光 → 提交 → 支付的用户-日漏斗, 一张表满足:
--   DA「支付链路取数」(SQL-13): 登录用户、当日首访之后才算曝光 / 提交 / 支付;
--   Ray 链路分解: DAU × 曝光率 × 提交率 × 提交支付率 × 客单价, 串不上的金额单列「未归因」;
--   用户日宽表与实验用户表的支付段。
-- 口径:
--   - 用户: 登录的按 uid（key_type = UID）; 只有访客身份的付费墙事件按 anon_id（ANON, 无访问、无支付）
--   - 端组: WEB / APP（IOS、ANDROID）/ OTHER; 事件按埋点端, 支付按支付事实的支付端
--   - 访问、曝光、提交: ODS 分区 = p 且事件日 = p（与 DA 相同）; 曝光两种口径都给:
--     付费墙弹窗（sub_start / sub_start_expose, 仓库现行）与含账单 / 定价页浏览（DA）
--   - 提交: sub_submit、refresh_billing_click（DA 相同）
--   - 支付: 支付日 = p 的主动付费（NEW_SUB / RESUBSCRIBE / UPGRADE / CYCLE_RESET / DOWNGRADE / ADDON, 订单金额 > 0）; 规范金额按支付日汇率（R01）;
--     风控单单列不计入主金额（Q2）; 续费、API 另列; 免费试用不算支付
--   - 顺序标识按时刻: 首次曝光不早于首访、首次提交不早于首次曝光、首笔支付不早于首次提交
--   - 可归因 / 未归因: 订单是否挂上付费墙会话（订单匹配表）
--   - 10-28（DA《数据基建》4.4 支付链路中间表, 追加在表尾）:
--     粒度细化到端 platform_type = WEB / IOS / ANDROID / OTHER / UNKNOWN（事件按埋点端, 支付按支付端）; platform_group 仍保留, 由端推出;
--       「不早于首访」在端内比较（同日 iOS、Android 都用的用户 10-27 共 33 人, 其余与端组粒度相同）;
--     曝光标签取当日首次弹窗曝光（sub_start / sub_start_expose）: 打开方式 active / passive（空为 unknown）、被动原因（原值）;
--       当日只有账单 / 定价页浏览、没有弹窗曝光的记 active（用户自己打开页面）;
--     提交渠道 = 当日首个带渠道的提交事件的 payment_channel; 支付渠道 = 当日首笔主动付费（非风控）的 gateway。
--   - 11-02 支付失败（DA 2.2 pay_failed_order_cnt / pay_failed_amount, 追加在表尾）: 「失败订单」= 当日有失败、且当日没有成功的下单,
--     下单键 = 下单号 prebook_id（没有时用渠道支付号 / 尝试ID）。来源两处在这里合并（11-02 本人定, 事实表各管一种粒度）:
--     支付尝试事实（服务端回调的扣款失败, 不含续费）+ 付费墙事件 DWD 的 App 发起失败（sub_Initiate, 商店不推首购失败）。
--     当日成功 = 支付尝试事实同键成功, 或订单事实当日有同下单号的订单。端: 回调按渠道（apple → IOS、google → ANDROID、其余 WEB）, 埋点按埋点端。
--     金额取每单失败尝试的美元金额最大值。App 发起失败: 发起事件不带价格, 取同一下单号提交事件的本币价 × 当日汇率
--     （埋点 sub_usd_price 对非美元订阅是本币原值, 不能用）; 折算不出或偏离商品美元标价（< 0.3 倍或 > 2 倍）时用标价兜底, 计入 pay_fail_list_price_cnt;
--   - 11-02 提交订单数 submit_order_cnt: 当日 sub_submit 按下单号去重（submit_cnt 是提交次数, 同一单点几次算几次）;
--     提交订单 ≈ 成功 + 失败 + 提交了没发起付款, DA 可按此算放弃量。
--     发起事件没有下单号或找不到提交事件时连档位都不知道, 没有金额, 计入 pay_fail_amount_missing_cnt。10 月 App 发起失败: 折算 98.9%、
--     标价兜底 0.5%（全是安卓美元年付, 提交事件报的是 2 ~ 14 美元的月均 / 展示价）、没有金额 0.7%。原因分类查询见探查文档第十一节; 续费扣款失败另列 renew_fail_cnt, 不计入失败订单。
-- DA 原 SQL 的已知问题在本表不复刻: 单日汇率、'trial' 写错（实际 'free trial'）、写死 4 个测试 user_id（本表用内部账号标识）。
-- 11-25 Web 子端 web_client_type（SSOT R36, TAPD 1015650）: 不改粒度, 只读不判: 有访问的行取登录用户日活事实同名列,
--   没有访问记录或日活为 UNKNOWN（08-01 前）的行取当日首个付费墙事件的子端, 都没有记 UNKNOWN; 端不是 WEB 记 NA。
--   历史: 08-01 前登录日活没有子端, 只有弹过付费墙的用户能取到, 按子端看会只剩曝光之后的人（曝光率恒 100%）, 所以补列时 08-01 前 WEB 行统一记 UNKNOWN。
--
--   - 11-25 Agent 支付漏斗（Ray《Agent 数据基建：数仓表设计》支付宽表, 追加在表尾; 本人 11-25 定不另建宽表, 在本表加列）:
--     Agent 访问读 Agent 页面访问事实（R40 唯一识别）; Agent 曝光读付费墙事件 is_agent_expose（同端、事件日 = p）;
--     Agent 提交 = 提交按 sub_start_id 连到同一用户同端当日、不晚于提交的 Agent 曝光（Ray 参考 SQL submit_user_day, 只连当天曝光）;
--     Agent 归因订单不在本表: 订单来源证据在跨域归因工作流（交易域之后）, 本表读它会让工作流成环; 由 Agent 支付链路日报直接读订单来源证据;
--     全站有效订单 = 订单事实 is_valid_order = 1 且 pay_time 非空、全部支付类型（Ray 收入占比分母, 与参考 SQL 同口径）。
-- DDL:
-- CREATE TABLE IF NOT EXISTS dws_pollo_transaction_user_funnel_daily_dip (
--   stat_date                     DATE           COMMENT '自然日',
--   etl_time                      TIMESTAMP      COMMENT 'ETL写入时间',
--   user_key                      STRING         COMMENT '用户: uid, 或只有访客身份时的 anon_id',
--   key_type                      STRING         COMMENT 'UID|ANON',
--   platform_group                STRING         COMMENT '端组: WEB|APP|OTHER|UNKNOWN',
--   is_internal_account           INT            COMMENT '1-是|0-否；内部账号(账号维)',
--   is_visit                      INT            COMMENT '1-是|0-否；当日有任一埋点事件(登录)',
--   first_visit_time              DATETIME       COMMENT '当日首访时刻',
--   expose_cnt                    BIGINT         COMMENT '付费墙弹窗曝光次数(sub_start / sub_start_expose)',
--   first_expose_time             DATETIME       COMMENT '首次付费墙弹窗曝光时刻',
--   expose_incl_page_cnt          BIGINT         COMMENT '曝光次数(含账单 / 定价页浏览, DA 口径)',
--   first_expose_incl_page_time   DATETIME       COMMENT '首次曝光时刻(含账单 / 定价页浏览)',
--   submit_cnt                    BIGINT         COMMENT '提交次数(sub_submit + refresh_billing_click)',
--   first_submit_time             DATETIME       COMMENT '首次提交时刻',
--   active_pay_cnt                BIGINT         COMMENT '主动付费订单数(非风控)',
--   first_active_pay_time         DATETIME       COMMENT '首笔主动付费时刻(非风控)',
--   active_pay_amount_usd         DECIMAL(38,18) COMMENT '主动付费订单金额美元(非风控; 规范金额)',
--   active_pay_amount_received_usd DECIMAL(38,18) COMMENT '主动付费实收金额美元(非风控)',
--   attributed_pay_amount_usd     DECIMAL(38,18) COMMENT '其中挂上付费墙会话的订单金额美元',
--   unattributed_pay_amount_usd   DECIMAL(38,18) COMMENT '其中未挂上会话的订单金额美元(Ray 看板「未归因差额」)',
--   risk_pay_amount_usd           DECIMAL(38,18) COMMENT '主动付费风控单订单金额美元(不计入上面各列)',
--   renew_pay_amount_usd          DECIMAL(38,18) COMMENT '自动续订订单金额美元(非风控)',
--   api_pay_amount_usd            DECIMAL(38,18) COMMENT 'API 订单金额美元(非风控)',
--   is_expose_after_visit         INT            COMMENT '1-是|0-否；有付费墙弹窗曝光且不早于首访',
--   is_expose_incl_page_after_visit INT          COMMENT '1-是|0-否；有曝光(含页面)且不早于首访(DA is_expose)',
--   is_submit_after_visit         INT            COMMENT '1-是|0-否；有提交且不早于首访(DA is_submit)',
--   is_pay_after_visit            INT            COMMENT '1-是|0-否；有主动付费且不早于首访(DA is_pay 的规范版)',
--   is_submit_after_expose        INT            COMMENT '1-是|0-否；首次提交不早于首次曝光(含页面)',
--   is_pay_after_submit           INT            COMMENT '1-是|0-否；首笔主动付费不早于首次提交',
--   platform_type                 STRING         COMMENT '端: WEB|IOS|ANDROID|OTHER|UNKNOWN; 10-28 新增, 主键之一',
--   expose_open_type              STRING         COMMENT '当日首次曝光打开方式: active|passive|unknown(弹窗未带); 只有账单/定价页浏览记 active; 无曝光为NULL; 10-28 新增',
--   expose_passive_reason         STRING         COMMENT '当日首次曝光的被动原因(仅 passive): insufficient_credits|insufficient_permission|product_design; 10-28 新增',
--   passive_expose_cnt            BIGINT         COMMENT '被动弹窗曝光次数; 10-28 新增',
--   submit_channel                STRING         COMMENT '当日首个带渠道的提交事件的支付渠道(stripe/payinsider/apple/google/web 等, 小写); 10-28 新增',
--   payment_channel               STRING         COMMENT '当日首笔主动付费(非风控)的支付渠道 gateway: apple|google|stripe|payinsider|paypal; 10-28 新增',
--   pay_fail_order_cnt            BIGINT         COMMENT '当日支付失败订单数(有失败且当日没成功的下单, 不含续费; 回调 + App 发起失败埋点, 见文件头); DA pay_failed_order_cnt; 11-02 新增',
--   pay_fail_amount_usd           DECIMAL(38,18) COMMENT '当日支付失败订单金额美元(每单取失败尝试金额最大值); DA pay_failed_amount; 11-02 新增',
--   renew_fail_cnt                BIGINT         COMMENT '当日续费扣款失败次数(支付尝试事实 RENEW 失败); 11-02 新增',
--   pay_fail_list_price_cnt       BIGINT         COMMENT '失败订单里金额用商品美元标价兜底的单数(App 发起失败折算不出或偏离标价太多); 11-02 新增',
--   pay_fail_amount_missing_cnt   BIGINT         COMMENT '失败订单里没有金额的单数(App 发起失败没有下单号或找不到提交事件、回调未带价格; 金额按 0 计入); 11-02 新增',
--   submit_order_cnt              BIGINT         COMMENT '当日提交订单数: 提交事件 sub_submit 按下单号去重(没有下单号的每条算一单; 不含账单页 refresh_billing_click); DA pay_order_cnt; 11-02 新增',
--   web_client_type               STRING         COMMENT 'Web 子端(11-25 新增, R36): PC|H5|MCP|NA(端不是 WEB)|UNKNOWN|OTHER; 登录用户取登录用户日活事实该端的子端, 没有访问记录或日活子端为 UNKNOWN 的取当日首个付费墙事件的子端, 都没有为 UNKNOWN; 2026-08-01 前的历史分区 WEB 统一为 UNKNOWN',
--   is_agent_visit                INT            COMMENT '1-是|0-否；当日访问过 Agent 页面(Agent 页面访问事实; Web agent, App agentV2Chat / aiAgentChat 任一); 11-25 新增',
--   is_agent_visit_v2             INT            COMMENT '1-是|0-否；访问过新版 Agent(Web agent / App agentV2Chat); 11-25 新增',
--   is_agent_visit_v1             INT            COMMENT '1-是|0-否；访问过旧版 Agent(App aiAgentChat); 11-25 新增',
--   first_agent_visit_time        DATETIME       COMMENT '当日首次访问 Agent 页面时刻; 11-25 新增',
--   agent_expose_cnt              BIGINT         COMMENT 'Agent 付费墙曝光次数(付费墙事件 is_agent_expose = 1, R40); 11-25 新增',
--   first_agent_expose_time       DATETIME       COMMENT '当日首次 Agent 付费墙曝光时刻; 11-25 新增',
--   agent_expose_sub_start_cnt    BIGINT         COMMENT 'Agent 曝光去重 sub_start_id 数(空不计); 11-25 新增',
--   is_agent_submit               INT            COMMENT '1-是|0-否；当日有提交按 sub_start_id 连到同日、不晚于提交的 Agent 曝光(Ray 参考 SQL submit_user_day); 11-25 新增',
--   valid_pay_cnt                 BIGINT         COMMENT '全站有效订单数(is_valid_order = 1 且有支付时间, 全部支付类型; Agent 收入占比分母); 11-25 新增',
--   valid_pay_amount_received_usd DECIMAL(38,18) COMMENT '全站有效订单实收美元(同上; Agent 收入占比分母); 11-25 新增'
-- )
-- COMMENT '交易域用户支付漏斗日汇总: 一行=自然日x用户x端; 访问/曝光/提交/支付与时间顺序、可归因/未归因金额'
-- PARTITIONED BY (p_date STRING COMMENT '自然日 yyyymmdd')
-- LIFECYCLE 3650;
--********************************************************************--
SET odps.sql.hive.compatible = true
;

INSERT OVERWRITE TABLE dws_pollo_transaction_user_funnel_daily_dip PARTITION (p_date = '${p_date}')
WITH visit AS
(
    SELECT  uid AS user_key, 'UID' AS key_type, platform_type, first_event_time AS first_visit_time, web_client_type   -- 11-25 R36
    FROM    dwd_pollo_behavior_user_active_dip
    WHERE   p_date = '${p_date}'
)
,pw AS
(
    SELECT  COALESCE(uid,anon_id) AS user_key
            ,IF(uid IS NOT NULL,'UID','ANON') AS key_type
            ,IF(platform_type IN ('WEB','IOS','ANDROID','OTHER'),platform_type,'UNKNOWN') AS platform_type
            ,SUM(IF(event_step = 'EXPOSE',1,0)) AS expose_cnt
            ,MIN(IF(event_step = 'EXPOSE',event_time,NULL)) AS first_expose_time
            ,SUM(IF(event_step IN ('EXPOSE','PAGE'),1,0)) AS expose_incl_page_cnt
            ,MIN(IF(event_step IN ('EXPOSE','PAGE'),event_time,NULL)) AS first_expose_incl_page_time
            ,SUM(IF(event_step IN ('SUBMIT','BILLING'),1,0)) AS submit_cnt
            ,COUNT(DISTINCT IF(event_step = 'SUBMIT',COALESCE(prebook_id,event_record_id),NULL)) AS submit_order_cnt
            ,MIN(IF(event_step IN ('SUBMIT','BILLING'),event_time,NULL)) AS first_submit_time
            ,MIN_BY(IF(event_step = 'EXPOSE',CONCAT(COALESCE(NULLIF(LOWER(TRIM(sub_open_type)),''),'unknown'),'|',COALESCE(sub_passive_reason,'')),NULL)
                   ,IF(event_step = 'EXPOSE',event_time,NULL)) AS first_expose_label
            ,SUM(IF(event_step = 'PAGE',1,0)) AS page_cnt
            ,SUM(IF(event_step = 'EXPOSE' AND LOWER(TRIM(sub_open_type)) = 'passive',1,0)) AS passive_expose_cnt
            ,MIN_BY(IF(event_step IN ('SUBMIT','BILLING'),NULLIF(payment_channel,''),NULL)
                   ,IF(event_step IN ('SUBMIT','BILLING') AND NULLIF(payment_channel,'') IS NOT NULL,event_time,NULL)) AS submit_channel
            ,MIN_BY(web_client_type,event_time) AS web_client_type   -- 11-25 R36: 当日首个付费墙事件的子端
    FROM    dwd_pollo_behavior_paywall_event_dip
    WHERE   p_date = '${p_date}'
    AND     event_date = '${p_date}'
    AND     COALESCE(uid,anon_id) IS NOT NULL
    GROUP BY COALESCE(uid,anon_id), IF(uid IS NOT NULL,'UID','ANON'), IF(platform_type IN ('WEB','IOS','ANDROID','OTHER'),platform_type,'UNKNOWN')
)
,pay AS
(
    SELECT  p.user_id AS user_key
            ,'UID' AS key_type
            ,p.platform_type
            ,SUM(IF(p.is_active_type = 1 AND p.is_risk_order = 0,1,0)) AS active_pay_cnt
            ,MIN(IF(p.is_active_type = 1 AND p.is_risk_order = 0,p.pay_time,NULL)) AS first_active_pay_time
            ,SUM(IF(p.is_active_type = 1 AND p.is_risk_order = 0,p.amount_usd,0)) AS active_pay_amount_usd
            ,SUM(IF(p.is_active_type = 1 AND p.is_risk_order = 0,p.amount_received_usd,0)) AS active_pay_amount_received_usd
            ,SUM(IF(p.is_active_type = 1 AND p.is_risk_order = 0 AND m.session_id IS NOT NULL,p.amount_usd,0)) AS attributed_pay_amount_usd
            ,SUM(IF(p.is_active_type = 1 AND p.is_risk_order = 0 AND m.session_id IS NULL,p.amount_usd,0)) AS unattributed_pay_amount_usd
            ,SUM(IF(p.is_active_type = 1 AND p.is_risk_order = 1,p.amount_usd,0)) AS risk_pay_amount_usd
            ,SUM(IF(p.pay_type = 'RENEW' AND p.is_risk_order = 0,p.amount_usd,0)) AS renew_pay_amount_usd
            ,SUM(IF(p.pay_type = 'API' AND p.is_risk_order = 0,p.amount_usd,0)) AS api_pay_amount_usd
            ,MIN_BY(IF(p.is_active_type = 1 AND p.is_risk_order = 0,p.gateway,NULL),IF(p.is_active_type = 1 AND p.is_risk_order = 0,p.pay_time,NULL)) AS payment_channel
    FROM    (
                SELECT  *
                        ,IF(pay_type IN ('NEW_SUB','RESUBSCRIBE','UPGRADE','CYCLE_RESET','DOWNGRADE','ADDON'),1,0) AS is_active_type
                        ,IF(UPPER(pay_platform) IN ('WEB','IOS','ANDROID'),UPPER(pay_platform),'UNKNOWN') AS platform_type -- 10-21 订单事实字段改名; 10-28 按端
                FROM    dwd_pollo_transaction_order_dip
                WHERE   p_date = '${p_date}'
                AND     user_id IS NOT NULL
                AND     amount_original > 0
                AND     pay_type IN ('NEW_SUB','RESUBSCRIBE','UPGRADE','CYCLE_RESET','DOWNGRADE','ADDON','RENEW','API')
            ) p
    LEFT JOIN (
                SELECT  payment_id, session_id
                FROM    dwd_pollo_transaction_paywall_order_match_dip
                WHERE   p_date = '${p_date}'
            ) m
    ON      p.payment_id = m.payment_id
    GROUP BY p.user_id, p.platform_type
)
,cl AS
(   -- 11-02 App 发起失败: 金额 = 同一下单号提交事件的本币价 × 当日汇率（埋点 sub_usd_price 对非美元订阅是本币值, 不能用）。
    -- 折算不出来、或与商品美元标价相差太大（< 0.3 倍或 > 2 倍）时用标价兜底, 记 is_list_price = 1
    SELECT  uid, platform_type, okey
            ,IF(is_conv_ok = 1, conv_usd, list_usd) AS amount_usd
            ,IF(is_conv_ok = 0 AND list_usd IS NOT NULL,1,0) AS is_list_price
    FROM    (
                SELECT  i.uid, i.platform_type, COALESCE(i.prebook_id, i.event_record_id) AS okey
                        ,cat.list_usd
                        ,IF(sp.cur = 'USD', sp.price, sp.price * fx.rate) AS conv_usd
                        ,IF(IF(sp.cur = 'USD', sp.price, sp.price * fx.rate) IS NOT NULL
                            AND (cat.list_usd IS NULL
                                 OR IF(sp.cur = 'USD', sp.price, sp.price * fx.rate) BETWEEN cat.list_usd * 0.3 AND cat.list_usd * 2),1,0) AS is_conv_ok
                FROM    dwd_pollo_behavior_paywall_event_dip i
                LEFT JOIN (
                            SELECT  prebook_id, cur, price, credits, cycle
                            FROM    (
                                        SELECT  prebook_id
                                                ,UPPER(GET_JSON_OBJECT(properties,'$.sub_currency')) AS cur
                                                ,CAST(GET_JSON_OBJECT(properties,'$.sub_actual_price') AS DECIMAL(18,4)) AS price
                                                ,CAST(GET_JSON_OBJECT(properties,'$.sub_plan_credits') AS BIGINT) AS credits
                                                ,CASE LOWER(GET_JSON_OBJECT(properties,'$.sub_plan_period_type')) WHEN 'week' THEN 'WEEKLY' WHEN 'month' THEN 'MONTHLY'
                                                      WHEN 'year' THEN 'ANNUAL' ELSE 'ADDON' END AS cycle
                                                ,ROW_NUMBER() OVER (PARTITION BY prebook_id ORDER BY event_time DESC) AS rn
                                        FROM    dwd_pollo_behavior_paywall_event_dip
                                        WHERE   p_date BETWEEN TO_CHAR(DATEADD(TO_DATE('${p_date}','yyyymmdd'),-1,'dd'),'yyyymmdd') AND '${p_date}'
                                        AND     event_step = 'SUBMIT' AND prebook_id IS NOT NULL
                                    ) t
                            WHERE   rn = 1
                        ) sp
                ON      i.prebook_id = sp.prebook_id
                LEFT JOIN (   -- 公共汇率维
                            SELECT  currency AS cur, rate_to_usd AS rate
                            FROM    dim_pollo_common_fx_rate_dip
                            WHERE   p_date = '${p_date}'
                        ) fx
                ON      sp.cur = fx.cur
                LEFT JOIN (   -- 商品美元标价: 端 × 积分数 × 周期（积分包为 ADDON）, 启用商品取平均
                            SELECT  UPPER(product_platform) AS platform_type, usage_count AS credits
                                    ,IF(is_add = 1,'ADDON',plan_cycle) AS cycle
                                    ,AVG(list_price_original / 100.0) AS list_usd
                            FROM    dim_pollo_transaction_product_dfp
                            WHERE   p_date = '${p_date}' AND is_enable = 1 AND list_price_currency = 'USD' AND list_price_original > 0
                            AND     LOWER(product_platform) IN ('ios','android')
                            GROUP BY UPPER(product_platform), usage_count, IF(is_add = 1,'ADDON',plan_cycle)
                        ) cat
                ON      cat.platform_type = i.platform_type AND cat.credits = sp.credits AND cat.cycle = sp.cycle
                WHERE   i.p_date = '${p_date}'
                AND     i.event_date = '${p_date}'
                AND     i.event_step = 'INITIATE'
                AND     i.platform_type IN ('IOS','ANDROID')
                AND     COALESCE(i.result,'') <> 'success'
                AND     i.uid IS NOT NULL
            ) c
)
,fl AS
(   -- 11-02 支付失败: 回调失败（不含续费）+ App 发起失败埋点, 按下单键合并
    SELECT  user_id, platform_type, okey, MAX(amount_usd) AS amount_usd, MAX(is_list_price) AS is_list_price
            ,IF(MAX(amount_usd) IS NULL,1,0) AS is_amount_missing
    FROM    (
                SELECT  user_id
                        ,CASE gateway WHEN 'apple' THEN 'IOS' WHEN 'google' THEN 'ANDROID' ELSE 'WEB' END AS platform_type
                        ,COALESCE(prebook_id, channel_payment_id, attempt_id) AS okey
                        ,amount_usd
                        ,0 AS is_list_price
                FROM    dwd_pollo_transaction_payment_attempt_dip
                WHERE   p_date = '${p_date}'
                AND     attempt_result = 'FAILED'
                AND     attempt_type <> 'RENEW'
                AND     user_id IS NOT NULL
                UNION ALL
                SELECT  uid, platform_type, okey, amount_usd, is_list_price FROM cl
            ) f
    GROUP BY user_id, platform_type, okey
)
,ok AS
(   -- 当日成功的下单键
    SELECT  COALESCE(prebook_id, channel_payment_id) AS okey
    FROM    dwd_pollo_transaction_payment_attempt_dip
    WHERE   p_date = '${p_date}' AND attempt_result = 'SUCCESS' AND COALESCE(prebook_id, channel_payment_id) IS NOT NULL
    UNION
    SELECT  prebook_id
    FROM    dwd_pollo_transaction_order_dip
    WHERE   p_date = '${p_date}' AND prebook_id IS NOT NULL
)
,pf AS
(
    SELECT  f.user_id AS user_key, 'UID' AS key_type, f.platform_type
            ,COUNT(*) AS pay_fail_order_cnt
            ,SUM(COALESCE(f.amount_usd,0)) AS pay_fail_amount_usd
            ,CAST(0 AS BIGINT) AS renew_fail_cnt
            ,SUM(f.is_list_price) AS pay_fail_list_price_cnt
            ,SUM(f.is_amount_missing) AS pay_fail_amount_missing_cnt
    FROM    fl f
    LEFT JOIN ok o ON f.okey = o.okey
    WHERE   o.okey IS NULL
    GROUP BY f.user_id, f.platform_type
    UNION ALL
    SELECT  user_id, 'UID', CASE gateway WHEN 'apple' THEN 'IOS' WHEN 'google' THEN 'ANDROID' ELSE 'WEB' END
            ,CAST(0 AS BIGINT), CAST(0 AS DECIMAL(38,18)), COUNT(*), CAST(0 AS BIGINT), CAST(0 AS BIGINT)
    FROM    dwd_pollo_transaction_payment_attempt_dip
    WHERE   p_date = '${p_date}' AND attempt_result = 'FAILED' AND attempt_type = 'RENEW' AND user_id IS NOT NULL
    GROUP BY user_id, CASE gateway WHEN 'apple' THEN 'IOS' WHEN 'google' THEN 'ANDROID' ELSE 'WEB' END
)
,pfs AS
(
    SELECT  user_key, key_type, platform_type, SUM(pay_fail_order_cnt) AS pay_fail_order_cnt
            ,SUM(pay_fail_amount_usd) AS pay_fail_amount_usd, SUM(renew_fail_cnt) AS renew_fail_cnt
            ,SUM(pay_fail_list_price_cnt) AS pay_fail_list_price_cnt
            ,SUM(pay_fail_amount_missing_cnt) AS pay_fail_amount_missing_cnt
    FROM    pf
    GROUP BY user_key, key_type, platform_type
)
,av AS
(   -- 11-25 Agent 页面访问
    SELECT  uid AS user_key, 'UID' AS key_type, IF(platform_type IN ('WEB','IOS','ANDROID','OTHER'),platform_type,'UNKNOWN') AS platform_type
            ,MAX(IF(page_name IN ('agent','agentV2Chat'),1,0)) AS is_agent_visit_v2
            ,MAX(IF(page_name = 'aiAgentChat',1,0)) AS is_agent_visit_v1
            ,MIN(first_visit_time) AS first_agent_visit_time
    FROM    dwd_pollo_behavior_agent_visit_dip
    WHERE   p_date = '${p_date}'
    GROUP BY uid, IF(platform_type IN ('WEB','IOS','ANDROID','OTHER'),platform_type,'UNKNOWN')
)
,ae AS
(   -- 11-25 Agent 付费墙曝光明细（提交回连时在下方子查询按 sub_start_id 取最早曝光）
    SELECT  uid, IF(platform_type IN ('WEB','IOS','ANDROID','OTHER'),platform_type,'UNKNOWN') AS platform_type, sub_start_id, event_time
    FROM    dwd_pollo_behavior_paywall_event_dip
    WHERE   p_date = '${p_date}'
    AND     event_date = '${p_date}'
    AND     is_agent_expose = 1
    AND     uid IS NOT NULL
)
,aw AS
(
    SELECT  e.uid AS user_key, 'UID' AS key_type, e.platform_type
            ,COUNT(*) AS agent_expose_cnt
            ,MIN(e.event_time) AS first_agent_expose_time
            ,COUNT(DISTINCT e.sub_start_id) AS agent_expose_sub_start_cnt
            ,MAX(IF(s.uid IS NOT NULL,1,0)) AS is_agent_submit
    FROM    ae e
    LEFT JOIN (
                SELECT  DISTINCT x.uid, x.platform_type, x.sub_start_id
                FROM    (
                            SELECT  uid, IF(platform_type IN ('WEB','IOS','ANDROID','OTHER'),platform_type,'UNKNOWN') AS platform_type, sub_start_id, event_time
                            FROM    dwd_pollo_behavior_paywall_event_dip
                            WHERE   p_date = '${p_date}' AND event_date = '${p_date}' AND event_step IN ('SUBMIT','BILLING')
                            AND     uid IS NOT NULL AND sub_start_id IS NOT NULL
                        ) x
                JOIN    (SELECT uid, platform_type, sub_start_id, MIN(event_time) AS expose_time FROM ae WHERE sub_start_id IS NOT NULL GROUP BY uid, platform_type, sub_start_id) y
                ON      x.uid = y.uid AND x.platform_type = y.platform_type AND x.sub_start_id = y.sub_start_id
                WHERE   x.event_time >= y.expose_time
            ) s
    ON      e.uid = s.uid AND e.platform_type = s.platform_type AND e.sub_start_id = s.sub_start_id
    GROUP BY e.uid, e.platform_type
)
,ap AS
(   -- 11-25 全站有效订单（Agent 收入占比分母）
    SELECT  o.user_id AS user_key, 'UID' AS key_type
            ,IF(UPPER(o.pay_platform) IN ('WEB','IOS','ANDROID'),UPPER(o.pay_platform),'UNKNOWN') AS platform_type
            ,COUNT(*) AS valid_pay_cnt
            ,SUM(o.amount_received_usd) AS valid_pay_amount_received_usd
    FROM    dwd_pollo_transaction_order_dip o
    WHERE   o.p_date = '${p_date}'
    AND     o.is_valid_order = 1
    AND     o.pay_time IS NOT NULL
    AND     NULLIF(TRIM(o.user_id),'') IS NOT NULL
    GROUP BY o.user_id, IF(UPPER(o.pay_platform) IN ('WEB','IOS','ANDROID'),UPPER(o.pay_platform),'UNKNOWN')
)
,k AS
(
    SELECT user_key, key_type, platform_type FROM visit
    UNION
    SELECT user_key, key_type, platform_type FROM pw
    UNION
    SELECT user_key, key_type, platform_type FROM pay
    UNION
    SELECT user_key, key_type, platform_type FROM pfs
    UNION
    SELECT user_key, key_type, platform_type FROM av
    UNION
    SELECT user_key, key_type, platform_type FROM aw
    UNION
    SELECT user_key, key_type, platform_type FROM ap WHERE valid_pay_amount_received_usd > 0   -- 只有 0 元 / 试用订单的用户不新增行
)
SELECT  TO_DATE('${p_date}','yyyymmdd') AS stat_date
        ,CURRENT_TIMESTAMP() AS etl_time
        ,k.user_key
        ,k.key_type
        ,CASE k.platform_type WHEN 'WEB' THEN 'WEB' WHEN 'IOS' THEN 'APP' WHEN 'ANDROID' THEN 'APP' WHEN 'OTHER' THEN 'OTHER' ELSE 'UNKNOWN' END AS platform_group
        ,COALESCE(u.is_internal_account,0) AS is_internal_account
        ,IF(v.user_key IS NOT NULL,1,0) AS is_visit
        ,v.first_visit_time
        ,COALESCE(w.expose_cnt,0) AS expose_cnt
        ,w.first_expose_time
        ,COALESCE(w.expose_incl_page_cnt,0) AS expose_incl_page_cnt
        ,w.first_expose_incl_page_time
        ,COALESCE(w.submit_cnt,0) AS submit_cnt
        ,w.first_submit_time
        ,COALESCE(y.active_pay_cnt,0) AS active_pay_cnt
        ,y.first_active_pay_time
        ,COALESCE(y.active_pay_amount_usd,0) AS active_pay_amount_usd
        ,COALESCE(y.active_pay_amount_received_usd,0) AS active_pay_amount_received_usd
        ,COALESCE(y.attributed_pay_amount_usd,0) AS attributed_pay_amount_usd
        ,COALESCE(y.unattributed_pay_amount_usd,0) AS unattributed_pay_amount_usd
        ,COALESCE(y.risk_pay_amount_usd,0) AS risk_pay_amount_usd
        ,COALESCE(y.renew_pay_amount_usd,0) AS renew_pay_amount_usd
        ,COALESCE(y.api_pay_amount_usd,0) AS api_pay_amount_usd
        ,IF(w.first_expose_time IS NOT NULL AND v.first_visit_time <= w.first_expose_time,1,0) AS is_expose_after_visit
        ,IF(w.first_expose_incl_page_time IS NOT NULL AND v.first_visit_time <= w.first_expose_incl_page_time,1,0) AS is_expose_incl_page_after_visit
        ,IF(w.first_submit_time IS NOT NULL AND v.first_visit_time <= w.first_submit_time,1,0) AS is_submit_after_visit
        ,IF(y.first_active_pay_time IS NOT NULL AND v.first_visit_time <= y.first_active_pay_time,1,0) AS is_pay_after_visit
        ,IF(w.first_submit_time IS NOT NULL AND w.first_expose_incl_page_time <= w.first_submit_time,1,0) AS is_submit_after_expose
        ,IF(y.first_active_pay_time IS NOT NULL AND w.first_submit_time <= y.first_active_pay_time,1,0) AS is_pay_after_submit
        ,k.platform_type
        ,CASE   WHEN w.first_expose_label IS NOT NULL THEN SPLIT_PART(w.first_expose_label,'|',1)
                WHEN w.page_cnt > 0 THEN 'active'
        END AS expose_open_type
        ,NULLIF(SPLIT_PART(w.first_expose_label,'|',2),'') AS expose_passive_reason
        ,COALESCE(w.passive_expose_cnt,0) AS passive_expose_cnt
        ,w.submit_channel
        ,y.payment_channel
        ,COALESCE(pf.pay_fail_order_cnt,0) AS pay_fail_order_cnt
        ,CAST(COALESCE(pf.pay_fail_amount_usd,0) AS DECIMAL(38,18)) AS pay_fail_amount_usd
        ,COALESCE(pf.renew_fail_cnt,0) AS renew_fail_cnt
        ,COALESCE(pf.pay_fail_list_price_cnt,0) AS pay_fail_list_price_cnt
        ,COALESCE(pf.pay_fail_amount_missing_cnt,0) AS pay_fail_amount_missing_cnt
        ,COALESCE(w.submit_order_cnt,0) AS submit_order_cnt
        ,IF(k.platform_type = 'WEB',COALESCE(NULLIF(v.web_client_type,'UNKNOWN'),w.web_client_type,v.web_client_type,'UNKNOWN'),'NA') AS web_client_type   -- 11-25 R36: 日活为 UNKNOWN（08-01 前）时用付费墙事件的
        ,IF(av.user_key IS NOT NULL,1,0) AS is_agent_visit
        ,COALESCE(av.is_agent_visit_v2,0) AS is_agent_visit_v2
        ,COALESCE(av.is_agent_visit_v1,0) AS is_agent_visit_v1
        ,av.first_agent_visit_time
        ,COALESCE(aw.agent_expose_cnt,0) AS agent_expose_cnt
        ,aw.first_agent_expose_time
        ,COALESCE(aw.agent_expose_sub_start_cnt,0) AS agent_expose_sub_start_cnt
        ,COALESCE(aw.is_agent_submit,0) AS is_agent_submit
        ,COALESCE(ap.valid_pay_cnt,0) AS valid_pay_cnt
        ,CAST(COALESCE(ap.valid_pay_amount_received_usd,0) AS DECIMAL(38,18)) AS valid_pay_amount_received_usd
FROM    k
LEFT JOIN visit v ON k.user_key = v.user_key AND k.key_type = v.key_type AND k.platform_type = v.platform_type
LEFT JOIN pw w ON k.user_key = w.user_key AND k.key_type = w.key_type AND k.platform_type = w.platform_type
LEFT JOIN pay y ON k.user_key = y.user_key AND k.key_type = y.key_type AND k.platform_type = y.platform_type
LEFT JOIN pfs pf ON k.user_key = pf.user_key AND k.key_type = pf.key_type AND k.platform_type = pf.platform_type
LEFT JOIN av ON k.user_key = av.user_key AND k.key_type = av.key_type AND k.platform_type = av.platform_type
LEFT JOIN aw ON k.user_key = aw.user_key AND k.key_type = aw.key_type AND k.platform_type = aw.platform_type
LEFT JOIN ap ON k.user_key = ap.user_key AND k.key_type = ap.key_type AND k.platform_type = ap.platform_type
LEFT JOIN (
            SELECT  user_id, is_internal_account
            FROM    dim_pollo_user_account_dfp
            WHERE   p_date = '${p_date}'
        ) u
ON      k.key_type = 'UID'
AND     k.user_key = u.user_id
;
