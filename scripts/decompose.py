#!/usr/bin/env python3
"""两期对比的三种拆解，输出格式固定（L3_analysis_patterns.md「输出格式」）。

  drilldown  维度下钻：可加总指标（如 GMV）按维度拆，给各维度值的变化与贡献度
  lmdi       链路拆解：目标 = 因子连乘（如 主动付费GMV = 登录访问UV × 曝光率 × 提交率 × 提交支付率 × 客单价），LMDI 加法分解
  shapley    两因子 Shapley：整体率 = Σ 占比 × 组内率，拆成效率（组内率）与结构（占比）

输入 CSV（列名固定）：
  drilldown: item, base, current            —— 基准期、分析期取值；两期天数不同时用 --base-days / --current-days 折日均
  lmdi:      item, base, current, kind      —— 第一行是目标指标，其余为因子；kind = count / rate / amount
  shapley:   item, base_num, base_den, current_num, current_den —— 组内率 = num ÷ den，占比 = den ÷ 全部 den；
             两期 den 都为 0 的行（如不经提交直接支付）整块记未归因
用法：python3 scripts/decompose.py lmdi input.csv [--target-label 主动付费GMV]
"""
import argparse
import math
import sys

import pandas as pd


def pct(v, digits=1):
    return "—" if v is None or not math.isfinite(v) else f"{v * 100:+.{digits}f}%"


def drilldown(df, base_days=1, current_days=1):
    d = df.copy()
    d["base"] = d["base"] / base_days
    d["current"] = d["current"] / current_days
    d["change"] = d["current"] - d["base"]
    total = d[["base", "current", "change"]].sum()
    d = d.sort_values("current", ascending=False)
    rows = [["合计", f"{total.current:,.0f}", f"{total.base:,.0f}", f"{total.change:+,.0f}",
             pct(total.change / total.base) if total.base else "—", "100%"]]
    for _, r in d.iterrows():
        rows.append([r["item"], f"{r.current:,.0f}", f"{r.base:,.0f}", f"{r.change:+,.0f}",
                     pct(r.change / r.base) if r.base else "—（基准期为 0）",
                     pct(r.change / total.change) if total.change else "—"])
    return ["维度值", "分析期", "基准期", "变化", "较基准期", "贡献度"], rows


def log_mean(a, b):
    return a if a == b else (a - b) / math.log(a / b)


def lmdi(df, tolerance=0.005):
    target, factors = df.iloc[0], df.iloc[1:]
    if (df[["base", "current"]] <= 0).any().any():
        raise SystemExit("LMDI 要求所有因子两期都为正数；有 0 或负值时不能直接拆，先说明原因")
    for col in ("base", "current"):
        product = factors[col].prod()
        if abs(product / target[col] - 1) > tolerance:
            raise SystemExit(f"因子连乘与目标{col}不一致（{product:,.2f} vs {target[col]:,.2f}），不能拆成乘法链")
    weight = log_mean(target["current"], target["base"])
    change = target["current"] - target["base"]
    rows = [[target["item"], fmt_level(target), fmt_level(target, "current"),
             pct(change / target["base"]), f"{change:+,.0f}", "100%"]]
    for _, f in factors.iterrows():
        contrib = weight * math.log(f["current"] / f["base"])
        delta = (f"{(f['current'] - f['base']) * 100:+.2f} pp" if f["kind"] == "rate"
                 else pct(f["current"] / f["base"] - 1))
        rows.append([f["item"], fmt_level(f), fmt_level(f, "current"), delta, f"{contrib:+,.0f}",
                     pct(contrib / change) if change else "—"])
    return ["过程指标", "基准期", "分析期", "变化", "贡献", "贡献度"], rows


def fmt_level(r, col="base"):
    v = r[col]
    if r.get("kind") == "rate":
        return f"{v * 100:.2f}%"
    if r.get("kind") == "amount":
        return f"{v:,.2f}"
    return f"{v:,.0f}"


def shapley(df):
    d = df.copy()
    d["r0"] = d["base_num"] / d["base_den"].where(d["base_den"] > 0)
    d["r1"] = d["current_num"] / d["current_den"].where(d["current_den"] > 0)
    d["w0"] = d["base_den"] / d["base_den"].sum()
    d["w1"] = d["current_den"] / d["current_den"].sum()
    R0, R1 = d["base_num"].sum() / d["base_den"].sum(), d["current_num"].sum() / d["current_den"].sum()
    R_bar, dR = (R0 + R1) / 2, R1 - R0
    both = d["r0"].notna() & d["r1"].notna()
    # 两期都有的分组：效率 = 平均占比 × 组内率变化；结构 = 占比变化 × (组平均率 − 整体平均率)（图 3 写法，DS 2026-12-03 确认）
    d["eff"] = ((d["w0"] + d["w1"]) / 2 * (d["r1"] - d["r0"])).where(both, 0.0)
    d["struct"] = ((d["w1"] - d["w0"]) * ((d["r0"] + d["r1"]) / 2 - R_bar)).where(both, 0.0)
    # 只在一期出现的分组：整块记为未归因
    d["unattr"] = 0.0
    only0, only1 = d["r0"].notna() & d["r1"].isna(), d["r1"].notna() & d["r0"].isna()
    d.loc[only0, "unattr"] = -d["w0"] * (d["r0"] - R_bar)
    d.loc[only1, "unattr"] = d["w1"] * (d["r1"] - R_bar)
    # 没有分母的分组（如「不经提交直接支付」：有支付、没有提交）：不参与占比，整块记未归因 = 它在整体率里所占份额的变化（DS 2026-12-03）
    no_den = (d["base_den"] == 0) & (d["current_den"] == 0)
    d.loc[no_den, "unattr"] = d["current_num"] / d["current_den"].sum() - d["base_num"] / d["base_den"].sum()
    d["total"] = d["eff"] + d["struct"] + d["unattr"]
    gap = d["total"].sum() - dR
    if abs(gap) > 1e-9:
        raise SystemExit(f"Shapley 重构误差 {gap:.2e}，检查分组是否互斥、覆盖是否一致")
    d = d.sort_values("w0", ascending=False)  # 按基准期占比从大到小
    rows = []
    for _, r in d.iterrows():
        rows.append([r["item"], "—" if pd.isna(r.r0) else f"{r.r0:.2%}", "—" if pd.isna(r.r1) else f"{r.r1:.2%}",
                     f"{r.w0:.2%}", f"{r.w1:.2%}", f"{r.eff * 100:+.2f} pp", f"{r.struct * 100:+.2f} pp",
                     f"{r.unattr * 100:+.2f} pp", pct(r.total / dR) if dR else "—"])
    rows.append(["合计", f"{R0:.2%}", f"{R1:.2%}", "100.00%", "100.00%", f"{d.eff.sum() * 100:+.2f} pp",
                 f"{d.struct.sum() * 100:+.2f} pp", f"{d.unattr.sum() * 100:+.2f} pp", "100%"])
    return ["分组", "基准期率", "分析期率", "基准期占比", "分析期占比", "效率 · pp", "结构 · pp", "未归因 · pp", "变化贡献度"], rows


def to_markdown(header, rows):
    out = ["| " + " | ".join(header) + " |", "|" + "|".join(["---"] + ["---:"] * (len(header) - 1)) + "|"]
    out += ["| " + " | ".join(str(c) for c in row) + " |" for row in rows]
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("method", choices=["drilldown", "lmdi", "shapley"])
    ap.add_argument("csv")
    ap.add_argument("--base-days", type=float, default=1)
    ap.add_argument("--current-days", type=float, default=1)
    args = ap.parse_args()
    df = pd.read_csv(args.csv)
    if args.method == "drilldown":
        header, rows = drilldown(df, args.base_days, args.current_days)
    elif args.method == "lmdi":
        header, rows = lmdi(df)
    else:
        header, rows = shapley(df)
    print(to_markdown(header, rows))


if __name__ == "__main__":
    sys.exit(main())
