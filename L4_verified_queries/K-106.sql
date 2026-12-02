-- K-106 滚动30日访客活跃数与访客 D1 / D3 / D7 点位留存率（Web / App / 总体，逐日）
-- status: pilot（DS 2026-12-02 评审：同意分端改写，生产重跑总体与指标卡一致）; owner: 数据组; created: 2026-11-26; rewritten: 2026-12-02（DS：所有指标分端）
-- metrics: M-USR-005 滚动30日访客活跃数、M-USR-007 访客Dn点位留存率；M-USR-002 访客UV 作留存分母
-- table: T-005 用户活跃日表 ads_pollo_user_active_daily_dip（数仓已剔机器流量）
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间（UTC+8）
-- 口径：
--   三个维度钉住：client_type 取 WEB、APP、汇总三行（APP = iOS ∪ Android 合并行，不再加 IOS / ANDROID 或 WEB-PC / WEB-H5 子端行），
--     country、borderline_tag 取汇总；总体取汇总行，不用两端相加。
--   滚动30日 = 统计日及之前 29 天的访客去重，不是自然月、不是登录账号 MAU。
--   留存是点位留存（恰好第 N 天回来）；分端时基期和第 N 天在同一端（G-14）。只在 统计日 + N ≤ 昨日 时输出，未成熟返回 NULL，不填 0。
-- evidence: L5_evals/evidence/section15_template_review_result.json（2026-12-02 生产实跑）
SELECT p_date AS stat_date,
       CASE client_type WHEN 'WEB' THEN 'Web' WHEN 'APP' THEN 'App' ELSE '总体' END AS end_type,
       SUM(mau) AS rolling_30d_visitor_active,
       SUM(dau) AS visitor_uv,
       CASE WHEN TO_CHAR(DATEADD(stat_date, 1, 'dd'), 'yyyymmdd') <= TO_CHAR(DATEADD(GETDATE(), -1, 'dd'), 'yyyymmdd')
            THEN SUM(retain_1d) / NULLIF(SUM(dau), 0) END AS visitor_d1_retention,
       CASE WHEN TO_CHAR(DATEADD(stat_date, 3, 'dd'), 'yyyymmdd') <= TO_CHAR(DATEADD(GETDATE(), -1, 'dd'), 'yyyymmdd')
            THEN SUM(retain_3d) / NULLIF(SUM(dau), 0) END AS visitor_d3_retention,
       CASE WHEN TO_CHAR(DATEADD(stat_date, 7, 'dd'), 'yyyymmdd') <= TO_CHAR(DATEADD(GETDATE(), -1, 'dd'), 'yyyymmdd')
            THEN SUM(retain_7d) / NULLIF(SUM(dau), 0) END AS visitor_d7_retention
FROM mc_prd.ads_pollo_user_active_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(stat_date, 'yyyymmdd') = p_date
  AND client_type IN ('汇总', 'WEB', 'APP')
  AND country = '汇总'
  AND borderline_tag = '汇总'
GROUP BY p_date, stat_date, client_type
ORDER BY stat_date, end_type;
