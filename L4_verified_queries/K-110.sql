-- K-110 渠道获客成本 CAC：按端 × 广告平台，期间合计
-- status: pilot（DS 2026-12-02 评审确认）; owner: 数据组; created: 2026-11-27; rewritten: 2026-12-01
-- metric: M-AD-014；table: T-010 投放日表 ads_pollo_ad_attribution_delivery_daily_hip
-- parameters: ${start_date}, ${end_date} 为投放日 yyyymmdd 闭区间；${as_of_date} 为取数日 yyyymmdd
-- 口径（DS 2026-12-01）：渠道 CAC = 该渠道花费 ÷ 该渠道当天广告归因注册数（reg_user_cnt_d0），同一张表计算；
--   先按渠道合计花费和注册再相除；注册为 0 时返回 NULL，不当成 0 或“免费获客”。统计截到 T-2。
-- evidence: L5_evals/evidence/section15_cac_delivery_k110_result.json

SELECT source_end,
       LOWER(ad_platform) AS ad_platform,
       MIN(p_date) AS period_start, MAX(p_date) AS period_end,
       SUM(cost_usd) AS cost_usd,
       SUM(reg_user_cnt_d0) AS reg_users,
       SUM(cost_usd) / NULLIF(SUM(reg_user_cnt_d0), 0) AS channel_cac_usd
FROM mc_prd.ads_pollo_ad_attribution_delivery_daily_hip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(stat_date,'yyyymmdd') = p_date
  AND p_date <= TO_CHAR(DATEADD(TO_DATE('${as_of_date}','yyyymmdd'), -2, 'dd'),'yyyymmdd')
GROUP BY source_end, LOWER(ad_platform)
ORDER BY source_end, cost_usd DESC;
