-- 题库用户域补充题证据：11/30 Web-PC、Web-H5、Web 访客UV（用户活跃日表，子端行 11-25 起才有）；2026-12-03，UTC+8
-- 口径：访客UV（M-USR-002）；国家、擦边钉在汇总；子端两边各算，两端都用过的访客两边都计
SELECT client_type, SUM(dau) AS visitor_uv
FROM mc_prd.ads_pollo_user_active_daily_dip
WHERE p_date = '20261130'
  AND TO_CHAR(stat_date, 'yyyymmdd') = p_date
  AND client_type IN ('WEB', 'WEB-PC', 'WEB-H5')
  AND country = '汇总'
  AND borderline_tag = '汇总'
GROUP BY client_type
ORDER BY client_type
