--MaxCompute SQL
--********************************************************************--
-- 交易域订单事实（一行 = 一条付款记录; 续费、周期重置、积分包各自一行）
-- 目标表: dwd_pollo_transaction_order_dip（不带项目前缀：开发环境写 mc_dev，生产写 mc_prd）
-- 调度: 每日, ${p_date}=业务日, ${lookback_days}=6（日常）/ 9999（历史全量初始化，一次性手动运行）; 依赖 mc_prd.dwd_video_pollo_payment_records_sub_dfp、
--       mc_prd.dwd_video_pollo_products_platform_relation_dfp 当日分区, dim_pollo_transaction_product_dfp 当日分区,
--       dim_pollo_common_fx_rate_dip（11-02 起, 公共汇率维）, dim_pollo_user_account_dfp 当日分区（含邮箱, 10-21 起不再直读用户镜像）,
--       mc_prd.dwd_video_pollo_reset_cycle_record_dfp 当日分区（11-24 起, 重置订阅周期记录）
--
-- 命名（10-21）: 即 10-16 AB 实验中间表方案评审（与文皓定分工）规划的业务订单事实 dwd_pollo_transaction_order_dip;
--   10-19 重构一期实现时曾命名 dwd_pollo_transaction_payment_dip, 10-21 按本人决定改回规划名（生产表 RENAME, 历史不变）。
--
-- SSOT（规则登记 R01 汇率、R02 金额、R03 产品类型 / 子事件、R04 支付端、R07 风控）：
--   取代 支付日汇总 DWS / 订单收入 ADS / 续费 DWS 各自读支付镜像后自算汇率、端、产品类型的逻辑。
--
-- 分区与刷新:
--   p_date = 支付日 TO_CHAR(date_created,'yyyymmdd'); 永久保留（镜像快照只留 7 天, 本表承担历史）。
--   每次运行重写「近 lookback_days+1 天支付日」以及「同期内 date_updated 有变化的支付日」整日分区（从当日快照全量取该日所有行）,
--   动态分区覆盖, 幂等。
--
-- 汇率（R01）: 取数日 = 支付日, 早于 20260522 用 20260522（与现行 kpi / 订单收入 / 续费一致）; 11-02 起这条回退规则只在公共汇率维
--   dim_pollo_common_fx_rate_dip 实现, 本表按支付日关联、fx_rate_date 取维表 source_date;
--   规范口径缺汇率置 NULL 并 is_fx_missing=1; 旧口径 amount_received_usd_legacy 缺汇率按 1（kpi、续费 DWS 现行）。
--   USD 金额保留 DECIMAL(38,18) 不在行级四舍五入（旧 ADS 先汇总再取 4 位, 行级取整会造成对账差异）; ADS 输出时再取 DECIMAL(18,4)。
-- 金额（R02）: 10-21 文皓定 GMV 用实收 amount_received（amount_received_usd）; amount 为交易记录金额（应收）, 订单收入 ADS 现行用它, 保留。
--   截至 10-21 两者全量相等; 渠道回传实收与应收不一致时以实收为准。
-- 端（R04）: 三个互不重叠的原子维度 —— gateway 支付渠道、pay_platform 付费端（买的是哪端的商品）、order_platform 下单端（在哪下的单）。
--   pay_platform: apple→IOS; google→ANDROID; stripe/payinsider/paypal 按商品端 ios/android, 否则 WEB; 其余 UNKNOWN（10-30 端统一为 WEB|IOS|ANDROID|UNKNOWN, 原为 WEB|IOS|ANDROID|UNKNOWN）
--   （现行 kpi 规则, 取值用 DA 写法; 需要旧大写值的下游用 UPPER(pay_platform)）。两者只在「iOS 三方支付」时不一致（App 商品走网页 Stripe）。
-- 字段原则（10-21 本人定: 原子、不重复）:
--   1. 同一信息只存一份: 原值与标准化值一一对应时只留标准化值（网关大小写、下单端原值不单独存）;
--   2. 原值带有标准化值没有的信息时保留并加后缀 _raw（channel_price_id_raw: 部分订单映射不到商品; description_raw、status_raw）;
--   3. 业务规则只在本表实现一次（pay_platform、is_ios_third_party、is_valid_order 等）, 下游不重算;
--   4. 由其他列拼出来、只为展示的组合不进本表（原 platform_type_detail 由订单收入看板自算; 商品端 product_platform 查商品维）。
--   金额列 _original 表示「原币金额 × 100」（与退款事实同口径命名）, 不是原始字段。旧结构备份 dwd_pollo_transaction_order_dip_bak_20261021。
-- 风控（R07）: is_risk_order = filter_reason 非空（与镜像 order_risk_tag 同一规则）; 修正口径剔除, 旧 ADS 按现行各自处理。
-- 用户属性（注册国家 / 注册端 / 邮箱 / 内部账号）取运行当天账号维快照: 日常 = 付款后 7 天内, 全量重跑的历史分区 = 重跑日快照（不是付款时）。
-- 10-21 补齐（目标模型「扩」+ DA 三期订单明细表 41 字段中下单时即可确定的部分, 维度退化进事实; DA 字段对照见
--   research/数仓重构/订单明细表_需求对照与设计_2026-10-21.md）:
--   SKU: 商品维 product_name / usage_count / duration / is_add, DA SKU 分类 → sub_period_da / plan_tier_da / sku_combo_da / is_unlimit /
--     sub_period_end_date（先按付费类型判 API、积分包, 其余只取商品维; 档位规则只在商品维）;
--   端: pay_platform（与 DA 三层判定逐行一致, 10-21 合并）、order_platform、is_ios_third_party; 收单方 acquirer（10-21 补, 财务按它拆网关）;
--   时间: 付款成功时间 paid_time（10-21 补; 9 月有 418 笔 Stripe 发票日早于扣款日 1~26 天, 9-29 paid_at 上线后未再出现, 数据质量 PAID_DATE_LAG 监控）; 用户: 账号维注册国家 / 注册端（付款时快照）、邮箱、is_reg_pay_platform_diff;
--   标记: 两套内部账号规则都只读账号维（is_internal_account 仓库规则、is_internal_user ← is_internal_user_da DA 规则）、is_paid_amount、
--     is_valid_order（非风控且两种内部规则都未命中）。
-- 11-04 订阅订单类型（DA 4.2 11-03 新增 sub_order_type / sub_order_type_detail, 本人 11-04 定首订不计试用单）:
--   同用户按支付时间、记录ID 排在本单之前的有效实付订阅单（create / cycle / update, 订单金额 > 0, 非风控; 试用单不算）没有 = FIRST_SUB 首订（试用转正后第一笔扣款也算）;
--   有则 RENEW / UPGRADE / CYCLE_RESET / DOWNGRADE = RENEWAL 续订, NEW_SUB / RESUBSCRIBE = RESUBSCRIBE 断约重新订阅; 非订阅单、0 元单为 NULL。
--   和 pay_type 的 NEW_SUB / RESUBSCRIBE 不同: 那里看此前任何订阅类实付（含风控单）, 这里只看有效实付; 内部账号按用户整体剔除, 不参与本列判定。
-- 10-22 套餐变更拆分（DA 订单明细表 pay_type 10-22 改; Ray 群里定「用原始货币的定价区分, 是不是价格更高」）:
--   subscription_update 与该用户上一笔订阅类实付（create / cycle / update, 订单金额 > 0, 按支付时间与记录ID）比 SKU 标价,
--   依次用: ① 两单同币种时的订单币种标价（商品维 list_price_*, Stripe / PayInsider 多币种价）② 两单商品标价币种相同时的标准标价
--   （App 商店商品只有 USD 标价）③ 积分 usage_count; 相同 = CYCLE_RESET 周期重置, 更高 = UPGRADE 套餐升级, 更低 = DOWNGRADE 套餐降级;
--   三种都比不出来记 UPGRADE（拆分前的取值）。依据写在 update_judge_basis。不比实收: 6/30 起变更单实收是补差价。
-- 12-01 DW-09（Ray 数仓待办清单）: subscription_update 且此前没有任何订阅类实付（与 NEW_SUB / RESUBSCRIBE 同一判法: create / cycle / update,
--   订单金额 > 0, 含风控单）记 NEW_SUB, 不再落到 UPGRADE（与 subscription_create 一样不看本单金额, 0 元 update 也适用）。多为 App 商店首购、Web 首购回调记成 update。
--   pay_type 的「此前」含风控单, sub_order_type 只看有效实付（R27 两套并存）: 此前只有风控单的 update 仍按标价比较, sub_order_type 为 FIRST_SUB。
--   标价取运行当天商品维快照（不是付款当时的价格）; 10-22 试算 5~10 月: 周期重置约 40%、升级约 57%、降级约 1%。
--   DA 叫法不再存本表（去掉 pay_type_da, 规则「同一信息只存一份」）, DA 明细视图关联支付类型字典 pay_type_name_da 取。
--   sub_event 仍按 description（subscription_update = UPGRADE）, 经营看板订单收入的维度取值不变。
-- 11-24 Payinsider 重置订阅周期（本人 11-24 定; 依据 research/数仓重构/续订cohort_自动续订口径与大盘对账_2026-11-24.md）:
--   业务 Payinsider 回调只要商品没变就记 subscription_cycle, 用户在站内主动「重置订阅周期」（ResetCycleRecord）付的钱也记成它。
--   规则: gateway = payinsider 且 subscription_cycle, 同一用户在付款时间前后 10 分钟内有重置记录 → pay_type = CYCLE_RESET,
--   update_judge_basis = 重置记录。重置功能 2025-12-11 上线, 之前不受影响。sub_event / description_raw 仍按原值。
--   业务侧改为记 subscription_update 或单独标识后, 本规则命中应降为 0, 届时下掉。
--   退款状态、subscribe_id 依赖退款事实 / 订阅周期事实（二者读本表）, 不放本表, 见订单累计快照 dwd_pollo_transaction_order_snapshot_dip。
--
-- DDL:
-- CREATE TABLE IF NOT EXISTS dwd_pollo_transaction_order_dip (
--   payment_id                  STRING          COMMENT '支付记录ID(业务库 PaymentRecordsSub.id, 主键)',
--   etl_time                    TIMESTAMP       COMMENT 'ETL写入时间',
--   transaction_id              STRING          COMMENT '支付交易ID(渠道交易号, 与 payment_id 一一对应, 数据质量 TXN_DUP 每日校验; 退款按此关联; 同一订阅每次扣款各有交易号)',
--   user_id                     STRING          COMMENT '用户ID(User.id; 去空格, 空为NULL)',
--   customer                    STRING          COMMENT '支付渠道客户ID: Stripe 为 cus_…, Apple 多为原始交易号(同一订阅不变), Google 为 GPA_…, PayInsider 为 CI…; 空为NULL',
--   prebook_id                  STRING          COMMENT '下单预约ID(网页支付链路关联用; 2026-07-16 起有值, 空为NULL)',
--   pay_time                    DATETIME        COMMENT '支付时间(date_created, 北京时间)',
--   status_raw                  STRING          COMMENT '支付状态原值(paid/succeeded/complete/空等, 未清洗; 现行口径均不过滤, 统计勿用)',
--   description_raw             STRING          COMMENT '交易描述原值(subscription_create/cycle/update、free trial、addon、pollo credits、api credits); 统计用 pay_type / product_type',
--   product_type                STRING          COMMENT '产品类型: SUBSCRIPTION 订阅(含 free trial)|ADDON 加量包(含 pollo credits)|API API积分|OTHER 其他',
--   sub_event                   STRING          COMMENT '订阅事件: NEW 新订|RENEW 续订|UPGRADE 升级|NA 非订阅或免费试用',
--   gateway                     STRING          COMMENT '支付渠道: apple|google|stripe|payinsider|paypal(业务 platform_name 转小写)',
--   channel_price_id_raw        STRING          COMMENT '渠道价格ID原值(业务 prices_id = 关系表 platform_price_id; 周期重置单可能是两个ID逗号拼接); 商品关联用 price_id',
--   price_id                    STRING          COMMENT '商品价格ID(经关系表映射; 映射不到为NULL)',
--   pay_platform                STRING          COMMENT '付费端(买的是哪端的商品): WEB|IOS|ANDROID|UNKNOWN; 规则见文件头(与 DA 三层判定逐行一致); 10-30 由 Web|iOS|Android|未知 改大写',
--   order_platform              STRING          COMMENT '下单端(在哪下的单): PC|H5|APP|API|OTHER|UNKNOWN(10-30 改规范码); 业务 order_platform 2026-08-11 起才记录, 之前及未记录的网页单为未知; App 单恒为 APP',
--   payment_country             STRING          COMMENT '支付国家原值(去空格, 空为NULL; 2026-03-25 起有值; 未做 ISO 校验)',
--   currency                    STRING          COMMENT '币种(大写)',
--   amount_original             BIGINT          COMMENT '订单金额(原币金额 × 100 的整数, 日元等无分币种也 × 100; 业务 amount); 原币元 = /100',
--   amount_received_original    BIGINT          COMMENT '实收金额(原币 × 100; 业务 amount_received); 截至 10-21 与订单金额全量相等, 不扣退款(退款见订单累计快照)',
--   fx_rate_date                STRING          COMMENT '汇率取数日 yyyymmdd(支付日, 早于20260522取20260522)',
--   fx_rate                     DECIMAL(18,8)   COMMENT '原币兑美元汇率(USD为1); 缺失为NULL',
--   is_fx_missing               INT             COMMENT '1-是|0-否；是否缺汇率(缺则规范美元金额为NULL)',
--   is_fx_floor_date            INT             COMMENT '1-是|0-否；支付日早于20260522、按20260522汇率回退(订单收入 ADS fx_fallback 统计用)',
--   amount_usd                  DECIMAL(38,18)  COMMENT '订单金额美元=amount/100×汇率; 缺汇率NULL; 未取整',
--   amount_received_usd         DECIMAL(38,18)  COMMENT 'GMV 口径: 实收金额美元=amount_received/100×汇率(10-21 文皓定); 缺汇率NULL; 未取整; 不扣退款, 净额见订单累计快照 revenue_usd_amount',
--   amount_received_usd_legacy  DECIMAL(38,18)  COMMENT '旧口径实收美元: 缺汇率按1(支付日汇总 DWS、续费 DWS 现行); 对账用, 切换后删除',
--   is_risk_order               INT             COMMENT '1-是|0-否；风控单(filter_reason 非空)',
--   is_free_trial               INT             COMMENT '1-是|0-否；免费试用记录(description=free trial)',
--   pay_type                    STRING          COMMENT '支付类型(字典 dim_pollo_transaction_pay_type_nfn): NEW_SUB 首订|RESUBSCRIBE 重新订阅|UPGRADE 套餐升级|CYCLE_RESET 周期重置|DOWNGRADE 套餐降级|ADDON|RENEW|API|TRIAL|OTHER; DA 叫法见字典 pay_type_name_da; 10-20 新增, 10-22 拆套餐变更',
--   is_first_paid               INT             COMMENT '1-是|0-否；用户历史首笔实付(订单金额>0、非免费试用, 不论风控, 按支付时间与记录ID); 10-20 新增',
--   pay_date                    DATE            COMMENT '付款日(同分区); 10-21 新增',
--   product_name                STRING          COMMENT 'SKU 名(商品维); 10-21 新增',
--   usage_count                 BIGINT          COMMENT 'SKU 每期积分额度(商品维); 10-21 新增',
--   duration                    BIGINT          COMMENT '订阅时长(月, 商品维); 12=年付, 1=月付或周付; 10-21 新增',
--   is_addon_sku                INT             COMMENT '1-是|0-否；积分包 SKU(商品维 is_add); 10-21 新增',
--   sub_period_da               STRING          COMMENT '订阅周期(DA): API|积分包|周订|年订|月订|其他; 10-21 新增',
--   plan_tier_da                STRING          COMMENT '档位(DA): API|积分包|Trial|Weekly|Yearly|Free|Ultra|Max|Premium|Pro|Plus|Lite|未知; 10-21 新增',
--   sku_combo_da                STRING          COMMENT 'SKU 组合(DA): 档位_周期_积分, 如 Ultra_月订_5000; 10-21 新增',
--   is_unlimit                  INT             COMMENT '1-是|0-否；Unlimit 档: 订阅单且 SKU 含 ultra 或 usage_count >= 5000; 10-21 新增',
--   sub_period_end_date         DATE            COMMENT '本期订阅有效期止: 周订+7天 / 年订+12月 / 其余+1月, 再减1天; 非订阅单NULL; 10-21 新增',
--   is_ios_third_party          INT             COMMENT '1-是|0-否；iOS 三方支付: 付费端 iOS 但渠道不是 apple(App 商品走网页支付); 10-21 新增',
--   email                       STRING          COMMENT '用户邮箱(账号维 email, 小写); 账号维查不到的用户为NULL; 10-21 新增',
--   reg_country                 STRING          COMMENT '注册国家原值(账号维); 空记「未知」; 10-21 新增',
--   reg_platform                STRING          COMMENT '注册端: WEB|IOS|ANDROID|OTHER|UNKNOWN(账号维); 10-21 新增; 10-30 改大写',
--   is_reg_pay_platform_diff    INT             COMMENT '1-是|0-否；注册端组(WEB/APP) ≠ 付费端组(pay_platform); 注册端未知为0; 10-21 新增',
--   is_internal_account         INT             COMMENT '1-是|0-否；内部账号(仓库规则: 账号维 account_type IN (2,12)); 10-21 新增',
--   is_internal_user            INT             COMMENT '1-是|0-否；内部 / 测试账号(DA 规则: 4 个固定 UID 或内部邮箱后缀); 10-21 新增',
--   is_paid_amount              INT             COMMENT '1-是|0-否；订单金额 > 0(0 元单保留, 只打标); 10-21 新增',
--   is_valid_order              INT             COMMENT '1-是|0-否；有效订单: 非风控且两种内部规则都未命中; 10-21 新增',
--   paid_time                   DATETIME        COMMENT '付款成功时间(业务 paid_at, 北京时间); 2026-09 底起有值, 之前为NULL; 归日仍按 pay_time(date_created, 业务改版后为发票创建时间); 10-21 新增',
--   acquirer                    STRING          COMMENT '收单方原值(去空格): Payinsider 下 Checkout.com|Adyen|Ebanx|Payssion|BharatPay|Airwallex|PayU 等, 新收单方原样保留; 其余渠道及早期未记录为NULL; 10-21 新增',
--   update_judge_basis          STRING          COMMENT '套餐变更判定依据(仅订单金额 > 0 的 subscription_update, 及按重置记录改判的 Payinsider 周期扣款, 其余NULL): 订单币种标价|标准标价|积分|无法判断|重置记录; 10-22 新增, 11-24 加重置记录',
--   sku_list_price_original     BIGINT          COMMENT '本单 SKU 标价(订单币种, 原币 × 100; 商品维当天标价; App 商店非 USD 单、映射不到商品为NULL); 变更单实收为补差价, 全价看本列; 10-22 新增',
--   sub_order_type              STRING          COMMENT '订阅订单类型(DA 4.2 一级): FIRST_SUB 首订(此前没有有效实付订阅单, 试用转正后第一笔也算)|RENEWAL 续订(原订阅上付款: 自动扣费/升级/重置周期/降级)|RESUBSCRIBE 断约重新订阅(此前订阅过, 本单新开订阅)|OTHER 其他; 非订阅单、0 元单为NULL; 11-04 新增',
--   sub_order_type_detail       STRING          COMMENT '订阅订单类型(DA 4.2 二级): 续订拆 RENEWAL_AUTO 自动扣费|RENEWAL_UPGRADE 升级|RENEWAL_CYCLE_RESET 重置周期|RENEWAL_DOWNGRADE 降级, 其余同 sub_order_type; 11-04 新增'
-- )
-- COMMENT '交易域订单事实: 一行=一条付款记录; 汇率、金额、产品类型、支付端、风控的唯一实现; 按支付日分区, 永久保留, 每日重刷近7天'
-- PARTITIONED BY (p_date STRING COMMENT '支付日 yyyymmdd(date_created)')
-- ;
--********************************************************************--
SET odps.sql.hive.compatible = true
;
SET odps.sql.allow.fullscan = true
;

WITH src AS
(
    -- 快照是支付记录全量, 首订 / 重新订阅、首笔实付直接在全量上按用户排序判定（10-20 新增）
    SELECT  *
            ,TO_CHAR(date_created,'yyyymmdd') AS pay_ymd
            ,SUM(IF(description IN ('subscription_create','subscription_cycle','subscription_update') AND amount > 0,1,0))
                OVER (PARTITION BY user_id ORDER BY date_created, id ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS prior_sub_paid_cnt
            ,SUM(IF(description IN ('subscription_create','subscription_cycle','subscription_update') AND amount > 0 AND TRIM(COALESCE(filter_reason,'')) = '',1,0))
                OVER (PARTITION BY user_id ORDER BY date_created, id ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS prior_valid_sub_cnt  -- 11-04 订阅订单类型用
            ,IF(amount > 0 AND COALESCE(description,'') <> 'free trial'
               ,ROW_NUMBER() OVER (PARTITION BY user_id, IF(amount > 0 AND COALESCE(description,'') <> 'free trial',1,0) ORDER BY date_created, id)
               ,NULL) AS paid_seq
    FROM    mc_prd.dwd_video_pollo_payment_records_sub_dfp
    WHERE   p_date = '${p_date}'
    AND     date_created IS NOT NULL
)
,days AS
(
    -- 需要重写的支付日: 近 7 天支付日, 以及近 7 天内有更新的支付日
    SELECT  DISTINCT pay_ymd
    FROM    src
    WHERE   pay_ymd BETWEEN TO_CHAR(DATEADD(TO_DATE('${p_date}','yyyymmdd'),-${lookback_days},'dd'),'yyyymmdd') AND '${p_date}'
    OR      TO_CHAR(date_updated,'yyyymmdd') >= TO_CHAR(DATEADD(TO_DATE('${p_date}','yyyymmdd'),-${lookback_days},'dd'),'yyyymmdd')
)
,rel AS
(
    SELECT  platform_price_id
            ,MAX(price_id) AS price_id -- 10-19 实查一个 platform_price_id 只对应一个 price_id
    FROM    mc_prd.dwd_video_pollo_products_platform_relation_dfp
    WHERE   p_date = '${p_date}'
    GROUP BY platform_price_id
)
,prod AS
(
    SELECT  price_id
            ,product_platform
            ,product_name
            ,usage_count
            ,duration
            ,is_add
            ,package_type_da
            ,sku_tier_da
            ,list_price_currency
            ,list_price_original
            ,list_price_by_currency
    FROM    dim_pollo_transaction_product_dfp
    WHERE   p_date = '${p_date}'
)
,subp AS
(
    -- 10-22 订阅类实付按用户排序, 取上一笔的 SKU 标价, 判定 subscription_update 的套餐变更方向（全量快照上算, 不限重写日）
    SELECT  s.id
            ,s.description
            ,UPPER(TRIM(s.currency)) AS cur
            ,p.list_price_currency AS std_cur
            ,NULLIF(p.list_price_original,0) AS std_price
            ,NULLIF(IF(UPPER(TRIM(s.currency)) = p.list_price_currency,p.list_price_original
                      ,CAST(GET_JSON_OBJECT(p.list_price_by_currency,CONCAT('$.',LOWER(TRIM(s.currency)))) AS BIGINT)),0) AS cur_price
            ,p.usage_count
            ,LAG(UPPER(TRIM(s.currency))) OVER w AS prev_cur
            ,LAG(p.list_price_currency) OVER w AS prev_std_cur
            ,LAG(NULLIF(p.list_price_original,0)) OVER w AS prev_std_price
            ,LAG(NULLIF(IF(UPPER(TRIM(s.currency)) = p.list_price_currency,p.list_price_original
                          ,CAST(GET_JSON_OBJECT(p.list_price_by_currency,CONCAT('$.',LOWER(TRIM(s.currency)))) AS BIGINT)),0)) OVER w AS prev_cur_price
            ,LAG(p.usage_count) OVER w AS prev_usage_count
    FROM    src s
    LEFT JOIN rel r
    ON      s.prices_id = r.platform_price_id
    LEFT JOIN prod p
    ON      r.price_id = p.price_id
    WHERE   s.description IN ('subscription_create','subscription_cycle','subscription_update')
    AND     s.amount > 0
    AND     NULLIF(TRIM(CAST(s.user_id AS STRING)),'') IS NOT NULL
    WINDOW  w AS (PARTITION BY s.user_id ORDER BY s.date_created, s.id)
)
,chg AS
(
    SELECT  id
            ,CASE   WHEN cur = prev_cur AND cur_price IS NOT NULL AND prev_cur_price IS NOT NULL THEN SIGN(cur_price - prev_cur_price)
                    WHEN std_cur = prev_std_cur AND std_price IS NOT NULL AND prev_std_price IS NOT NULL THEN SIGN(std_price - prev_std_price)
                    WHEN usage_count IS NOT NULL AND prev_usage_count IS NOT NULL THEN SIGN(usage_count - prev_usage_count)
            END AS chg_dir
            ,CASE   WHEN cur = prev_cur AND cur_price IS NOT NULL AND prev_cur_price IS NOT NULL THEN '订单币种标价'
                    WHEN std_cur = prev_std_cur AND std_price IS NOT NULL AND prev_std_price IS NOT NULL THEN '标准标价'
                    WHEN usage_count IS NOT NULL AND prev_usage_count IS NOT NULL THEN '积分'
                    ELSE '无法判断'
            END AS update_judge_basis
    FROM    subp
    WHERE   description = 'subscription_update'
)
,rst AS
(
    -- 11-24 Payinsider 主动重置订阅周期: 周期扣款前后 10 分钟内同一用户有重置记录
    SELECT  s.id
    FROM    src s
    JOIN    days d
    ON      s.pay_ymd = d.pay_ymd
    JOIN    mc_prd.dwd_video_pollo_reset_cycle_record_dfp r
    ON      NULLIF(TRIM(CAST(s.user_id AS STRING)),'') = r.user_id
    AND     r.p_date = '${p_date}'
    WHERE   LOWER(COALESCE(s.platform_name,'')) = 'payinsider'
    AND     s.description = 'subscription_cycle'
    AND     r.created_date BETWEEN DATEADD(s.date_created,-600,'ss') AND DATEADD(s.date_created,600,'ss')
    GROUP BY s.id
)
,fx AS
(   -- 11-02 起读公共汇率维（R01 回退规则只在维表）, 按支付日直接关联
    SELECT  p_date AS fx_ymd, currency, rate_to_usd AS exchange_rate, source_date
    FROM    dim_pollo_common_fx_rate_dip
    WHERE   p_date <= '${p_date}'
)
,usr AS
(   -- 用户属性只读账号维（10-21 起邮箱、DA 写法注册端也在账号维, 本表不再查用户镜像、不再自转写法）
    SELECT  user_id, reg_country_raw, reg_platform, is_internal_account, is_internal_user_da, email
    FROM    dim_pollo_user_account_dfp
    WHERE   p_date = '${p_date}'
)
,base AS
(
    SELECT  s.*
            ,LOWER(COALESCE(s.platform_name,'')) AS gw
            ,LOWER(NULLIF(TRIM(s.order_platform),'')) AS op
            ,UPPER(TRIM(s.currency)) AS cur
            ,s.pay_ymd AS fx_ymd
            ,r.price_id
            ,p.product_platform
            ,p.product_name
            ,p.usage_count
            ,p.duration
            ,p.is_add
            ,p.package_type_da
            ,p.sku_tier_da
            ,NULLIF(IF(UPPER(TRIM(s.currency)) = p.list_price_currency,p.list_price_original
                      ,CAST(GET_JSON_OBJECT(p.list_price_by_currency,CONCAT('$.',LOWER(TRIM(s.currency)))) AS BIGINT)),0) AS sku_list_price_original
            ,c.chg_dir
            ,IF(rs.id IS NOT NULL,'重置记录',c.update_judge_basis) AS update_judge_basis
            ,IF(rs.id IS NOT NULL,1,0) AS is_reset_cycle
    FROM    src s
    JOIN    days d
    ON      s.pay_ymd = d.pay_ymd
    LEFT JOIN chg c
    ON      s.id = c.id
    LEFT JOIN rst rs
    ON      s.id = rs.id
    LEFT JOIN rel r
    ON      s.prices_id = r.platform_price_id
    LEFT JOIN prod p
    ON      r.price_id = p.price_id
)
,b2 AS
(
    SELECT  b.*
            ,CASE   WHEN b.description = 'subscription_create' AND COALESCE(b.prior_sub_paid_cnt,0) > 0 AND NULLIF(TRIM(CAST(b.user_id AS STRING)),'') IS NOT NULL THEN 'RESUBSCRIBE'
                    WHEN b.description = 'subscription_create' THEN 'NEW_SUB'
                    WHEN b.description = 'subscription_update' AND COALESCE(b.prior_sub_paid_cnt,0) = 0 AND NULLIF(TRIM(CAST(b.user_id AS STRING)),'') IS NOT NULL THEN 'NEW_SUB'  -- 12-01 DW-09
                    WHEN b.description = 'subscription_update' AND b.chg_dir = 0 THEN 'CYCLE_RESET'
                    WHEN b.description = 'subscription_update' AND b.chg_dir < 0 THEN 'DOWNGRADE'
                    WHEN b.description = 'subscription_update' THEN 'UPGRADE'
                    WHEN b.description = 'subscription_cycle' AND b.is_reset_cycle = 1 THEN 'CYCLE_RESET'  -- 11-24
                    WHEN b.description = 'subscription_cycle' THEN 'RENEW'
                    WHEN b.description IN ('addon','pollo credits') THEN 'ADDON'
                    WHEN b.description = 'api credits' THEN 'API'
                    WHEN b.description = 'free trial' THEN 'TRIAL'
                    ELSE 'OTHER'
            END AS pay_type_code
            ,CASE   WHEN b.gw = 'apple' THEN 'IOS'
                    WHEN b.gw = 'google' THEN 'ANDROID'
                    WHEN b.gw IN ('stripe','payinsider','paypal') THEN
                        CASE    WHEN b.product_platform = 'ios' THEN 'IOS'
                                WHEN b.product_platform = 'android' THEN 'ANDROID'
                                ELSE 'WEB'
                        END
                    ELSE 'UNKNOWN'
            END AS pay_platform   -- 10-30 端统一为 WEB|IOS|ANDROID|UNKNOWN
            ,COALESCE(u.reg_country_raw,'未知') AS reg_country
            ,COALESCE(u.reg_platform,'UNKNOWN') AS reg_platform
            ,u.email
            ,COALESCE(u.is_internal_account,0) AS is_internal_account
            ,COALESCE(u.is_internal_user_da,0) AS is_internal_user
    FROM    base b
    LEFT JOIN usr u
    ON      NULLIF(TRIM(CAST(b.user_id AS STRING)),'') = u.user_id
)
,b2p AS
(
    -- 10-21: API / 积分包只按支付类型码判（与字典 DA 叫法同一处规则; pollo credits 为 2025-12 促销周积分包, 同 DA SQL 口径、经营看板、财务）
    SELECT  b2.*
            ,CASE WHEN pay_type_code = 'API' THEN 'API'
                  WHEN pay_type_code = 'ADDON' THEN '积分包'
                  ELSE COALESCE(package_type_da,'其他') END AS sub_period_da
    FROM    b2
)
,b3 AS
(
    SELECT  b2.*
            ,CASE WHEN sub_period_da = 'API' THEN 'API' WHEN sub_period_da = '积分包' THEN '积分包'
                  WHEN sku_tier_da IS NOT NULL AND sku_tier_da <> '未知档位' THEN sku_tier_da
                  ELSE '未知' END AS plan_tier_da
            ,IF(pay_type_code IN ('NEW_SUB','RESUBSCRIBE','RENEW','UPGRADE','CYCLE_RESET','DOWNGRADE'),1,0) AS is_sub_order
            ,TO_DATE(pay_ymd,'yyyymmdd') AS pay_dt
    FROM    b2p b2
)
INSERT OVERWRITE TABLE dwd_pollo_transaction_order_dip PARTITION (p_date)
SELECT  b.id AS payment_id
        ,CURRENT_TIMESTAMP() AS etl_time
        ,b.transaction_id
        ,NULLIF(TRIM(CAST(b.user_id AS STRING)),'') AS user_id
        ,NULLIF(TRIM(b.customer),'') AS customer
        ,NULLIF(TRIM(b.prebook_id),'') AS prebook_id
        ,b.date_created AS pay_time
        ,b.status AS status_raw
        ,b.description AS description_raw
        ,CASE   WHEN b.description IN ('subscription_create','subscription_cycle','subscription_update','free trial') THEN 'SUBSCRIPTION'
                WHEN b.description = 'api credits' THEN 'API'
                WHEN b.description IN ('addon','pollo credits') THEN 'ADDON'
                ELSE 'OTHER'
        END AS product_type
        ,CASE   WHEN b.description = 'subscription_create' THEN 'NEW'
                WHEN b.description = 'subscription_cycle' THEN 'RENEW'
                WHEN b.description = 'subscription_update' THEN 'UPGRADE'
                ELSE 'NA'
        END AS sub_event
        ,b.gw AS gateway
        ,b.prices_id AS channel_price_id_raw
        ,b.price_id
        ,b.pay_platform
        ,CASE WHEN b.op = 'pc' THEN 'PC' WHEN b.op = 'h5' THEN 'H5' WHEN b.op = 'app' THEN 'APP' WHEN b.op = 'api' THEN 'API' WHEN NULLIF(TRIM(b.op),'') IS NULL THEN 'UNKNOWN' ELSE 'OTHER' END AS order_platform -- 新出现的值原样大写保留, 不丢信息
        ,NULLIF(TRIM(b.payment_country),'') AS payment_country
        ,b.cur AS currency
        ,b.amount AS amount_original
        ,b.amount_received AS amount_received_original
        ,COALESCE(f.source_date, b.fx_ymd) AS fx_rate_date
        ,CAST(f.exchange_rate AS DECIMAL(18,8)) AS fx_rate
        ,IF(f.exchange_rate IS NULL,1,0) AS is_fx_missing
        ,IF(b.pay_ymd < '20260522',1,0) AS is_fx_floor_date
        ,CAST(b.amount / 100.0 * f.exchange_rate AS DECIMAL(38,18)) AS amount_usd
        ,CAST(b.amount_received / 100.0 * f.exchange_rate AS DECIMAL(38,18)) AS amount_received_usd
        ,CAST(b.amount_received / 100.0 * COALESCE(f.exchange_rate,1) AS DECIMAL(38,18)) AS amount_received_usd_legacy
        ,IF(TRIM(COALESCE(b.filter_reason,'')) <> '',1,0) AS is_risk_order
        ,IF(b.description = 'free trial',1,0) AS is_free_trial
        ,b.pay_type_code AS pay_type
        ,IF(b.paid_seq = 1 AND NULLIF(TRIM(CAST(b.user_id AS STRING)),'') IS NOT NULL,1,0) AS is_first_paid
        ,b.pay_dt AS pay_date
        ,b.product_name
        ,b.usage_count
        ,b.duration
        ,COALESCE(b.is_add,0) AS is_addon_sku
        ,b.sub_period_da
        ,b.plan_tier_da
        ,CONCAT(b.plan_tier_da,'_',b.sub_period_da,'_',COALESCE(CAST(b.usage_count AS STRING),'0')) AS sku_combo_da
        ,IF(b.is_sub_order = 1 AND (LOWER(COALESCE(b.product_name,b.price_id,'')) LIKE '%ultra%' OR COALESCE(b.usage_count,0) >= 5000),1,0) AS is_unlimit
        ,CASE WHEN b.is_sub_order = 0 THEN NULL
              WHEN b.sub_period_da = '周订' THEN DATEADD(DATEADD(b.pay_dt,7,'dd'),-1,'dd')
              WHEN b.sub_period_da = '年订' THEN DATEADD(DATEADD(b.pay_dt,12,'mm'),-1,'dd')
              ELSE DATEADD(DATEADD(b.pay_dt,1,'mm'),-1,'dd') END AS sub_period_end_date
        ,IF(b.pay_platform = 'IOS' AND b.gw <> 'apple',1,0) AS is_ios_third_party
        ,b.email
        ,b.reg_country
        ,b.reg_platform
        ,IF(b.reg_platform <> 'UNKNOWN' AND IF(b.reg_platform = 'WEB','WEB','APP') <> IF(b.pay_platform = 'WEB','WEB','APP'),1,0) AS is_reg_pay_platform_diff
        ,b.is_internal_account
        ,b.is_internal_user
        ,IF(b.amount > 0,1,0) AS is_paid_amount
        ,IF(TRIM(COALESCE(b.filter_reason,'')) = '' AND b.is_internal_user = 0 AND b.is_internal_account = 0,1,0) AS is_valid_order
        ,b.paid_at AS paid_time
        ,NULLIF(TRIM(b.acquirer),'') AS acquirer
        ,b.update_judge_basis
        ,b.sku_list_price_original
        ,CASE WHEN b.is_sub_order = 0 OR COALESCE(b.amount,0) <= 0 OR NULLIF(TRIM(CAST(b.user_id AS STRING)),'') IS NULL THEN NULL
              WHEN COALESCE(b.prior_valid_sub_cnt,0) = 0 THEN 'FIRST_SUB'
              WHEN b.pay_type_code IN ('RENEW','UPGRADE','CYCLE_RESET','DOWNGRADE') THEN 'RENEWAL'
              WHEN b.pay_type_code IN ('NEW_SUB','RESUBSCRIBE') THEN 'RESUBSCRIBE'
              ELSE 'OTHER' END AS sub_order_type
        ,CASE WHEN b.is_sub_order = 0 OR COALESCE(b.amount,0) <= 0 OR NULLIF(TRIM(CAST(b.user_id AS STRING)),'') IS NULL THEN NULL
              WHEN COALESCE(b.prior_valid_sub_cnt,0) = 0 THEN 'FIRST_SUB'
              WHEN b.pay_type_code = 'RENEW' THEN 'RENEWAL_AUTO'
              WHEN b.pay_type_code IN ('UPGRADE','CYCLE_RESET','DOWNGRADE') THEN CONCAT('RENEWAL_',b.pay_type_code)
              WHEN b.pay_type_code IN ('NEW_SUB','RESUBSCRIBE') THEN 'RESUBSCRIBE'
              ELSE 'OTHER' END AS sub_order_type_detail
        ,b.pay_ymd AS p_date
FROM    b3 b
LEFT JOIN fx f
ON      b.cur = f.currency
AND     b.fx_ymd = f.fx_ymd
;
