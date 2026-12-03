--MaxCompute SQL
--********************************************************************--
-- 用户域账号维（每日快照）
-- 目标表: dim_pollo_user_account_dfp（不带项目前缀：开发环境写 mc_dev，生产写 mc_prd）
-- 调度: 每日, ${p_date}=业务日; 依赖 mc_prd.dwd_ai_video_pollo_user_dfp、
--       mc_prd.dwd_pollo_marketing_user_acquisition_channel_app_dfp / _web_dfp 当日分区、国家分层维、
--       mc_prd.dim_pollo_common_user_id_mapping_dfp 当日分区、统一渠道维 dim_pollo_marketing_channel_dfp 当日分区（11-03）、
--       mc_prd.dwd_video_pollo_user_moderation_level_dfp 当日分区（11-10）、机器访客事实 dwd_pollo_behavior_bot_visitor_dip 截至当日全部分区（11-24）
--
-- SSOT（规则登记 R08 内部账号、R09 注册与新用户、R10 注册国家、R12 获客渠道）：
--   取代各 DWS / ADS 直读用户镜像后自判「已注册」「注册日」「国家」「内部账号」「渠道」的逻辑。
--   一行 = 一个 User.id（注册账号与 anon- 访客账号都在, 不合并）。
--
-- 口径:
--   is_registered = email 去空格后非空（10-19 实查 email 无空串, 与 ADS-A 的 email IS NOT NULL 等价, 不另设旧口径列）
--   register_date 只对注册账号有值 = date_created 日期; 访客账号的创建时间在 account_create_time（0801 起即首访时间）
--   reg_country_code = 注册国家原值符合两位大写字母则原样, 否则 XX（kpi / 付费画像现行规则）; 原值另存 reg_country_raw
--   is_internal_account = account_type IN (2,12)（2-开发者 / 12-内部用户, 业务表注释为准; 修正口径经营统计剔除并单列）
--   获客渠道: 来源仍是营销域两张渠道表（营销域二期重构前它们是渠道值的唯一实现）; 都没有为 UNKNOWN。
--     渠道列（acquisition_channel / _raw / _source / _class）只对注册账号有效: 两张渠道表只收注册用户, 访客账号（anon-）一律 UNKNOWN;
--     访客账号的渠道看访客首次归因 dwd_pollo_marketing_visitor_attribution_dip 或活跃 DWS（11-11 本人定）。
--     11-03 起两张都有时按「先接触到的算」（首次归因, 原为照搬现行的 App 优先）: Web 首次接触日 = 匿名身份首访日（身份映射维
--     first_visit_date, 按 uid 取最早）与 Web 注册账号创建日取早; App 首次接触 = Adjust 首次安装时间; 日期早的胜,
--     同一天用 Web 注册账号创建时刻与安装时刻比（App 注册的账号没有 Web 时刻, 同一天归 App）。11-02 快照两张都有且渠道不同的
--     其中约一半改为 Web, 其余不变。acquisition_channel_class 为一级渠道（统一渠道维 channel_class, DA 3.1 要求一级渠道）。
--     11-11（DA 4.6, 本人定）: Web 上游表没有渠道证据时记 OTHER, 本表改记 ORGANIC（一级渠道自然量, 与访客首次归因同义）;
--     首访 URL 带 invite_code 的记 INVITE（自有 · 用户邀请）。判定顺序与访客侧一致: 点击 ID > utm_source > 邀请码 > 自然量
--     （前两步由上游完成, 本表只改上游 OTHER 的行）; acquisition_channel_raw 保留上游原值 OTHER。
--     上游判为 YAHOO / YANDEX / OTHER / ORGANIC 且首访 URL 带 yclid 的, 按 yclid 值重判（YSS / YJAD 开头 YAHOO、纯数字 YANDEX、其他 OTHER）, 与访客侧一致。
--
-- 保留 35 天: 每天全量行数大, 400 天快照不可行; 35 天覆盖 30 日留存与 MAU 窗口; 长期历史二期改拉链。
--
-- 内部账号两套规则（10-21 收口到本表, 订单事实等只读不再自算）: is_internal_account = 仓库规则 account_type IN (2,12);
--   is_internal_user_da = DA 规则（4 个固定 UID 或内部邮箱后缀）。以哪套为准待文皓、DA 定（口径收口清单）。
-- 10-21 补（SSOT: 订单事实、任务事实原来各自查用户镜像邮箱、各自把注册端转成 DA 写法）: email、reg_platform 收进本表, 事实表只读。
--   reg_platform（WEB|IOS|ANDROID|UNKNOWN, 全仓统一写法）是注册端的标准列; reg_platform_type（IOS|ANDROID|WEB|UNKNOWN）为老写法,
--   对平期内经营看板在用, 对平期后下游改读 reg_platform 再删除（口径收口清单 `_legacy` 同类处理）。
-- 10-28 补（Ray: 用户信息维表要有国家分层）: country_tier = 注册国家代码查国家分层维 dim_pollo_common_country_tier_nfn,
--   分层规则只在该维实现, 本表只做映射; 查不到按 T2（与该维「清单外为 T2」一致）。register_time 注册时刻（register_date 只到日）。
-- 11-10 补（Ray / 文刚: 业务按 L1/L2/L3 做策略, 与擦边口径对不齐）: moderation_level = 业务库 UserModerationLevel.level 当日快照,
--   即业务风控算出的用户审核等级（业务活动、分群定价、特殊开白模型读这一列）; 定级规则在业务代码 server/utils/moderation-risk.ts,
--   数仓不重算: 非游客、非高风险国家、注册满 7 天、累计订阅付费 > $15(L2) / > $30(L3)、累计成功创作 > 50、
--   最高 4 次色情分 > 0.3(L2) / > 0.5(L3) 且分布在 >= 4 天; 其余 L1。审核实际生效等级另与注册定级下限取高, 本表不取。
--   与擦边标签（dws_pollo_creation_user_borderline_dfp, 只看内容占比）是两套口径, 并存不互相替代。没有定级记录为 NULL（访客账号都没有）。
--
-- DDL:
-- CREATE TABLE IF NOT EXISTS dim_pollo_user_account_dfp (
--   user_id                       STRING     COMMENT '用户ID(User.id, 主键; 含 anon- 访客账号)',
--   etl_time                      TIMESTAMP  COMMENT 'ETL写入时间',
--   is_visitor_account            INT        COMMENT '1-是|0-否；访客账号(id 以 anon- 开头)',
--   is_registered                 INT        COMMENT '1-是|0-否；已注册(email 去空格后非空)',
--   account_create_time           DATETIME   COMMENT '账号创建时间(date_created); 访客账号即首访时间(0801 起)',
--   register_date                 DATE       COMMENT '注册日期(仅已注册账号; = date_created 日期)',
--   reg_country_raw               STRING     COMMENT '注册国家原值(去空格, 空为NULL; 订单收入 ADS、活跃 ADS 新用户用原值)',
--   reg_country_code              STRING     COMMENT '注册国家代码: 两位大写字母原值, 否则 XX',
--   reg_source_raw                STRING     COMMENT '注册来源原值(reg_source)',
--   reg_platform_type             STRING     COMMENT '注册端: IOS|ANDROID|WEB|OTHER|UNKNOWN(注册来源大写后匹配)',
--   account_type                  BIGINT     COMMENT '账号业务类型原值: 0-User|1-Influencer|2-Developer|3-KOC|4-Group|5-CPP|6-Creator|7-Master|8-Agent|12-InternalUser',
--   is_internal_account           INT        COMMENT '1-是|0-否；内部账号(account_type IN (2,12))',
--   is_deleted                    INT        COMMENT '1-是|0-否；账号已删除(业务 deleted)',
--   first_visit_url               STRING     COMMENT '首访落地页URL原值',
--   acquisition_channel           STRING     COMMENT '获客渠道(归一): App、Web 两份渠道记录都有时取先接触到的(11-03 起首次归因, 规则见文件头), 都无为 UNKNOWN; Web 无渠道证据为 ORGANIC、首访带邀请码为 INVITE(11-11, 原 OTHER); 只对注册账号有效, 访客账号看访客首次归因(11-11)',
--   acquisition_channel_raw       STRING     COMMENT '获客渠道原值(与 acquisition_channel 取自同一端); 只对注册账号有效, 访客账号看访客首次归因(11-11)',
--   acquisition_channel_source    STRING     COMMENT '渠道取自哪一端: APP|WEB|UNKNOWN(没有获客记录; 10-30 由 NONE 改; 11-03 起为首次归因胜出的一端); 只对注册账号有效, 访客账号看访客首次归因(11-11)',
--   is_internal_user_da           INT        COMMENT '1-是|0-否；内部 / 测试账号(DA 规则: 4 个固定 UID 或邮箱后缀 @mail.pollo.ai/@pollo.ai/@polloai.com/@hix.ai); 10-21 新增',
--   email                         STRING     COMMENT '邮箱(去空格小写, 空为NULL); 事实表的用户邮箱只读本列; 10-21 新增',
--   reg_platform                  STRING     COMMENT '注册端(全仓统一写法): WEB|IOS|ANDROID|OTHER|UNKNOWN; 由 reg_platform_type 转写, 老列对平期后删除; 10-21 新增',
--   country_tier                  STRING     COMMENT '注册国家分层: T1|T2|T3(国家分层维映射, 清单外及未知为 T2); 10-28 新增',
--   register_time                 DATETIME   COMMENT '注册时间(仅已注册账号; = date_created); 10-28 新增',
--   acquisition_channel_class     STRING     COMMENT '获客一级渠道(统一渠道维 channel_class: SEM|信息流|KOL|品牌加热|社媒|AI引荐|自有|联盟|自然量|其他); 无渠道为 UNKNOWN; 11-03 新增; 只对注册账号有效, 访客账号看访客首次归因(11-11)',
--   moderation_level              STRING     COMMENT '业务用户审核等级: L1|L2|L3(业务库 UserModerationLevel.level 当日快照, 业务风控定级, 策略分层用; 与擦边标签口径不同); 无定级记录为NULL; 11-10 新增',
--   is_bot_account                INT        COMMENT '1-是|0-否；机器流量新建的访客账号(建号当天被机器访客事实判为机器, 规则 R34); 新用户、访客类统计按 0 过滤; 11-24 新增'
-- )
-- COMMENT '用户域账号维(每日快照): 一行=一个User.id(含访客账号); 注册、注册日、注册国家、内部账号、获客渠道的唯一实现; 只取一个分区, 最新=MAX(p_date)'
-- PARTITIONED BY (p_date STRING COMMENT '快照业务日 yyyymmdd; 每分区=当日全量, 只取一个分区')
-- LIFECYCLE 35;
--********************************************************************--
SET odps.sql.hive.compatible = true
;

WITH ch_app AS
(
    SELECT  user_id, acquisition_channel, acquisition_channel_raw, CAST(first_install_time AS DATETIME) AS install_time
    FROM    mc_prd.dwd_pollo_marketing_user_acquisition_channel_app_dfp
    WHERE   p_date = '${p_date}'
)
,ch_web AS
(
    SELECT  user_id, acquisition_channel, acquisition_channel_raw
    FROM    mc_prd.dwd_pollo_marketing_user_acquisition_channel_web_dfp
    WHERE   p_date = '${p_date}'
)
,anon_fv AS
(   -- 注册用户的匿名身份首访日（Web 首次接触）
    SELECT  uid AS user_id, MIN(first_visit_date) AS first_visit_date
    FROM    mc_prd.dim_pollo_common_user_id_mapping_dfp
    WHERE   p_date = '${p_date}'
    AND     uid IS NOT NULL
    AND     first_visit_date IS NOT NULL
    GROUP BY uid
)
,mlv AS
(   -- 业务用户审核等级（11-10）: 业务库一人一行, 但快照按 id 增量合并、看不到源端删除, 偶有同一用户新旧两行（11-09 有 1 人）, 取最近更新的一行
    SELECT  user_id, moderation_level
    FROM    (
                SELECT  user_id, `level` AS moderation_level
                        ,ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY updated_date DESC, id DESC) AS rn
                FROM    mc_prd.dwd_video_pollo_user_moderation_level_dfp
                WHERE   p_date = '${p_date}'
                AND     user_id IS NOT NULL
            ) t
    WHERE   rn = 1
)
,chn AS
(   -- 统一渠道维: 端 × 渠道值 → 一级渠道
    SELECT  source_end, acquisition_channel, channel_class
    FROM    dim_pollo_marketing_channel_dfp
    WHERE   p_date = '${p_date}'
)
INSERT OVERWRITE TABLE dim_pollo_user_account_dfp PARTITION (p_date = '${p_date}')
SELECT  /*+ MAPJOIN(ct, chn) */ u.user_id
        ,CURRENT_TIMESTAMP() AS etl_time
        ,IF(u.user_id LIKE 'anon-%',1,0) AS is_visitor_account
        ,IF(NULLIF(TRIM(CAST(u.email AS STRING)),'') IS NOT NULL,1,0) AS is_registered
        ,u.date_created AS account_create_time
        ,IF(NULLIF(TRIM(CAST(u.email AS STRING)),'') IS NOT NULL,CAST(u.date_created AS DATE),NULL) AS register_date
        ,NULLIF(TRIM(u.reg_country),'') AS reg_country_raw
        ,IF(u.reg_country RLIKE '^[A-Z]{2}$',u.reg_country,'XX') AS reg_country_code
        ,u.reg_source AS reg_source_raw
        ,CASE WHEN NULLIF(UPPER(TRIM(u.reg_source)),'') IS NULL THEN 'UNKNOWN' WHEN UPPER(TRIM(u.reg_source)) IN ('WEB','IOS','ANDROID') THEN UPPER(TRIM(u.reg_source)) ELSE 'OTHER' END AS reg_platform_type   -- 10-30 端: 空为 UNKNOWN, 不在码表为 OTHER
        ,u.account_type
        ,IF(u.account_type IN (2,12),1,0) AS is_internal_account
        ,IF(LOWER(CAST(u.deleted AS STRING)) IN ('true','1'),1,0) AS is_deleted
        ,u.first_visit_url
        ,CASE u.ch_end WHEN 'APP' THEN a.acquisition_channel WHEN 'WEB' THEN u.web_channel ELSE 'UNKNOWN' END AS acquisition_channel
        ,CASE u.ch_end WHEN 'APP' THEN a.acquisition_channel_raw WHEN 'WEB' THEN w.acquisition_channel_raw ELSE 'UNKNOWN' END AS acquisition_channel_raw
        ,u.ch_end AS acquisition_channel_source
        ,IF(u.user_id IN ('cm28h7zg80000mubl7xhyt6h3','cm2wpx67s000moh1yb8ummve2','cm28e14wa000amu8hq8ii3fev','cm8whkg6000a5xs0klzhdr83p')
            OR LOWER(TRIM(CAST(u.email AS STRING))) RLIKE '@(mail\\.pollo\\.ai|pollo\\.ai|polloai\\.com|hix\\.ai)$',1,0) AS is_internal_user_da
        ,NULLIF(LOWER(TRIM(CAST(u.email AS STRING))),'') AS email
        ,CASE WHEN NULLIF(UPPER(TRIM(u.reg_source)),'') IS NULL THEN 'UNKNOWN' WHEN UPPER(TRIM(u.reg_source)) IN ('WEB','IOS','ANDROID') THEN UPPER(TRIM(u.reg_source)) ELSE 'OTHER' END AS reg_platform   -- 10-30 端统一为 WEB|IOS|ANDROID|UNKNOWN
        ,COALESCE(ct.country_tier,'T2') AS country_tier
        ,IF(NULLIF(TRIM(CAST(u.email AS STRING)),'') IS NOT NULL,u.date_created,NULL) AS register_time
        ,COALESCE(chn.channel_class, IF(u.ch_end = 'UNKNOWN','UNKNOWN','其他')) AS acquisition_channel_class
        ,mlv.moderation_level AS moderation_level
        ,IF(bt.user_id IS NULL,0,1) AS is_bot_account   -- 11-24 R34: 机器建的访客账号, 判定只在机器访客事实
FROM    (
            -- 渠道取哪一端（首次归因）: APP|WEB|UNKNOWN
            SELECT  b.*
                    ,CASE   WHEN a.user_id IS NULL AND w.user_id IS NULL THEN 'UNKNOWN'
                            WHEN w.user_id IS NULL THEN 'APP'
                            WHEN a.user_id IS NULL THEN 'WEB'
                            WHEN a.install_time IS NULL THEN 'WEB'
                            WHEN b.web_day IS NULL THEN 'APP'
                            WHEN b.web_day < TO_CHAR(a.install_time,'yyyymmdd') THEN 'WEB'
                            WHEN b.web_day > TO_CHAR(a.install_time,'yyyymmdd') THEN 'APP'
                            WHEN b.web_create_time IS NOT NULL AND b.web_create_time <= a.install_time THEN 'WEB'
                            ELSE 'APP'
                    END AS ch_end
                    -- 11-11（DA 4.6, 本人定）: Web 上游无渠道证据记 OTHER, 改记 ORGANIC（自然量, 与访客首次归因一致）; 首访带邀请码记 INVITE（用户邀请）
                    ,CASE   WHEN UPPER(TRIM(w.acquisition_channel)) IN ('YAHOO','YANDEX','OTHER','ORGANIC') AND b.first_visit_url RLIKE '[?&]yclid='
                            THEN CASE WHEN UPPER(PARSE_URL(b.first_visit_url,'QUERY','yclid')) RLIKE '^(YSS|YJAD)' THEN 'YAHOO' WHEN PARSE_URL(b.first_visit_url,'QUERY','yclid') RLIKE '^[0-9]+$' THEN 'YANDEX' ELSE 'OTHER' END   -- 11-11 yclid 按值判, 与访客首次归因同一规则（上游按 utm_source 判, 无 utm 的雅虎日本 / 有 utm 的 Yandex 会判错）
                            WHEN UPPER(TRIM(w.acquisition_channel)) = 'OTHER'
                            THEN IF(NULLIF(PARSE_URL(b.first_visit_url,'QUERY','invite_code'),'') IS NOT NULL,'INVITE','ORGANIC')
                            ELSE w.acquisition_channel
                    END AS web_channel
            FROM    (
                        SELECT  CAST(x.id AS STRING) AS user_id
                                ,x.email, x.date_created, x.reg_country, x.reg_source, x.account_type, x.deleted, x.first_visit_url
                                ,IF(UPPER(TRIM(x.reg_source)) = 'WEB',CAST(x.date_created AS DATETIME),NULL) AS web_create_time
                                ,CASE   WHEN f.first_visit_date IS NULL THEN IF(UPPER(TRIM(x.reg_source)) = 'WEB',TO_CHAR(x.date_created,'yyyymmdd'),NULL)
                                        WHEN UPPER(TRIM(x.reg_source)) = 'WEB' AND TO_CHAR(x.date_created,'yyyymmdd') < TO_CHAR(f.first_visit_date,'yyyymmdd') THEN TO_CHAR(x.date_created,'yyyymmdd')
                                        ELSE TO_CHAR(f.first_visit_date,'yyyymmdd')
                                END AS web_day
                        FROM    mc_prd.dwd_ai_video_pollo_user_dfp x
                        LEFT JOIN anon_fv f
                        ON      CAST(x.id AS STRING) = f.user_id
                        WHERE   x.p_date = '${p_date}'
                        AND     NULLIF(TRIM(CAST(x.id AS STRING)),'') IS NOT NULL
                    ) b
            LEFT JOIN ch_app a
            ON      b.user_id = a.user_id
            LEFT JOIN ch_web w
            ON      b.user_id = w.user_id
        ) u
LEFT JOIN ch_app a
ON      u.user_id = a.user_id
LEFT JOIN ch_web w
ON      u.user_id = w.user_id
LEFT JOIN chn
ON      chn.source_end = u.ch_end
AND     chn.acquisition_channel = UPPER(TRIM(CASE u.ch_end WHEN 'APP' THEN a.acquisition_channel WHEN 'WEB' THEN u.web_channel END))
LEFT JOIN (SELECT country_code, country_tier FROM dim_pollo_common_country_tier_nfn) ct
ON      IF(u.reg_country RLIKE '^[A-Z]{2}$',u.reg_country,'XX') = ct.country_code
LEFT JOIN mlv
ON      u.user_id = mlv.user_id
LEFT JOIN (   -- 11-24 R34: 机器访客事实里出现过的访客账号（每个机器账号只在建号当天出现一次）
            SELECT  anon_id AS user_id
            FROM    dwd_pollo_behavior_bot_visitor_dip
            WHERE   p_date BETWEEN '20260801' AND '${p_date}'
            GROUP BY anon_id
        ) bt
ON      u.user_id = bt.user_id
;
