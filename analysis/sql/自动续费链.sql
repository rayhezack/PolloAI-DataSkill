-- ============================================================================
-- 自动续费GMV 链：两期取数（LMDI 输入）
-- 链路（DS 2026-12-03）：自动续费GMV = 到期用户数 × 续订率（UV 口径） × 续订客单价；默认 7 日窗口（renew_7d_auto_amount_usd），当日窗口可选
-- status: pilot（DS 2026-12-03 确认）    reviewed_by: DS    reviewed_at: 2026-12-03    owner: 数据组
-- 参数：${base_start} ${base_end} 基准期，${cur_start} ${cur_end} 分析期（到期日，yyyymmdd 闭区间，UTC+8；基准期在前）
-- 输出：一行 = 期间 × 端（Web / App / 总体）；days 为期间到期日天数，days_7d 为其中 7 日观察期已结束的天数
-- 口径：续费表到期批次（stat_date = 到期日），只看自动扣费；5 个维度除端外全部钉 ALL（P-20）
--   当日：renew_same_day_auto_*（同当日自动续订率卡）；7 日：renew_7d_auto_*，只取 is_7d_closed = 1（P-13）
--   端：platform_type 取 WEB / APP（= iOS + Android）/ ALL，不能把 APP 与 IOS、ANDROID 行相加
-- ============================================================================
SELECT CASE WHEN p_date BETWEEN '${base_start}' AND '${base_end}' THEN 'base' ELSE 'current' END AS period,
       CASE platform_type WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' ELSE '总体' END AS end_type,
       COUNT(DISTINCT p_date) AS days,
       COUNT(DISTINCT CASE WHEN is_7d_closed = 1 THEN p_date END) AS days_7d,
       SUM(expire_user_cnt) AS expire_uv,
       SUM(renew_same_day_auto_user_cnt) AS renew_d0_uv,
       SUM(renew_same_day_auto_amount_usd) AS renew_d0_amt,
       SUM(CASE WHEN is_7d_closed = 1 THEN expire_user_cnt ELSE 0 END) AS expire_uv_7d,
       SUM(CASE WHEN is_7d_closed = 1 THEN renew_7d_auto_user_cnt ELSE 0 END) AS renew_7d_uv,
       SUM(CASE WHEN is_7d_closed = 1 THEN renew_7d_auto_amount_usd ELSE 0 END) AS renew_7d_amt
FROM mc_prd.ads_pollo_transaction_renewal_cohort_daily_dip
WHERE p_date BETWEEN '${base_start}' AND '${cur_end}'
  AND TO_CHAR(stat_date, 'yyyymmdd') = p_date
  AND (p_date BETWEEN '${base_start}' AND '${base_end}' OR p_date BETWEEN '${cur_start}' AND '${cur_end}')
  AND platform_type IN ('ALL', 'WEB', 'APP')
  AND plan_cycle = 'ALL' AND plan_tier = 'ALL' AND renew_stage = 'ALL' AND borderline_tag = 'ALL'
GROUP BY CASE WHEN p_date BETWEEN '${base_start}' AND '${base_end}' THEN 'base' ELSE 'current' END,
         CASE platform_type WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' ELSE '总体' END;
