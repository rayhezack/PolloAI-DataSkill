-- K-133 排期中的 KOL 合作：已登记、还没上线的合作内容数和账号数（截至快照日）
-- status: pending_review（营销域逐卡评审 2026-12-02 营销域评审人业务建议，待 DS 评审）; owner: 数据组; created: 2026-12-02
-- tables: T-018 自家 KOL 合作内容表 dwd_pollo_marketing_kol_post_dfp（每日全量快照，只读单个分区）
-- parameters: ${snapshot_date}=yyyymmdd（默认昨日快照）
-- metrics: M-MKT-042 KOL 排期合作内容数（scheduled_posts）、M-MKT-043 KOL 排期合作账号数（scheduled_kol_accounts，另给其中从没发布过的 never_published_accounts）；dimensions: D-025 业务线
-- evidence: L5_evals/evidence/mkt_cards_s3_result.json（快照 20261201）
-- 端别：站外营销数据，不分 Web/App 端。
-- 读法：is_launched = 0 是已登记、还没发布的排期行；只有 X 组、日本营销部的飞书表登记排期，短视频、长视频没有排期数据；
--   表里没有签约日，排期行大多没有上线日，只能看截至快照日还没发的，不能按时间窗口统计。和已发布的 M-MKT-001/002 分开看；排期账号和发布账号有重合（同一红人前一条已发、下一条在排期），两个数不能相加（P-47）。
WITH published AS (   -- 截至快照日发布过内容的账号
    SELECT DISTINCT kol_account_key
    FROM mc_prd.dwd_pollo_marketing_kol_post_dfp
    WHERE p_date = '${snapshot_date}' AND is_launched = 1 AND is_dup_entry = 0 AND kol_account_key IS NOT NULL
)
SELECT COALESCE(s.kol_line, '合计') AS kol_line,
       COUNT(DISTINCT s.kol_post_id) AS scheduled_posts,
       COUNT(DISTINCT s.kol_account_key) AS scheduled_kol_accounts,
       COUNT(DISTINCT CASE WHEN s.kol_account_key IS NOT NULL AND p.kol_account_key IS NULL THEN s.kol_account_key END) AS never_published_accounts,
       COUNT(DISTINCT CASE WHEN s.kol_account_key IS NULL THEN s.kol_post_id END) AS posts_without_account,
       COUNT(DISTINCT CASE WHEN s.published_date IS NOT NULL THEN s.kol_post_id END) AS with_planned_date,
       COUNT(DISTINCT CASE WHEN s.cost_usd IS NOT NULL THEN s.kol_post_id END) AS with_cost,
       ROUND(SUM(s.cost_usd), 2) AS cost_usd_lower_bound
FROM mc_prd.dwd_pollo_marketing_kol_post_dfp s
LEFT JOIN published p ON s.kol_account_key = p.kol_account_key
WHERE s.p_date = '${snapshot_date}'
  AND s.is_launched = 0 AND s.is_dup_entry = 0
GROUP BY s.kol_line
GROUPING SETS ((s.kol_line), ())
ORDER BY scheduled_posts DESC;
