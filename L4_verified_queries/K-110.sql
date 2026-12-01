-- status: pilot
-- K-110 Web广告渠道CAC（当日/期间注册口径）；M-AD-014。
-- 业务公式已由Section11 DS回复确认；本版两日生产样本已执行，见section11_paid_cac_channels_result.json。
-- 成本按花费日、注册按注册日，按同一日期和ad_platform对应；不是投放日D0注册口径。
-- 复用已纳入的注册日表T-008：cohort_user_cnt只含广告归因注册，不含自然注册。
-- start_date/end_date/as_of_date均为yyyymmdd；默认截到T-2。金额USD，分母0/NULL返回NULL。
-- 保留全部match_level；只取总产品/总首购主行。先汇总渠道成本与渠道注册再相除。
-- 当前按ad_platform输出，如google、bing；SEM/信息流大类的映射另查，不能混用。
-- 成本覆盖（DW-07）：先按 日×渠道 汇总；整期都没有成本的渠道 channel_cac_usd 为NULL（不解释为免费获客）；
--   只有部分日期缺成本时，channel_cac_usd 按已入库成本计算，并输出 cost_missing_days、signup_without_cost_uv，
--   二者>0 时交付须注明成本未齐。
-- 2026-12-01 Claude Code：新增覆盖列，channel_cac_usd 公式未变；新增列尚未生产重跑。
WITH platform_daily AS (
    SELECT p_date AS stat_date, LOWER(ad_platform) AS ad_platform,
           SUM(cost_usd) AS cost_usd, SUM(cohort_user_cnt) AS channel_signup_uv
    FROM mc_prd.ads_pollo_ad_attribution_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date,'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
      AND p_date = TO_CHAR(stat_date,'yyyymmdd')
      AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'),-2,'dd'),'yyyymmdd')
      AND source_end = 'WEB'
      AND product_type = 'ALL' AND is_first_purchase = '汇总'
    GROUP BY p_date, LOWER(ad_platform)
),
channel_totals AS (
    SELECT ad_platform, MIN(stat_date) AS period_start, MAX(stat_date) AS period_end,
           SUM(cost_usd) AS cost_usd, SUM(channel_signup_uv) AS channel_signup_uv,
           COUNT(CASE WHEN cost_usd IS NULL AND channel_signup_uv > 0 THEN 1 END) AS cost_missing_days,
           SUM(CASE WHEN cost_usd IS NULL THEN COALESCE(channel_signup_uv,0) ELSE 0 END) AS signup_without_cost_uv
    FROM platform_daily
    GROUP BY ad_platform
)
SELECT ad_platform, period_start, period_end, cost_usd, channel_signup_uv,
       CAST(cost_usd AS DOUBLE)/NULLIF(channel_signup_uv,0) AS channel_cac_usd,
       cost_missing_days, signup_without_cost_uv
FROM channel_totals ORDER BY ad_platform;
