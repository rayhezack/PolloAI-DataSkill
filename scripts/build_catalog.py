#!/usr/bin/env python3
"""生成全库指标卡总览：review/Section15_全库指标卡总览.md。

每个指标一张卡：含义、算法、用表、口径、时间、单位、状态、限制、实跑、同义词、取数模板，以及可运行的 SQL。
- 用户、创作、广告、Agent 四个域：卡片原样取自各域全览（已逐张评审、已分端、已实跑），再补一行“取数模板”。
- 支付域：各域全览里没有逐卡 SQL，卡片由 L2_metrics/payment.yaml 生成，SQL 指向取数模板和输出列。
- 文末附全部在用取数模板的完整 SQL。
口径一改，先改指标卡、全览和模板，再重跑本脚本：python3 scripts/build_catalog.py
"""
import glob
import re
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "review" / "Section15_全库指标卡总览.md"
STATUS = {"pilot": "可试用", "draft": "草稿", "deprecated": "暂停", "pending_review": "待审", "verified": "已验收"}
DOMAINS = [
    ("payment", "支付域", None),
    ("user", "用户域", "review/Section15_用户域指标卡全览.md"),
    ("creation", "创作域", "review/Section15_创作域指标卡全览.md"),
    ("ads", "广告域", "review/Section15_广告域指标卡全览.md"),
    ("agent", "Agent 域", "review/Section15_Agent域指标卡全览.md"),
]
# 支付域：指标 → (模板, 输出列或取法)
PAY_SQL = {
    "M-PAY-001": ("K-113", "`pay_gmv_usd`"), "M-PAY-002": ("K-113", "`net_gmv_usd`"),
    "M-PAY-003": ("K-113", "`refund_usd`"), "M-PAY-004": ("K-113", "`refund_rate`"),
    "M-PAY-005": ("K-113", "`pay_orders`"), "M-PAY-006": ("K-113", "`pay_users`"),
    "M-PAY-007": ("K-113", "`pay_gmv_usd` ÷ `pay_orders`"), "M-PAY-008": ("K-113", "`pay_gmv_usd` ÷ `pay_users`"),
    "M-PAY-009": ("K-113", "期间合计行 `pay_gmv_usd` ÷ 自然日天数"),
    "M-PAY-010": ("K-118", "`pay_type = NEW_SUB` 行的 `users`"), "M-PAY-011": ("K-118", "`pay_type = NEW_SUB` 行的 `gmv_usd`"),
    "M-PAY-036": ("K-118", "`pay_type = NEW_SUB` 行的 `orders`"),
    "M-PAY-037": ("K-118", "`pay_type = ADDON` 行的 `gmv_usd`"), "M-PAY-038": ("K-118", "`pay_type = ADDON` 行的 `orders`"),
    "M-PAY-039": ("K-118", "`pay_type = UPGRADE` 行的 `gmv_usd`"), "M-PAY-040": ("K-118", "`pay_type = UPGRADE` 行的 `orders`"),
    "M-PAY-028": ("K-118", "`pay_type = RENEW` 行的 `gmv_usd`"), "M-PAY-029": ("K-118", "`pay_type = RENEW` 行的 `users`"),
    "M-PAY-030": ("K-118", "`pay_type = RENEW` 行的 `orders`"),
    "M-PAY-012": ("K-119", "`paywall_active_uv`"), "M-PAY-013": ("K-119", "`paywall_expose_rate`"),
    "M-PAY-014": ("K-119", "`paywall_submit_rate`"), "M-PAY-015": ("K-119", "`submit_pay_rate`"),
    "M-PAY-016": ("K-115", "`expire_users`"), "M-PAY-031": ("K-115", "`expire_amount_usd`"),
    "M-PAY-020": ("K-115", "`sd_auto_renewal_rate`"), "M-PAY-032": ("K-115", "`sd_auto_amount_renewal_rate`"),
    "M-PAY-017": ("K-115", "`r7_auto_renewal_rate`"), "M-PAY-018": ("K-115", "`r7_auto_amount_usd`"),
    "M-PAY-033": ("K-115", "`r7_auto_amount_renewal_rate`"),
    "M-PAY-022": ("K-115", "`sd_all4_amount_usd`（财务口径）"), "M-PAY-024": ("K-115", "`sd_fin_renewal_rate`（财务口径）"),
    "M-PAY-034": ("K-115", "`sd_fin_amount_renewal_rate`（财务口径）"), "M-PAY-023": ("K-115", "`r7_all4_amount_usd`（财务口径）"),
    "M-PAY-021": ("K-115", "`r7_fin_renewal_rate`（财务口径）"), "M-PAY-035": ("K-115", "`r7_fin_amount_renewal_rate`（财务口径）"),
    "M-PAY-025": ("K-120", "`paydate_refund_usd`"), "M-PAY-026": ("K-120", "`paydate_refund_rate`"),
    "M-PAY-027": ("K-120", "`paydate_net_gmv_usd`"), "M-PAY-019": ("K-121", "`subscribed_users`"),
}
LAST_SQL = [None]  # 支付域分析工具卡：证据写“同上”时沿用
PAY_DETAIL = {"M-PAY-001", "M-PAY-002", "M-PAY-003", "M-PAY-004"}  # iOS / Android 明细另见 K-116


def load_metrics():
    out = []
    for f in sorted(glob.glob(str(ROOT / "L2_metrics" / "*.yaml"))):
        d = yaml.safe_load(open(f, encoding="utf-8"))
        items = d["metrics"] if isinstance(d, dict) else d
        for m in items:
            m["_domain"] = Path(f).stem
            out.append(m)
    return out


def load_tables():
    t = {}
    for f in glob.glob(str(ROOT / "L1_datasets" / "*.yaml")):
        d = yaml.safe_load(open(f, encoding="utf-8"))
        t[d["id"]] = d["table"].replace("mc_prd.", "")
    return t


def ids_in(text):
    out = set()
    for m in re.finditer(r"M-([A-Z]+)-(\d{3})((?:/\d{3})*)", text):
        out.add(f"M-{m.group(1)}-{m.group(2)}")
        out.update(f"M-{m.group(1)}-{x}" for x in re.findall(r"\d{3}", m.group(3)))
    return out


def load_templates():
    tpl = {}
    for f in sorted(glob.glob(str(ROOT / "L4_verified_queries" / "K-*.sql"))):
        s = open(f, encoding="utf-8").read()
        k = Path(f).stem
        st = re.search(r"status: (\w+)", s).group(1)
        if st == "deprecated":
            continue
        head = "\n".join(line for line in s.splitlines() if line.startswith("--"))
        ids = ids_in(head)
        if k == "K-115":  # 文件头注明当日续费三指标按付款日另取
            ids -= {"M-PAY-028", "M-PAY-029", "M-PAY-030"}
        title = re.sub(r"^--\s*K-\d+\s*", "", s.splitlines()[0])
        tpl[k] = dict(status=st, ids=ids, title=title, short=re.split(r"[：（]", title)[0], sql=s.strip())
    return tpl


def card_blocks(path):
    """各域全览里的卡片：### 标题（ID） 到下一个 ### / ## 之前。"""
    s = (ROOT / path).read_text(encoding="utf-8")
    blocks = {}
    for m in re.finditer(r"\n### (.*?)\n(.*?)(?=\n### |\n## |\Z)", s, re.S):
        title, body = m.group(1), m.group(2)
        ids = re.findall(r"M-[A-Z]+-\d{3}", title)
        if ids and "| 项目 | 内容 |" in body:
            for i in ids:
                blocks[i] = (title, body.strip())
    rules = re.search(r"\n## 所有指标共用的规则\n(.*?)(?=\n## )", s, re.S)
    return blocks, rules.group(1).strip() if rules else ""


def tpl_ref(tpl, keys):
    return "；".join(f"[{tpl[k]['short']}（{k}）](#模板-{k.lower()})" for k in keys)


def pay_card(m, tables, tpl):
    i = m["id"]
    if i not in PAY_SQL:  # 不在取数模板里的卡（如分析工具新增）：指向证据里写的 SQL 文件
        ev = " ".join(str(e) for e in (m.get("evidence") or []))
        paths = re.findall(r"analysis/sql/[^\s，、）)]+?\.sql", ev)
        if paths:
            LAST_SQL[0] = paths[0]
        elif "同上" in ev and LAST_SQL[0]:  # 证据写“同上”时沿用上一张卡的 SQL
            paths = [LAST_SQL[0]]
        PAY_SQL[i] = (None, f"[{paths[0]}](../{paths[0]})" if paths else "**缺：只有指标卡公式**")
    k, col = PAY_SQL[i]
    filters = "；".join(m.get("filters") or [])
    filters = (filters + "；" if filters else "") + "端：Web / App / 总体（G-20），App = iOS + Android，未知单列计入总体"
    evid = [str(e) for e in (m.get("evidence") or [])]
    pick = [e for e in evid if "分端实跑" in e] or [e for e in evid if re.search(r"实跑|核查|生产", e) and re.search(r"[\d,]{4,}|%|\$", e)]
    run = re.sub(r"^2026-12-02 分端实跑（[^）]*）：", "", pick[-1]) if pick else "见模板证据"
    rows = [
        ("含义", m.get("definition") or m["name"]),
        ("算法", f"`{str(m.get('expr', '')).strip()}`"),
        ("用表", f"`{tables.get(m.get('table'), m.get('table'))}`"),
        ("口径", filters),
        ("时间", m.get("time_axis") or "统计日（UTC+8）"),
        ("单位", m.get("unit") or ""),
        ("状态", STATUS.get(m["status"], m["status"])),
    ]
    if m.get("disclaimer"):
        rows.append(("限制", m["disclaimer"]))
    rows.append(("实跑", run))
    if m.get("synonyms"):
        rows.append(("用户这样问也指它", "、".join(m["synonyms"])))
    sql = f"{tpl_ref(tpl, [k])}，取 {col}" if k else f"分析工具 SQL：{col}"
    if i in PAY_DETAIL:
        sql += f"；iOS / Android 明细用 {tpl_ref(tpl, ['K-116'])}"
    rows.append(("取数 SQL", sql))
    body = "| 项目 | 内容 |\n|---|---|\n" + "\n".join(f"| {a} | {str(b).replace('|', '／').replace(chr(10), ' ')} |" for a, b in rows)
    return f"### {m['name']}（{i}）\n\n{body}\n"


def main():
    metrics, tables, tpl = load_metrics(), load_tables(), load_templates()
    m2t = {}
    for k, v in tpl.items():
        for i in v["ids"]:
            m2t.setdefault(i, []).append(k)
    pilot = [m for m in metrics if m["status"] == "pilot"]
    out = [
        "# 全库指标卡总览",
        "",
        "由 `scripts/build_catalog.py` 从指标卡、各域全览和取数模板生成，口径改动后重跑即可同步，不要手改本文件。编号只在括号里。",
        "",
        f"**共 {len(metrics)} 个指标，可试用 {len(pilot)} 个，全部有可运行的 SQL（取数模板或卡片 SQL），都按 Web / App / 总体出数；草稿和暂停的 {len(metrics) - len(pilot)} 个不出数。**",
        "",
        "怎么读：每张卡先看含义和口径，再看“取数 SQL”。用户、创作、广告、Agent 四个域的卡片下面直接附 SQL；支付域没有逐卡 SQL，卡片写明用哪个取数模板、取哪一列，模板全文在文末附录。",
        "",
        "## 一、取数模板一览",
        "",
        "| 模板 | 覆盖的指标 | 状态 |",
        "|---|---|---|",
    ]
    names = {m["id"]: m["name"] for m in metrics}
    for k, v in tpl.items():
        cov = "、".join(names[i] for i in sorted(v["ids"]) if i in names)
        out.append(f"| [{v['short']}（{k}）](#模板-{k.lower()}) | {cov} | {STATUS.get(v['status'], v['status'])} |")
    out.append("")
    sec = "二三四五六七八"
    for n, (dom, label, path) in enumerate(DOMAINS):
        ms = [m for m in metrics if m["_domain"] == dom]
        out += [f"## {sec[n]}、{label}（{len(ms)} 个）", ""]
        if path:
            blocks, rules = card_blocks(path)
            out += [f"口径细节和维度见 [{label}全览]({Path(path).name})。", ""]
            if rules:
                out += ["**共用规则**", "", rules, ""]
            for m in ms:
                if m["id"] not in blocks:
                    out += [f"### {m['name']}（{m['id']}）", "", f"状态：{STATUS.get(m['status'], m['status'])}；全览中没有卡片。", ""]
                    continue
                title, body = blocks[m["id"]]
                if m["id"] in m2t:
                    body = re.sub(r"(\n\| 用户这样问也指它 \|[^\n]*)", r"\1" + "\n| 取数模板 | " + tpl_ref(tpl, m2t[m["id"]]).replace("\\", "\\\\") + " |", body, count=1) \
                        if "| 用户这样问也指它 |" in body else body
                out += [f"### {title}", "", body, ""]
        else:
            out += ["口径细节见 [支付域口径总览](Section15_支付域口径总览.md)。", "",
                    "**共用规则**：有效订单 `is_valid_order = 1`（已排除内部和测试账号）；大盘含 API；金额 USD、实付含税款和服务费；北京时间，分区和业务日期同时限定；"
                    "App = iOS + Android，未知单列；续费表五个维度每个都要指定。", ""]
            for m in ms:
                out.append(pay_card(m, tables, tpl))
    out += ["## 附录：取数模板全文", ""]
    for k, v in tpl.items():
        out += [f"### 模板 {k}", "", f"{v['title']}（`L4_verified_queries/{k}.sql`，{STATUS.get(v['status'], v['status'])}）", "", "```sql", v["sql"], "```", ""]
    OUT.write_text("\n".join(out).rstrip() + "\n", encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)}: {len(metrics)} metrics, {len(tpl)} templates")


if __name__ == "__main__":
    main()
