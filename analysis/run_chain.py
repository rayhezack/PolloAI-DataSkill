#!/usr/bin/env python3
"""按 analysis/chains.yaml 做两期拆解：标准链路走 LMDI（逐端算因子、校验连乘还原），标准分组拆解走维度下钻 / 两因子 Shapley；输出固定格式表格。
status: pilot（DS 2026-12-03 确认）

用法：
  python3 analysis/run_chain.py active_pay_gmv --base 20261116-20261122 --current 20261123-20261129
  python3 analysis/run_chain.py auto_renew_gmv --base 20261109-20261115 --current 20261116-20261122 --ends 总体   # 默认 7 日窗口
  python3 analysis/run_chain.py submit_pay_by_channel --base 20261116-20261122 --current 20261123-20261129
  python3 analysis/run_chain.py --list
取数经本机 Pollo MaxCompute MCP 只读执行（同实验域回收工具）；已有结果可用 --input-json 复算。
"""
import argparse
import json
import math
import sys
from pathlib import Path

import pandas as pd
import yaml

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(ROOT / "experiment/tools"))
from decompose import drilldown, lmdi, shapley, to_markdown  # noqa: E402  输出格式与 L3_analysis_patterns.md 一致


def load_spec():
    return yaml.safe_load((ROOT / "analysis/chains.yaml").read_text(encoding="utf-8"))


def load_chains():
    spec = load_spec()
    return {c["id"]: c for c in spec["chains"] + spec.get("splits", [])}


def parse_period(text):
    start, end = text.split("-")
    if not (len(start) == len(end) == 8 and start <= end):
        raise SystemExit(f"期间格式应为 yyyymmdd-yyyymmdd：{text}")
    return start, end


def fetch(chain, base, current):
    from ab_recovery import run_query  # 只读执行，结果流式读入内存
    sql = (ROOT / chain["sql"]).read_text(encoding="utf-8")
    sql = "\n".join(line for line in sql.splitlines() if not line.strip().startswith("--"))
    params = {"base_start": base[0], "base_end": base[1], "cur_start": current[0], "cur_end": current[1]}
    for k, v in params.items():
        sql = sql.replace("${%s}" % k, v)
    return run_query(sql.strip().rstrip(";"))


def ratio(row, num, den):
    d = float(row[den])
    return float(row[num]) / d if d else float("nan")


def one_table(rows, spec, end):
    base = rows[(rows["period"] == "base") & (rows["end_type"] == end)]
    cur = rows[(rows["period"] == "current") & (rows["end_type"] == end)]
    if base.empty or cur.empty:
        return None, f"{end}：缺少某一期的数据"
    b, c = base.iloc[0], cur.iloc[0]
    if spec.get("require_closed") and (int(b["days_7d"]) != int(b["days"]) or int(c["days_7d"]) != int(c["days"])):
        return None, (f"{end}：7 日观察期未结束（基准期 {int(b['days_7d'])}/{int(b['days'])} 天、"
                      f"分析期 {int(c['days_7d'])}/{int(c['days'])} 天已成熟），不出 7 日表")
    items = [spec["target"]] + spec["factors"]
    df = pd.DataFrame([{"item": it["name"], "base": ratio(b, it["num"], it["den"]),
                        "current": ratio(c, it["num"], it["den"]), "kind": it["kind"]} for it in items])
    product = {col: math.prod(df[col].iloc[1:]) for col in ("base", "current")}
    gap = max(abs(product[col] / df[col].iloc[0] - 1) for col in ("base", "current"))
    try:
        header, table = lmdi(df, tolerance=1e-9)
    except SystemExit as exc:
        return None, f"{end}：{exc}"
    return (header, table, gap), None


def split_table(rows, spec, end):
    """标准分组拆解：drilldown 按维度值折日均后下钻；shapley 按分组拆提交支付率等率类指标。"""
    part = rows[rows["end_type"] == end]
    base, cur = part[part["period"] == "base"], part[part["period"] == "current"]
    if base.empty or cur.empty:
        return None, f"{end}：缺少某一期的数据"
    items = sorted(set(part["item"]))
    if spec["method"] == "drilldown":
        days_b, days_c = int(base["days"].max()), int(cur["days"].max())
        val = lambda df, i: float(df.loc[df["item"] == i, spec["value"]].sum())
        df = pd.DataFrame([{"item": i, "base": val(base, i), "current": val(cur, i)} for i in items])
        return drilldown(df, days_b, days_c), None
    get = lambda df, i, col: float(df.loc[df["item"] == i, col].sum())
    df = pd.DataFrame([{"item": i, "base_num": get(base, i, spec["num"]), "base_den": get(base, i, spec["den"]),
                        "current_num": get(cur, i, spec["num"]), "current_den": get(cur, i, spec["den"])} for i in items])
    try:
        return shapley(df), None
    except SystemExit as exc:
        return None, f"{end}：{exc}"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("chain", nargs="?")
    ap.add_argument("--base", help="基准期 yyyymmdd-yyyymmdd")
    ap.add_argument("--current", help="分析期 yyyymmdd-yyyymmdd（在基准期之后）")
    ap.add_argument("--ends", help="只输出这些端，逗号分隔（Web / App / 总体）")
    ap.add_argument("--input-json", help="用已保存的取数结果复算，不再取数")
    ap.add_argument("--save-json", help="另存取数结果与表格")
    ap.add_argument("--window", help="续费链窗口：默认取链路的 default_window（7 日）；same_day 为当日，all 为全部")
    ap.add_argument("--list", action="store_true", help="列出全部链路与分组拆解")
    args = ap.parse_args()
    chains = load_chains()

    if args.list or not args.chain:
        for c in chains.values():
            print(f"{c['id']:24s} {c['status']:16s} {c.get('formula') or c['name'] + '（' + c['method'] + '）'}")
        return 0
    chain = chains.get(args.chain) or next((c for c in chains.values() if c["name"] == args.chain), None)
    if chain is None:
        raise SystemExit(f"没有链路 {args.chain}；用 --list 查看")
    if chain["status"] == "formula_only":
        print(f"{chain['name']}：{chain['formula']}")
        print("；".join(chain.get("caveats", [])))
        return 0
    if not (args.base and args.current):
        raise SystemExit("请给出 --base 与 --current 两个期间")
    base, current = parse_period(args.base), parse_period(args.current)
    if base[1] >= current[0]:
        raise SystemExit("基准期要在分析期之前，且不重叠")

    if args.input_json:
        rows = pd.DataFrame(json.loads(Path(args.input_json).read_text())["rows"])
    else:
        rows = fetch(chain, base, current)
    for col in rows.columns:
        if col not in ("period", "end_type", "item"):
            rows[col] = pd.to_numeric(rows[col])

    ends = args.ends.split(",") if args.ends else chain["ends"]
    out = [f"# {chain['name']}：{base[0]}–{base[1]}（基准期）对比 {current[0]}–{current[1]}（分析期）", ""]
    saved = {"chain": chain["id"], "base": args.base, "current": args.current, "rows": rows.to_dict("records"), "tables": []}
    if "method" in chain:  # 标准分组拆解
        out += [("维度下钻：两期折日均，贡献度 = 该行变化 ÷ 合计变化。" if chain["method"] == "drilldown" else
                 "两因子 Shapley：效率 = 平均占比 × 组内率变化，结构 = 占比变化 ×（组平均率 − 整体平均率），只在一期出现或没有分母的组记未归因；各组合计等于整体率变化。")
                + "只解释算术变化，不代表因果。", ""]
        for end in ends:
            result, note = split_table(rows, chain, end)
            if note:
                out += [f"## {end}", "", note, ""]
                continue
            header, table = result
            out += [f"## {end}", "", to_markdown(header, table), ""]
            saved["tables"].append({"window": "main", "end": end, "header": header, "rows": table})
        out += ["说明：" + "；".join(chain.get("caveats", []))]
        print("\n".join(out))
        if args.save_json:
            Path(args.save_json).write_text(json.dumps(saved, ensure_ascii=False, indent=1, default=str))
        return 0
    windows = chain.get("windows") or [{"id": "main", "name": "", "target": chain["target"], "factors": chain["factors"]}]
    want = args.window or chain.get("default_window")
    if want and want != "all":
        windows = [w for w in windows if w["id"] == want]
        if not windows:
            raise SystemExit(f"没有窗口 {want}")
    out += [f"公式：{chain['formula']}。贡献 = LMDI 加法分解（对数平均权重），各因子贡献之和等于目标变化；只解释算术变化，不代表因果。", ""]
    for w in windows:
        for end in ends:
            result, note = one_table(rows, w, end)
            title = f"## {w['name'] + '窗口 · ' if w['name'] else ''}{end}"
            if note:
                out += [title, "", note, ""]
                continue
            header, table, gap = result
            out += [title, "", to_markdown(header, table), "", f"连乘还原误差：{gap:.1e}", ""]
            saved["tables"].append({"window": w["id"], "end": end, "header": header, "rows": table, "reconstruction_gap": gap})
    out += ["说明：" + "；".join(chain.get("caveats", []))]
    print("\n".join(out))
    if args.save_json:
        Path(args.save_json).write_text(json.dumps(saved, ensure_ascii=False, indent=1, default=str))
    return 0


if __name__ == "__main__":
    sys.exit(main())
