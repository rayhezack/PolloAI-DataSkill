-- Pollo Earn 可计入曝光与奖励成本可信度勘查（2026-12-02），快照 20261201。不输出邮箱等个人信息。

-- [x1] 曝光：按来源、窗口、是否合格、是否计入的播放分布
-- 曝光：按来源、窗口、是否合格、是否计入，看播放分布
SELECT source_system, metrics_window, is_exposure_countable, is_qualified, COUNT(*) n,
  SUM(CASE WHEN view_count IS NULL THEN 1 ELSE 0 END) view_null, SUM(CASE WHEN view_count = 0 THEN 1 ELSE 0 END) view_zero,
  SUM(view_count) views, MAX(view_count) max_view,
  SUM(CASE WHEN view_count >= 1000000 THEN 1 ELSE 0 END) ge_1m, SUM(CASE WHEN view_count >= 1000000 THEN view_count END) views_ge_1m
FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201' GROUP BY source_system, metrics_window, is_exposure_countable, is_qualified ORDER BY source_system, metrics_window, is_exposure_countable, is_qualified;

-- [x2] 计入曝光播放最高的 15 条
-- 曝光：计入曝光的帖子里播放最高的 15 条（不输出邮箱）
SELECT source_system, src_id, platform, post_type, campaign_name_std, CAST(published_at AS STRING) pub, metrics_window, is_qualified, view_count, like_count, comment_count, final_amount, status
FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201' AND is_exposure_countable = 1 ORDER BY view_count DESC LIMIT 15;

-- [x3] 成本：按来源、状态、审核、是否合格的金额分布
-- 成本：按来源、状态、审核、是否合格，看最终金额和预估金额的有无
SELECT source_system, COALESCE(status,'<NULL>') status, COALESCE(content_review_status,'<NULL>') review, is_qualified, COUNT(*) n,
  SUM(CASE WHEN final_amount > 0 THEN 1 ELSE 0 END) final_pos, SUM(CASE WHEN final_amount = 0 THEN 1 ELSE 0 END) final_zero, SUM(CASE WHEN final_amount IS NULL THEN 1 ELSE 0 END) final_null,
  ROUND(SUM(final_amount),2) final_sum, SUM(CASE WHEN estimated_amount > 0 THEN 1 ELSE 0 END) est_pos, ROUND(SUM(estimated_amount),2) est_sum,
  CONCAT_WS(',', COLLECT_SET(currency)) currencies, MAX(final_amount) max_final
FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201' GROUP BY source_system, COALESCE(status,'<NULL>'), COALESCE(content_review_status,'<NULL>'), is_qualified ORDER BY source_system, n DESC;

-- [x4] 最终金额最高的 15 条
-- 成本：最终金额最高的 15 条
SELECT source_system, src_id, post_type, campaign_name_std, CAST(published_at AS STRING) pub, status, content_review_status, is_qualified, view_count, final_amount, estimated_amount, currency
FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201' AND final_amount > 0 ORDER BY final_amount DESC LIMIT 15;

-- [x5] 同链接重复
-- 两个来源同链接重复；同一来源同链接重复
SELECT 'cross_source' item, COUNT(*) n FROM (SELECT post_key FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201' AND post_key IS NOT NULL GROUP BY post_key HAVING COUNT(DISTINCT source_system) > 1) a
UNION ALL SELECT 'same_source_dup', COUNT(*) FROM (SELECT source_system, post_key FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201' AND post_key IS NOT NULL GROUP BY source_system, post_key HAVING COUNT(*) > 1) b
UNION ALL SELECT 'post_key_null', COUNT(*) FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201' AND post_key IS NULL;

-- [x6] 按发布月份汇总
-- 按发布月份：计入曝光的播放、合格条数、有最终金额的条数、金额
SELECT SUBSTR(CAST(published_at AS STRING),1,7) m, source_system, COUNT(*) n, SUM(is_qualified) q,
  SUM(CASE WHEN is_exposure_countable=1 THEN view_count END) cviews,
  SUM(CASE WHEN is_qualified=1 AND (final_amount IS NULL OR final_amount=0) THEN 1 ELSE 0 END) q_no_amount,
  SUM(CASE WHEN is_qualified=0 AND final_amount > 0 THEN 1 ELSE 0 END) notq_paid,
  ROUND(SUM(final_amount),2) amt
FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201' GROUP BY SUBSTR(CAST(published_at AS STRING),1,7), source_system ORDER BY m, source_system LIMIT 50;

-- [x7] Earn 投稿与 KOL 合作内容表的重叠
-- Earn 投稿和自家 KOL 合作内容表同一链接的重叠（链接归一后比对）
WITH e AS (SELECT source_system, src_id, post_key, is_qualified, is_exposure_countable, view_count, final_amount FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201'),
k AS (SELECT DISTINCT post_url_key, kol_line, cost_usd, view_count AS kol_view FROM dwd_pollo_marketing_kol_post_dfp WHERE p_date='20261201' AND is_launched=1 AND is_dup_entry=0 AND post_url_key IS NOT NULL)
SELECT e.source_system, k.kol_line, COUNT(DISTINCT e.src_id) posts, SUM(CASE WHEN e.is_exposure_countable=1 THEN e.view_count END) earn_cviews,
       ROUND(SUM(e.final_amount),2) earn_amt, ROUND(SUM(k.cost_usd),2) kol_cost
FROM e JOIN k ON e.post_key = k.post_url_key GROUP BY e.source_system, k.kol_line;

-- [x8] 有金额投稿的单条金额分布
-- 历史表单条最终金额分布（合格且金额>0）
SELECT CASE WHEN final_amount >= 1000 THEN '1000+' WHEN final_amount >= 300 THEN '300-999' WHEN final_amount >= 100 THEN '100-299' ELSE '<100' END bucket,
       COUNT(*) n, ROUND(SUM(final_amount),2) amt, SUM(view_count) views, CONCAT_WS(',', COLLECT_SET(campaign_name_std)) campaigns
FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201' AND final_amount > 0
GROUP BY CASE WHEN final_amount >= 1000 THEN '1000+' WHEN final_amount >= 300 THEN '300-999' WHEN final_amount >= 100 THEN '100-299' ELSE '<100' END;

-- [x9] 主站可提现审核通过但金额为 0 的投稿
-- 主站 available 且审核通过、最终金额 = 0 的投稿：按指标窗口、有无预估金额
SELECT metrics_window, is_exposure_countable, COUNT(*) n, SUM(CASE WHEN estimated_amount>0 THEN 1 ELSE 0 END) est_pos, ROUND(SUM(estimated_amount),2) est, SUM(view_count) views
FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201' AND source_system='earn_post' AND status='available' AND content_review_status='approved' AND final_amount = 0
GROUP BY metrics_window, is_exposure_countable;

-- [cases] 各类问题的 case（最多 5 条，不含个人信息）
WITH b AS (SELECT * FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201'),
k AS (SELECT DISTINCT post_url_key FROM dwd_pollo_marketing_kol_post_dfp WHERE p_date='20261201' AND is_launched=1 AND is_dup_entry=0 AND post_url_key IS NOT NULL),
c AS (
  SELECT 'E1 历史表单条播放超100万' AS case_type, source_system, src_id, CAST(published_at AS STRING) pub, campaign_name_std, is_qualified, view_count, final_amount, status, ROW_NUMBER() OVER (PARTITION BY 1 ORDER BY view_count DESC) rn FROM b WHERE source_system='koc_history_sheet' AND is_exposure_countable=1 AND view_count>=1000000
  UNION ALL SELECT 'E2 历史表不合格却计入曝光', source_system, src_id, CAST(published_at AS STRING), campaign_name_std, is_qualified, view_count, final_amount, status, ROW_NUMBER() OVER (PARTITION BY 1 ORDER BY view_count DESC) FROM b WHERE source_system='koc_history_sheet' AND is_exposure_countable=1 AND is_qualified=0
  UNION ALL SELECT 'E3 主站审核通过还没抓播放', source_system, src_id, CAST(published_at AS STRING), campaign_name_std, is_qualified, view_count, final_amount, status, ROW_NUMBER() OVER (PARTITION BY 1 ORDER BY published_at) FROM b WHERE source_system='earn_post' AND metrics_window='none' AND is_qualified=1
  UNION ALL SELECT 'E4 主站d7窗口但播放为空', source_system, src_id, CAST(published_at AS STRING), campaign_name_std, is_qualified, view_count, final_amount, status, 1 FROM b WHERE source_system='earn_post' AND metrics_window='d7' AND view_count IS NULL
  UNION ALL SELECT 'C1 历史表审核通过合格但金额为0', source_system, src_id, CAST(published_at AS STRING), campaign_name_std, is_qualified, view_count, final_amount, status, ROW_NUMBER() OVER (PARTITION BY 1 ORDER BY view_count DESC) FROM b WHERE source_system='koc_history_sheet' AND status='approved' AND is_qualified=1 AND final_amount=0
  UNION ALL SELECT 'C2 单条奖励1000美元以上', source_system, src_id, CAST(published_at AS STRING), campaign_name_std, is_qualified, view_count, final_amount, status, ROW_NUMBER() OVER (PARTITION BY 1 ORDER BY final_amount DESC) FROM b WHERE final_amount>=1000
  UNION ALL SELECT 'C3 历史表审核拒绝却合格且有金额', source_system, src_id, CAST(published_at AS STRING), campaign_name_std, is_qualified, view_count, final_amount, status, ROW_NUMBER() OVER (PARTITION BY 1 ORDER BY final_amount DESC) FROM b WHERE source_system='koc_history_sheet' AND status='rejected' AND is_qualified=1
  UNION ALL SELECT 'C4 主站已结算审核通过但最终金额0', source_system, src_id, CAST(published_at AS STRING), campaign_name_std, is_qualified, view_count, final_amount, status, ROW_NUMBER() OVER (PARTITION BY 1 ORDER BY published_at) FROM b WHERE source_system='earn_post' AND status='available' AND content_review_status='approved' AND final_amount=0
  UNION ALL SELECT 'X1 Earn投稿同时在KOL合作内容表', b.source_system, b.src_id, CAST(b.published_at AS STRING), b.campaign_name_std, b.is_qualified, b.view_count, b.final_amount, b.status, ROW_NUMBER() OVER (PARTITION BY 1 ORDER BY b.view_count DESC) FROM b JOIN k ON b.post_key=k.post_url_key
)
SELECT case_type, source_system, src_id, pub, campaign_name_std, is_qualified, view_count, final_amount, status FROM c WHERE rn <= 5 ORDER BY case_type, rn LIMIT 100;

-- [counts] 关键规模
SELECT
 SUM(CASE WHEN source_system='koc_history_sheet' AND is_exposure_countable=1 THEN view_count END) hist_cviews,
 SUM(CASE WHEN is_exposure_countable=1 THEN view_count END) all_cviews,
 SUM(CASE WHEN source_system='koc_history_sheet' AND is_exposure_countable=1 AND view_count>=1000000 THEN 1 ELSE 0 END) e1_n,
 SUM(CASE WHEN source_system='koc_history_sheet' AND is_exposure_countable=1 AND view_count>=1000000 THEN view_count END) e1_views,
 SUM(CASE WHEN source_system='koc_history_sheet' AND is_exposure_countable=1 AND is_qualified=0 THEN 1 ELSE 0 END) e2_n,
 SUM(CASE WHEN source_system='koc_history_sheet' AND is_exposure_countable=1 AND is_qualified=0 THEN view_count END) e2_views,
 SUM(CASE WHEN final_amount>0 THEN final_amount END) all_amt,
 SUM(CASE WHEN final_amount>=1000 THEN 1 ELSE 0 END) c2_n, SUM(CASE WHEN final_amount>=1000 THEN final_amount END) c2_amt
FROM dwd_pollo_marketing_earn_post_dfp WHERE p_date='20261201';
