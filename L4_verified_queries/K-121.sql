-- K-121 在订用户数与活跃在订用户数（Web / App / 总体，逐日）
-- status: pilot（DS 2026-12-02 评审通过）; owner: 数据组; created: 2026-12-02
-- metrics: M-PAY-019 在订用户数、M-USR-006 活跃在订用户数
-- table: T-005 用户活跃日表 ads_pollo_user_active_daily_dip
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径：
--   在订用户数 = 统计日仍持有有效订阅的用户（存量，vpu）；活跃在订用户数 = 当日活跃的在订用户（subscribed_active_user_cnt）。
--   三个维度钉住：client_type 取 WEB、APP、汇总三行（APP = iOS ∪ Android 合并行，不加子端行），country、borderline_tag 取汇总。
--   端（G-20）：总体取汇总行，不用两端相加。多天合计是人日，不是期间去重人数。
-- evidence: L5_evals/evidence/section15_payment_gap_templates_result.json（2026-12-02 生产实跑）
SELECT p_date AS stat_date,
       CASE client_type WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' ELSE '总体' END AS end_type,
       SUM(vpu) AS subscribed_users,
       SUM(subscribed_active_user_cnt) AS subscribed_active_users
FROM mc_prd.ads_pollo_user_active_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(stat_date, 'yyyymmdd') = p_date
  AND client_type IN ('汇总', 'WEB', 'APP')
  AND country = '汇总'
  AND borderline_tag = '汇总'
GROUP BY p_date, client_type
ORDER BY stat_date, end_type;
