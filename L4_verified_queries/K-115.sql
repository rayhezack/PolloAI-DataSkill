-- K-115 续订/续费日报：当日与 7 日，默认口径（自动扣费）+ 财务口径（四类合计），Web / App / 总体
-- status: pilot（DS 2026-12-02 评审：同意分端改写，生产重跑总体与指标卡一致）; owner: 数据组; created: 2026-12-01; rewritten: 2026-12-02（DS：所有指标分端）
-- table: T-003 续费表 ads_pollo_transaction_renewal_cohort_daily_dip（端取 WEB、APP、ALL 三行，其余四个维度取 ALL）
-- 端（G-20）：续费表 platform_type，APP 是 IOS + ANDROID 的汇总行，ALL 为总体（表内已去重，不用两端相加）。
-- parameters: ${start_date}, ${end_date} 为日期 yyyymmdd 闭区间；${as_of_date} 为取数日 yyyymmdd
-- 口径（DS 2026-12-01）：
--   默认口径只看自动扣费：当日自动续订率、当日金额续费率（及其到期批次分子）；7日续费金额、7日续订率、7日金额续费率。
--   财务口径（用户明确要求时才给）：四类合计（自动扣费、升级、降级、周期重置），当期与 7 日都输出。
--   分母：到期用户数、到期应续金额。
--   当日字段按到期批次计（当天到期订阅在 [到期−1, 到期] 内续上的那一笔），是当日续订率的分子（数仓确认维持）。
--   当天发生的全部自动扣费金额/订单/用户不用本模板，按付款日从订单表取（M-PAY-028/029/030）。
--   7 日指标只用观察窗已满 7 天的日期，未满的输出 NULL；期间合计的 7 日指标只汇总已满 7 天的日期。
--   跨日人数相加为“用户·天”，不是期间去重人数。
-- metrics: 默认 M-PAY-020/032、M-PAY-018/017/033；财务 M-PAY-022/024/034、M-PAY-023/021/035；分母 M-PAY-016/031
--   （sd_auto_* 是到期批次的当日分子，不是“当日续费金额 / 订单 / 用户”M-PAY-028/029/030，后者按付款日从订单表取）
-- evidence: L5_evals/evidence/section15_cohort_renewal_k115_result.json（2026-12-02 分端版生产实跑 20261030~31，总体与 12-01 版一致）

WITH daily AS (
    SELECT p_date                              AS stat_date,
           CASE platform_type WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' ELSE '总体' END AS end_type,
           MAX(is_7d_closed)                   AS is_7d_closed,
           SUM(expire_user_cnt)                AS expire_users,
           SUM(expire_amount_usd)              AS expire_amount_usd,
           -- 当日：自动扣费
           SUM(renew_same_day_auto_amount_usd) AS sd_auto_amount_usd,
           SUM(renew_same_day_auto_user_cnt)   AS sd_auto_users,
           SUM(renew_same_day_auto_sub_cnt)    AS sd_auto_orders,
           -- 当期：四类合计（财务口径）
           SUM(renew_same_day_amount_usd)      AS sd_all4_amount_usd,
           SUM(renew_same_day_user_cnt)        AS sd_all4_users,
           -- 7 日：自动扣费
           SUM(renew_7d_auto_amount_usd)       AS r7_auto_amount_usd,
           SUM(renew_7d_auto_user_cnt)         AS r7_auto_users,
           -- 7 日：四类合计（财务口径）
           SUM(renew_7d_amount_usd)            AS r7_all4_amount_usd,
           SUM(renew_7d_user_cnt)              AS r7_all4_users
    FROM mc_prd.ads_pollo_transaction_renewal_cohort_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') = p_date
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'),-1,'dd'),'yyyymmdd')
      AND platform_type IN ('ALL', 'WEB', 'APP') AND plan_cycle = 'ALL' AND plan_tier = 'ALL'
      AND renew_stage = 'ALL' AND borderline_tag = 'ALL'
    GROUP BY p_date, platform_type
)
SELECT 'daily' AS row_type, stat_date AS period_start, stat_date AS period_end, end_type,
       expire_users, expire_amount_usd,
       -- 默认口径：当日
       sd_auto_amount_usd, sd_auto_users, sd_auto_orders,
       sd_auto_users / NULLIF(expire_users, 0)               AS sd_auto_renewal_rate,
       sd_auto_amount_usd / NULLIF(expire_amount_usd, 0)     AS sd_auto_amount_renewal_rate,
       -- 默认口径：7 日
       IF(is_7d_closed = 1, r7_auto_amount_usd, NULL)                         AS r7_auto_amount_usd,
       IF(is_7d_closed = 1, r7_auto_users / NULLIF(expire_users, 0), NULL)     AS r7_auto_renewal_rate,
       IF(is_7d_closed = 1, r7_auto_amount_usd / NULLIF(expire_amount_usd, 0), NULL) AS r7_auto_amount_renewal_rate,
       -- 财务口径：当期
       sd_all4_amount_usd,
       sd_all4_users / NULLIF(expire_users, 0)               AS sd_fin_renewal_rate,
       sd_all4_amount_usd / NULLIF(expire_amount_usd, 0)     AS sd_fin_amount_renewal_rate,
       -- 财务口径：7 日
       IF(is_7d_closed = 1, r7_all4_amount_usd, NULL)                         AS r7_all4_amount_usd,
       IF(is_7d_closed = 1, r7_all4_users / NULLIF(expire_users, 0), NULL)     AS r7_fin_renewal_rate,
       IF(is_7d_closed = 1, r7_all4_amount_usd / NULLIF(expire_amount_usd, 0), NULL) AS r7_fin_amount_renewal_rate
FROM daily
UNION ALL
SELECT 'period_total', MIN(stat_date), MAX(stat_date), end_type,
       SUM(expire_users), SUM(expire_amount_usd),
       SUM(sd_auto_amount_usd), SUM(sd_auto_users), SUM(sd_auto_orders),
       SUM(sd_auto_users) / NULLIF(SUM(expire_users), 0),
       SUM(sd_auto_amount_usd) / NULLIF(SUM(expire_amount_usd), 0),
       SUM(IF(is_7d_closed = 1, r7_auto_amount_usd, NULL)),
       SUM(IF(is_7d_closed = 1, r7_auto_users, NULL)) / NULLIF(SUM(IF(is_7d_closed = 1, expire_users, NULL)), 0),
       SUM(IF(is_7d_closed = 1, r7_auto_amount_usd, NULL)) / NULLIF(SUM(IF(is_7d_closed = 1, expire_amount_usd, NULL)), 0),
       SUM(sd_all4_amount_usd),
       SUM(sd_all4_users) / NULLIF(SUM(expire_users), 0),
       SUM(sd_all4_amount_usd) / NULLIF(SUM(expire_amount_usd), 0),
       SUM(IF(is_7d_closed = 1, r7_all4_amount_usd, NULL)),
       SUM(IF(is_7d_closed = 1, r7_all4_users, NULL)) / NULLIF(SUM(IF(is_7d_closed = 1, expire_users, NULL)), 0),
       SUM(IF(is_7d_closed = 1, r7_all4_amount_usd, NULL)) / NULLIF(SUM(IF(is_7d_closed = 1, expire_amount_usd, NULL)), 0)
FROM daily
GROUP BY end_type
ORDER BY row_type, period_start, end_type;
