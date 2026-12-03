-- K-128 SEO 自然首访用户：注册数、付费人数、GMV、LTV（D0/D30）、累计人均 GMV，按首页 / 内容页两档和语言拆
-- status: pending_review（营销域 S4 2026-12-02 营销域评审人业务建议，待 DS 评审）; owner: 数据组; created: 2026-12-02
-- tables: T-025 SEO 页面日报 ads_pollo_seo_page_daily_dip
-- parameters: ${start_date}/${end_date}=yyyymmdd（首访日，北京时间，闭区间）；${latest_p}=yyyymmdd（观测日，一般为昨日最新分区）
-- metrics: M-MKT-028 自然首访注册数、M-MKT-029 自然首访付费人数、M-MKT-030 自然首访 GMV、M-MKT-031 自然首访 LTV（D0/D30）、M-MKT-032 累计人均 GMV
-- dimensions: D-031 SEO 页面与语言、D-033 SEO 页面分档
-- evidence: L5_evals/evidence/mkt_s4_k128_result.json（首访日 2026-09-01~09-30 与 11-01~11-30，观测分区 20261201）
-- 端别：只有 Web（SEO 落地页都是网页）。
-- 分档（D-033，S4）：page_group='home' 为各语言首页（normalized_path 为 / 或 /{语言码}），叫“品牌/直接进站”，混着品牌词搜索和直接访问、书签、口碑；
--   'content' 为其余页面，叫“SEO 内容页自然量”，问 SEO 效果默认只给这一档并注明首页一档；'ALL' 为两档合计（= 数仓口径）。locale_code='ALL' 为全部语言汇总行。
-- 窗口（S4）：LTV 只出 D0、D30 固定窗口；D30 只算首访日 + 30 天不晚于观测日的首访日（输出成熟注册数便于核对）；
--   截至观测日的累计叫“累计人均 GMV”，必须写明观测日，不叫 LTV（P-62）。
-- 读法：T-025 每天整段重写 2026-09-01 至今，读首访日对应分区即拿到截至最新分区的值；同一观测日重跑也可能有小幅变化。
-- 防坑：注册和付费列只含首访网址没有广告参数的首访用户，按首访日归属，不能和同一行的 pv、uv 相除（P-56）；GMV 为毛支付金额 USD，不扣退款；
--   首页吸收直接访问，不分档时会高估 SEO（P-63）。
WITH b AS (
    SELECT locale_code,
           CASE WHEN normalized_path = '/' OR normalized_path RLIKE '^/[a-z]{2}/?$' THEN 'home' ELSE 'content' END AS page_group,
           reg_user_cnt, pay_user_cnt_d0, pay_user_cnt_d30, gmv_usd_d0, gmv_usd_d30, gmv_usd_all,
           CASE WHEN TO_CHAR(DATEADD(stat_date, 30, 'dd'), 'yyyymmdd') <= '${latest_p}' THEN 1 ELSE 0 END AS d30_mature
    FROM mc_prd.ads_pollo_seo_page_daily_dip
    WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
      AND TO_CHAR(stat_date, 'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
),
g AS (   -- 每行复制出“本档”和“两档合计”，再复制出“本语言”和“全部语言”
    SELECT locale_code, page_group, reg_user_cnt, pay_user_cnt_d0, pay_user_cnt_d30, gmv_usd_d0, gmv_usd_d30, gmv_usd_all, d30_mature FROM b
    UNION ALL
    SELECT locale_code, 'ALL', reg_user_cnt, pay_user_cnt_d0, pay_user_cnt_d30, gmv_usd_d0, gmv_usd_d30, gmv_usd_all, d30_mature FROM b
),
gl AS (
    SELECT * FROM g
    UNION ALL
    SELECT 'ALL' AS locale_code, page_group, reg_user_cnt, pay_user_cnt_d0, pay_user_cnt_d30, gmv_usd_d0, gmv_usd_d30, gmv_usd_all, d30_mature FROM g
)
SELECT locale_code, page_group, '${latest_p}' AS observed_p_date,
       SUM(reg_user_cnt) AS reg_users,
       SUM(pay_user_cnt_d0) AS pay_users_d0,
       ROUND(SUM(gmv_usd_d0), 2) AS gmv_d0_usd,
       ROUND(SUM(gmv_usd_d0) / NULLIF(SUM(reg_user_cnt), 0), 4) AS ltv_d0_usd,
       SUM(CASE WHEN d30_mature = 1 THEN reg_user_cnt END) AS reg_users_d30_mature,
       SUM(CASE WHEN d30_mature = 1 THEN pay_user_cnt_d30 END) AS pay_users_d30,
       ROUND(SUM(CASE WHEN d30_mature = 1 THEN gmv_usd_d30 END), 2) AS gmv_d30_usd,
       ROUND(SUM(CASE WHEN d30_mature = 1 THEN gmv_usd_d30 END) / NULLIF(SUM(CASE WHEN d30_mature = 1 THEN reg_user_cnt END), 0), 4) AS ltv_d30_usd,
       ROUND(SUM(gmv_usd_all), 2) AS gmv_all_usd,
       ROUND(SUM(gmv_usd_all) / NULLIF(SUM(reg_user_cnt), 0), 4) AS cum_gmv_per_reg_usd
FROM gl
GROUP BY locale_code, page_group
ORDER BY CASE WHEN locale_code = 'ALL' THEN 0 ELSE 1 END, locale_code, page_group
LIMIT 300;
