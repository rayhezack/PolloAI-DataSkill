#!/usr/bin/env python3
"""分析工具回归检查：DS 三张样图回测 + 两条大盘链用已保存的生产结果复算。改了 decompose.py、run_chain.py 或 chains.yaml 后运行。"""
import json
import subprocess
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
from decompose import drilldown, lmdi, shapley  # noqa: E402

BT = ROOT / "analysis/backtests"
errors, checks = [], 0


def expect(name, got, want):
    global checks
    checks += 1
    if got != want:
        errors.append(f"{name}: 期望 {want}，得到 {got}")


def row_of(rows, item):
    return next(r for r in rows if r[0] == item)


# 图 1 维度下钻：贡献度与样图一致（合计差 1 美元是样图日均四舍五入）
_, rows = drilldown(pd.read_csv(BT / "图1_交易类型下钻.csv"))
for item, share in [("自动续订", "+26.6%"), ("积分包", "+17.5%"), ("套餐升级", "+7.4%"), ("首订", "+16.1%"),
                    ("重置订阅周期", "+19.5%"), ("重新订阅", "+12.5%"), ("API", "+0.5%")]:
    expect(f"图1 {item} 贡献度", row_of(rows, item)[5], share)
expect("图1 第一行为合计", rows[0][0], "合计")

# 图 2 LMDI：样图显示值已四舍五入，连乘还原不了目标，必须拒绝出表
try:
    lmdi(pd.read_csv(BT / "图2_主动付费链.csv"))
    errors.append("图2 显示值：应拒绝出表却出了表")
except SystemExit as exc:
    checks += 1
    if "因子连乘与目标" not in str(exc):
        errors.append(f"图2 显示值：拒绝原因不对：{exc}")
# 用精确连乘值作目标后，各因子贡献方向与样图一致，合计等于目标变化
df = pd.read_csv(BT / "图2_主动付费链.csv")
for col in ("base", "current"):
    df.loc[0, col] = df[col].iloc[1:].prod()
_, rows = lmdi(df)
for item, sign in [("DAU", "-"), ("付费墙曝光率", "-"), ("付费墙提交率", "+"), ("提交支付率", "+"), ("客单价", "+")]:
    expect(f"图2 {item} 贡献方向", row_of(rows, item)[4][0], sign)
total = sum(float(r[4].replace(",", "")) for r in rows[1:])
checks += 1
if abs(total - float(rows[0][4].replace(",", ""))) > 0.5 * (len(rows) - 1):  # 每个贡献显示时取整到 1 美元
    errors.append(f"图2 贡献合计 {total} 与目标变化 {rows[0][4]} 相差超过取整误差")

# 图 3 两因子 Shapley：效率 / 结构 / 未归因 / 贡献度与样图一致（unknown 28.0% vs 样图 27.9% 为输入取整）
_, rows = shapley(pd.read_csv(BT / "图3_支付渠道Shapley.csv"))
for item, eff, struct, unattr, share in [("stripe", "+2.73 pp", "+0.00 pp", "+0.00 pp", "+58.8%"),
                                          ("payinsider", "+0.61 pp", "+0.01 pp", "+0.00 pp", "+13.4%"),
                                          ("unknown", "+1.07 pp", "+0.23 pp", "+0.00 pp", "+28.0%"),
                                          ("paypal", "+0.00 pp", "+0.00 pp", "-0.01 pp", "-0.1%")]:
    r = row_of(rows, item)
    expect(f"图3 {item}", (r[5], r[6], r[7], r[8]), (eff, struct, unattr, share))
expect("图3 行序（按基准期占比）", [r[0] for r in rows[:4]], ["stripe", "payinsider", "unknown", "paypal"])

# 两条大盘链：用已保存的生产结果复算，连乘还原、目标变化与保存值一致
for chain, base, cur in [("active_pay_gmv", "20261116-20261122", "20261123-20261129"),
                         ("auto_renew_gmv", "20261109-20261115", "20261116-20261122")]:
    saved = json.loads((ROOT / f"L5_evals/evidence/analysis_chain_{chain}_result.json").read_text())
    tmp = ROOT / f"analysis/backtests/.{chain}.json"
    proc = subprocess.run([sys.executable, str(ROOT / "analysis/run_chain.py"), chain, "--base", base, "--current", cur,
                           "--input-json", str(ROOT / f"L5_evals/evidence/analysis_chain_{chain}_result.json"),
                           "--window", "all", "--save-json", str(tmp)], capture_output=True, text=True)
    if proc.returncode:
        errors.append(f"{chain}: 复算失败 {proc.stderr[-300:]}")
        continue
    again = json.loads(tmp.read_text())
    tmp.unlink()
    expect(f"{chain} 表数", len(again["tables"]), len(saved["tables"]))
    old_by_key = {(t["window"], t["end"]): t for t in saved["tables"]}
    for t_new in again["tables"]:
        t_old = old_by_key.get((t_new["window"], t_new["end"]), {"rows": None})
        expect(f"{chain} {t_new['window']}·{t_new['end']} 表格", t_new["rows"], t_old["rows"])
        checks += 1
        if t_new["reconstruction_gap"] > 1e-9:
            errors.append(f"{chain} {t_new['end']}: 连乘还原误差 {t_new['reconstruction_gap']}")

# 两个标准分组拆解：用已保存的生产结果复算
for split in ("gmv_by_pay_type", "submit_pay_by_channel"):
    path = ROOT / f"L5_evals/evidence/analysis_split_{split}_result.json"
    saved = json.loads(path.read_text())
    tmp = ROOT / f"analysis/backtests/.{split}.json"
    proc = subprocess.run([sys.executable, str(ROOT / "analysis/run_chain.py"), split, "--base", saved["base"],
                           "--current", saved["current"], "--input-json", str(path), "--save-json", str(tmp)],
                          capture_output=True, text=True)
    if proc.returncode:
        errors.append(f"{split}: 复算失败 {proc.stderr[-300:]}")
        continue
    again = json.loads(tmp.read_text())
    tmp.unlink()
    expect(f"{split} 表格", [t["rows"] for t in again["tables"]], [t["rows"] for t in saved["tables"]])

# 交叉核对：渠道 Shapley 的整体率 = 主动付费链的提交支付率；交易类型下钻剔除自动续订与 API = 主动付费GMV
chain = json.loads((ROOT / "L5_evals/evidence/analysis_chain_active_pay_gmv_result.json").read_text())
chan = json.loads((ROOT / "L5_evals/evidence/analysis_split_submit_pay_by_channel_result.json").read_text())
types = json.loads((ROOT / "L5_evals/evidence/analysis_split_gmv_by_pay_type_result.json").read_text())
crow = {(r["period"], r["end_type"]): r for r in chain["rows"]}
for end in ("Web", "App"):
    for period in ("base", "current"):
        rows_c = [r for r in chan["rows"] if r["end_type"] == end and r["period"] == period]
        rate = sum(float(r["pay_ud"]) for r in rows_c) / sum(float(r["submit_ud"]) for r in rows_c)
        c = crow[(period, end)]
        checks += 1
        if abs(rate - float(c["pay_ud"]) / float(c["submit_ud"])) > 1e-12:
            errors.append(f"渠道 Shapley 与主动付费链的提交支付率不一致：{end} {period}")
for end in ("Web", "App", "总体"):
    for period in ("base", "current"):
        gmv = sum(float(r["gmv"]) for r in types["rows"] if r["end_type"] == end and r["period"] == period
                  and r["item"] not in ("自动续订", "API"))
        checks += 1
        if abs(gmv - float(crow[(period, end)]["active_gmv"])) > 0.01:
            errors.append(f"交易类型下钻剔除自动续订与 API 后 ≠ 主动付费GMV：{end} {period} {gmv}")

# 没有分母的组（不经提交直接支付）整块记未归因，各组合计仍等于整体变化
_, rows = shapley(pd.DataFrame([
    {"item": "A", "base_num": 30, "base_den": 100, "current_num": 40, "current_den": 100},
    {"item": "B", "base_num": 10, "base_den": 50, "current_num": 12, "current_den": 60},
    {"item": "不经提交直接支付", "base_num": 3, "base_den": 0, "current_num": 5, "current_den": 0}]))
expect("无分母组未归因", row_of(rows, "不经提交直接支付")[7], f"{(5 / 160 - 3 / 150) * 100:+.2f} pp")

# 7 日窗口观察期未结束时必须不出表
sys.path.insert(0, str(ROOT / "analysis"))
from run_chain import load_chains, one_table  # noqa: E402
spec = next(w for w in load_chains()["auto_renew_gmv"]["windows"] if w["id"] == "d7")
rows = pd.DataFrame([{"period": p, "end_type": "总体", "days": 7, "days_7d": d, "expire_uv": 100, "expire_uv_7d": 50,
                      "renew_7d_uv": 25, "renew_7d_amt": 750.0} for p, d in [("base", 7), ("current", 3)]])
result, note = one_table(rows, spec, "总体")
checks += 1
if result is not None or "观察期未结束" not in (note or ""):
    errors.append("7 日窗口未成熟时应拒绝出表")

print(json.dumps({"checks": checks, "errors": errors, "passed": not errors}, ensure_ascii=False, indent=2))
sys.exit(1 if errors else 0)
