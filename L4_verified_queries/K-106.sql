-- K-106 滚动30日访客活跃数与访客D1/D3/D7点位留存率
-- status: pending_review; owner: 数据组; created: 2026-11-26
-- definitions: M-USR-005、M-USR-007；T-005 汇总行；UTC+8。
-- parameters: ${start_date}, ${end_date}，yyyymmdd 闭区间。证据：L5_evals/evidence/section07_user_retention_sample*.
-- D_N 仅在 stat_date + N <= 昨日 时输出（M-USR-007）；未成熟返回 NULL，不填 0。
-- 2026-12-01 Claude Code：把成熟度判断写进 SQL，不再只依赖表内未成熟值为 NULL；尚未生产重跑。
SELECT p_date, stat_date, SUM(mau) AS rolling_30d_visitor_active,
       SUM(dau) AS visitor_uv,
       CASE WHEN TO_CHAR(DATEADD(stat_date,1,'dd'),'yyyymmdd') <= TO_CHAR(DATEADD(GETDATE(),-1,'dd'),'yyyymmdd') THEN SUM(retain_1d) END AS retain_1d,
       CASE WHEN TO_CHAR(DATEADD(stat_date,3,'dd'),'yyyymmdd') <= TO_CHAR(DATEADD(GETDATE(),-1,'dd'),'yyyymmdd') THEN SUM(retain_3d) END AS retain_3d,
       CASE WHEN TO_CHAR(DATEADD(stat_date,7,'dd'),'yyyymmdd') <= TO_CHAR(DATEADD(GETDATE(),-1,'dd'),'yyyymmdd') THEN SUM(retain_7d) END AS retain_7d,
       CASE WHEN TO_CHAR(DATEADD(stat_date,1,'dd'),'yyyymmdd') <= TO_CHAR(DATEADD(GETDATE(),-1,'dd'),'yyyymmdd') THEN CAST(SUM(retain_1d) AS DOUBLE) / NULLIF(SUM(dau), 0) END AS visitor_d1_retention,
       CASE WHEN TO_CHAR(DATEADD(stat_date,3,'dd'),'yyyymmdd') <= TO_CHAR(DATEADD(GETDATE(),-1,'dd'),'yyyymmdd') THEN CAST(SUM(retain_3d) AS DOUBLE) / NULLIF(SUM(dau), 0) END AS visitor_d3_retention,
       CASE WHEN TO_CHAR(DATEADD(stat_date,7,'dd'),'yyyymmdd') <= TO_CHAR(DATEADD(GETDATE(),-1,'dd'),'yyyymmdd') THEN CAST(SUM(retain_7d) AS DOUBLE) / NULLIF(SUM(dau), 0) END AS visitor_d7_retention
FROM mc_prd.ads_pollo_user_active_daily_dip
WHERE p_date BETWEEN '${start_date}' AND '${end_date}'
  AND TO_CHAR(stat_date, 'yyyymmdd') BETWEEN '${start_date}' AND '${end_date}'
  AND client_type = '汇总' AND country = '汇总' AND borderline_tag = '汇总'
GROUP BY p_date, stat_date ORDER BY p_date;
