-- K-124 红人账号库盘点：已接触账号数、已合作账号数，按业务线范围、接触状态、账号平台拆
-- status: pending_review（营销域 S3 2026-12-02 营销域评审人业务建议，待 DS 评审）; owner: 数据组; created: 2026-12-02
-- tables: T-020 红人账号库 dim_pollo_marketing_kol_account_dfp（每日全量快照，只读单个分区）
-- parameters: ${snapshot_date}=yyyymmdd（默认昨日快照；未产出时改用前一天并写明快照日）
-- metrics: M-MKT-007 KOL 已接触账号数（含 KOC 等来源）= contacted_accounts；M-MKT-008 KOL 已合作账号数（含 KOC 等来源）= cooperated_accounts
-- dimensions: D-026 账号平台、D-027 接触状态
-- evidence: L5_evals/evidence/mkt_s3_k124_result.json（快照 20261201）
-- 端别：站外营销数据，不分 Web/App 端。
-- 读法：截至快照日的累计状态，不能按时间窗口统计；带时间窗口的“合作了多少红人”用 M-MKT-002（K-122），没说清先回问（P-47）。
-- 输出三组行（group_type）：
--   TOTAL：全部账号一行，就是 M-MKT-007 / M-MKT-008 的答案；
--   SCOPE：按业务线范围互斥拆分——HAS_KOL_LINE（含 X、JAPAN、LONG_VIDEO、SHORT_VIDEO 任一）、KOC_ONLY（只有运营组 KOC / Earn）、OTHER_ONLY（只有社媒运营 / 广告组）、NO_LINE；
--     几组相加等于 TOTAL；只看 KOL 时取 HAS_KOL_LINE；
--   STATUS：按接触状态拆，状态为空单列（D-027）；PLATFORM：按账号平台拆（D-026）。
-- 防坑：只读单个快照分区（P-46）；business_lines 是多值字段，不能按单条业务线分别计数再相加；
--   已合作账号按 cooperation_cnt > 0，不等于 contact_status = COOPERATED；同一个人在不同平台算多个账号；
--   长视频 Moon/Kelsey 旧表约 270 个 YouTube KOL 不在表内；不能用 coop_median_view_count 分层（P-48）。
WITH acct AS (
    SELECT kol_account_key,
           COALESCE(kol_account_platform, '<NULL>') AS platform,
           COALESCE(contact_status, '<NULL>') AS contact_status,
           CASE WHEN business_lines IS NULL OR TRIM(business_lines) = '' THEN 'NO_LINE'
                WHEN business_lines RLIKE '(^|,)(X|JAPAN|LONG_VIDEO|SHORT_VIDEO)(,|$)' THEN 'HAS_KOL_LINE'
                WHEN business_lines RLIKE '(^|,)(OPS_KOC|EARN_KOC)(,|$)' AND NOT business_lines RLIKE '(^|,)(AD|SOCIAL_OPS)(,|$)' THEN 'KOC_ONLY'
                ELSE 'OTHER_ONLY' END AS scope,
           CASE WHEN cooperation_cnt > 0 THEN 1 ELSE 0 END AS is_cooperated
    FROM mc_prd.dim_pollo_marketing_kol_account_dfp
    WHERE p_date = '${snapshot_date}'
)
SELECT '${snapshot_date}' AS snapshot_date, 'TOTAL' AS group_type, 'ALL' AS group_value,
       COUNT(DISTINCT kol_account_key) AS contacted_accounts,
       COUNT(DISTINCT CASE WHEN is_cooperated = 1 THEN kol_account_key END) AS cooperated_accounts
FROM acct
UNION ALL
SELECT '${snapshot_date}', 'SCOPE', scope,
       COUNT(DISTINCT kol_account_key), COUNT(DISTINCT CASE WHEN is_cooperated = 1 THEN kol_account_key END)
FROM acct GROUP BY scope
UNION ALL
SELECT '${snapshot_date}', 'STATUS', contact_status,
       COUNT(DISTINCT kol_account_key), COUNT(DISTINCT CASE WHEN is_cooperated = 1 THEN kol_account_key END)
FROM acct GROUP BY contact_status
UNION ALL
SELECT '${snapshot_date}', 'PLATFORM', platform,
       COUNT(DISTINCT kol_account_key), COUNT(DISTINCT CASE WHEN is_cooperated = 1 THEN kol_account_key END)
FROM acct GROUP BY platform
ORDER BY group_type, contacted_accounts DESC
LIMIT 200;
