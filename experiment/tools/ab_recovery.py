#!/usr/bin/env python3
"""AB 实验回收：明细 → 分析口径 → SRM → 假设检验（含 CUPED）→ 累积增量趋势图 → Markdown 报告。
status: pilot（DS 2026-12-02 确认）

输入是 experiment/sql/{uid,did}_实验回收明细.sql 的结果（单元 × 日长表），可以直接跑 SQL，也可以读已导出的 CSV。
假设检验与 SRM 一律调用 algorithms/ 下 DS 提供的 experiment_analysis.py、SRMTest.py，本脚本只做口径展开、CUPED 和出图。

用法示例：
  python3 ab_recovery.py --sql-file ../sql/uid_实验回收明细.sql \
      --param exp_id=submit_redirect --param start_date=20261113 --param end_date=20261201 \
      --param "platforms='web'" --window full --control none --output-dir ./out \
      --trend-metrics is_pay,gmv_usd,is_create
"""
import argparse
import json
import math
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
import pandas as pd
import yaml
from statsmodels.stats.multitest import multipletests

TOOLS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS_DIR / "algorithms"))
from experiment_analysis import ExperimentAnalysis  # noqa: E402  DS 提供的检验算法，原样使用
from SRMTest import chi2_test_multigroup  # noqa: E402

ID_COLS = ["unit_id", "group_label", "first_date", "stat_date", "period", "is_hit_day"]
RETENTION_RE = re.compile(r"^is_(creation|visit)_d(\d+)$")
RETENTION_BASE = {"creation": "is_create", "visit": "is_visit"}
CONTROL_NAMES = ["control", "v0", "none", "base", "baseline", "ctrl"]
ALPHA = 0.05
EA = ExperimentAnalysis()


# ---------------------------------------------------------------- 取数
def render_sql(path, params):
    sql = Path(path).read_text(encoding="utf-8")
    sql = "\n".join(line for line in sql.splitlines() if not line.strip().startswith("--"))
    params = dict(params)
    params.setdefault("pre_days", "14")
    params.setdefault("metric_end_date", params.get("end_date", ""))
    for key, value in params.items():
        sql = sql.replace("${%s}" % key, str(value))
    missing = sorted(set(re.findall(r"\$\{(\w+)\}", sql)))
    if missing:
        raise SystemExit(f"SQL 参数未填：{missing}")
    return sql.strip().rstrip(";")


def run_query(sql):
    """经本机 Pollo MaxCompute MCP 只读执行，结果流式写入临时 JSONL 后读入内存，不落盘保存。"""
    python = os.environ.get("POLLO_MCP_PYTHON", "/Users/ray/Downloads/pollo-ask-data-20261112-0d7c902/.mcp_server/.venv/bin/python")
    helper = os.environ.get("POLLO_MCP_QUERY", "/Users/ray/.codex/skills/aliyun-maxcompute-warehouse/scripts/pollo_mcp_query.py")
    if not re.match(r"^\s*(with|select)\b", sql, flags=re.I):
        raise SystemExit("只允许只读 SELECT / WITH 查询")
    with tempfile.TemporaryDirectory(prefix="ab_recovery_") as tmp:
        out = Path(tmp) / "result.jsonl"
        args = {"sql": sql, "timeout": 900, "output_uri": str(out)}
        proc = subprocess.run([python, helper, "execute_sql", "--arguments", json.dumps(args)],
                              text=True, capture_output=True, check=False)
        payload = json.loads(proc.stdout or "{}") if proc.stdout.strip().startswith("{") else {}
        if proc.returncode or not payload.get("success"):
            raise SystemExit("查询失败：" + (payload.get("error") or proc.stderr[-1500:]))
        columns = payload["columns"]
        path = Path(payload.get("outputPath", str(out)))
        rows = [json.loads(line) for line in path.open(encoding="utf-8") if line.strip()]
        if payload.get("rowCount") is not None and len(rows) != payload["rowCount"]:
            raise SystemExit(f"结果不完整：读到 {len(rows)} / {payload['rowCount']} 行")
    return pd.DataFrame(rows, columns=columns)


def prepare_detail(df):
    missing = [c for c in ID_COLS if c not in df.columns]
    if missing:
        raise SystemExit(f"明细缺少列 {missing}，请用 experiment/sql 下的回收明细 SQL")
    df = df.copy()
    df["unit_id"] = df["unit_id"].astype(str)
    df["group_label"] = df["group_label"].astype(str)
    for col in ("first_date", "stat_date"):
        df[col] = pd.to_datetime(df[col]).dt.normalize()
    for col in df.columns:
        if col not in ("unit_id", "group_label", "first_date", "stat_date", "period"):
            df[col] = pd.to_numeric(df[col], errors="coerce").fillna(0)
    if df.groupby("unit_id")["group_label"].nunique().gt(1).any():
        raise SystemExit("同一单元出现在多个组，明细 SQL 的串组剔除没有生效")
    return df


# ---------------------------------------------------------------- 口径展开
class Window:
    """三种分析口径。full = 首次命中后全实验周期；days:N = 首次命中后 N 天（命中日为第 1 天）；each_day = 每次命中当天。"""

    def __init__(self, text):
        text = text.strip().lower()
        if text == "full":
            self.kind, self.n = "full", None
        elif text in ("first_day", "days:1"):
            self.kind, self.n = "days", 1
        elif text.startswith("days:"):
            self.kind, self.n = "days", int(text.split(":", 1)[1])
            if self.n < 1:
                raise SystemExit("days:N 的 N 至少为 1")
        elif text == "each_day":
            self.kind, self.n = "each_day", None
        else:
            raise SystemExit("--window 只能是 full / days:N / first_day / each_day")

    @property
    def label(self):
        return {"full": "样本首次命中后全实验周期",
                "days": f"样本首次命中后 {self.n} 天（命中日为第 1 天）",
                "each_day": "样本每次命中后当天（单元 = 单元 × 命中日）"}[self.kind]


def metric_columns(df):
    return [c for c in df.columns if c not in ID_COLS]


def aggregate(rows, cols, key):
    flags = [c for c in cols if c.startswith("is_")]
    sums = [c for c in cols if not c.startswith("is_")]
    parts = []
    if flags:
        parts.append(rows.groupby(key)[flags].max())
    if sums:
        parts.append(rows.groupby(key)[sums].sum())
    return pd.concat(parts, axis=1) if parts else pd.DataFrame(index=rows[key].unique())


def build_units(df, window, end_date, metric_end, pre_days, retention_specs, as_of=None):
    """把单元 × 日明细按口径汇总成一行一单元。as_of 用于累积趋势：只看 as_of 当天及以前的命中和行为。"""
    cols = metric_columns(df)
    data_end = metric_end if as_of is None else min(as_of, metric_end)
    exp = df[df["stat_date"] >= df["first_date"]]

    # CUPED 协变量：每个单元首次命中日前 pre_days 天的同名指标
    pre_rows = df[(df["stat_date"] < df["first_date"])
                  & (df["stat_date"] >= df["first_date"] - pd.Timedelta(days=pre_days))]
    pre = aggregate(pre_rows, cols, "unit_id").add_prefix("pre_")

    if window.kind == "each_day":
        hit = exp[(exp["is_hit_day"] == 1) & (exp["stat_date"] <= min(end_date, data_end))]
        units = hit[["unit_id", "group_label", "stat_date"] + cols].rename(columns={"stat_date": "entry_date"})
        units = units.join(pre, on="unit_id")
        units.index = units["unit_id"] + "|" + units["entry_date"].dt.strftime("%Y%m%d")
        units[pre.columns] = units[pre.columns].fillna(0)
        return units, 0

    base = df.groupby("unit_id")[["group_label", "first_date"]].first()
    immature = 0
    if window.kind == "days":
        window_end = base["first_date"] + pd.Timedelta(days=window.n - 1)
        mature = window_end <= metric_end
        immature = int((~mature).sum())
        base = base[mature]
    if as_of is not None:
        base = base[base["first_date"] <= as_of]

    rows = exp.merge(base[[]], left_on="unit_id", right_index=True)
    if window.kind == "full":
        cap = pd.Series(min(end_date, data_end), index=rows.index)
    else:
        cap = (rows["first_date"] + pd.Timedelta(days=window.n - 1)).clip(upper=data_end)
    rows = rows[rows["stat_date"] <= cap]
    units = base.join(aggregate(rows, cols, "unit_id")).join(pre)
    units[cols] = units[cols].fillna(0)
    units[pre.columns] = units[pre.columns].fillna(0)
    units = units.rename(columns={"first_date": "entry_date"})
    units["unit_id"] = units.index

    # 点位留存：首次命中日 + N 天当天有行为；这一天还没有数据（晚于 data_end）的单元记为缺失，不当 0
    for name, base_col, n in retention_specs:
        target = units["entry_date"] + pd.Timedelta(days=n)
        active = exp.loc[exp[base_col] > 0, ["unit_id", "stat_date"]].drop_duplicates()
        active = pd.MultiIndex.from_frame(active)
        hit = pd.MultiIndex.from_arrays([units.index, target]).isin(active)
        units[name] = np.where(target <= data_end, hit.astype(float), np.nan)
    return units, immature


# ---------------------------------------------------------------- 指标口径
def load_metrics(path):
    """读 experiment/metrics.yaml：派生指标 = 原子 ÷ 原子。分母为进组UV 时，0/1 分子走比例检验、数值分子走 Welch t，
    分母为其他原子时走 delta 方法。"""
    spec = yaml.safe_load(Path(path).read_text(encoding="utf-8"))
    out = []
    for m in spec["metrics"]:
        num, den = m["numerator"], m["denominator"]
        if den == "units":
            kind, key = ("proportion" if num.startswith("is_") else "mean"), num
        else:
            kind, key = "ratio", f"{num}/{den}"
        out.append({"name": key, "type": kind, "label": m["name"], "group": m.get("group"),
                    "volc_id": m.get("volc_id")})
    return out


def select_metrics(metrics, text):
    """按逗号分隔的中文指标名、火山指标 ID 或原子写法（如 gmv_usd、gmv_usd/is_pay）选指标，保持给定顺序。"""
    picked = []
    for token in (t.strip() for t in text.split(",") if t.strip()):
        hit = [m for m in metrics if token in (m["name"], m["label"], str(m.get("volc_id")))]
        if not hit:
            raise SystemExit(f"指标「{token}」不在 metrics.yaml 里")
        picked += [m for m in hit if m not in picked]
    return picked


# ---------------------------------------------------------------- 检验
def metric_cols(metric):
    return metric["name"].split("/") if metric["type"] == "ratio" else [metric["name"]]


def test_one(units, metric, control, treatment, use_cuped):
    cols = metric_cols(metric)
    pair = units[units["group_label"].isin([control, treatment])].dropna(subset=cols)
    counts = pair["group_label"].value_counts()
    if counts.get(control, 0) < 2 or counts.get(treatment, 0) < 2:
        return None
    if metric["type"] == "ratio":
        sums = pair.groupby("group_label")[cols[1]].sum()
        if (sums.reindex([control, treatment]).fillna(0) == 0).any():
            return None
    with np.errstate(all="ignore"):
        raw = EA.run_statistical_tests(pair, [metric["name"]], [metric["type"]], "group_label",
                                       [treatment], control).iloc[0]
    out = {"n_control": int(counts[control]), "n_treatment": int(counts[treatment]),
           "value_control": raw["Control_Value"], "value_treatment": raw["Treatment_Value"],
           "diff": raw["Absolute_Diff"], "rel": raw["Relative_Diff"], "p": raw["P_Value"],
           "ci_low": raw["Confidence_Interval"][0], "ci_high": raw["Confidence_Interval"][1]}

    # CUPED：θ = Cov(Y, X) / Var(X)，在对照 + 实验合并样本上估计；调整后用同一个 Welch t 检验
    pre_col = "pre_" + metric.get("covariate", metric["name"])
    if use_cuped and metric["type"] != "ratio" and pre_col in pair.columns:
        y = pair[metric["name"]].astype(float)
        x = pair[pre_col].astype(float)
        var_x = x.var(ddof=1)
        if var_x > 0 and y.var(ddof=1) > 0:
            theta = np.cov(y, x, ddof=1)[0, 1] / var_x
            adjusted = pair.assign(_cuped=y - theta * (x - x.mean()))
            with np.errstate(all="ignore"):
                res = EA.test_mean(adjusted, "group_label", treatment, control, "_cuped")
            out.update({"cuped_diff": res[2], "cuped_rel": res[2] / out["value_control"] if out["value_control"] else np.nan,
                        "cuped_p": res[5], "cuped_ci_low": res[7][0], "cuped_ci_high": res[7][1],
                        "var_reduction": 1 - adjusted["_cuped"].var(ddof=1) / y.var(ddof=1)})
    return out


def bh_valid_only(p_values):
    p = np.asarray(p_values, dtype=float)
    adjusted = np.full(p.shape, np.nan)
    mask = np.isfinite(p)
    if mask.any():
        adjusted[mask] = multipletests(p[mask], alpha=ALPHA, method="fdr_bh")[1]
    return adjusted


def run_srm(units, groups, ratios):
    counts = units["group_label"].value_counts().reindex(groups).fillna(0).astype(int)
    order = sorted(groups)  # SRMTest 按组名排序汇总，期望占比要按同一顺序传
    table, summary = chi2_test_multigroup(
        pd.DataFrame({"group": order, "n": [counts[g] for g in order]}), "group", "n",
        [ratios[groups.index(g)] for g in order])
    return table.reindex(groups), summary


# ---------------------------------------------------------------- 输出格式
def is_pct(metric):
    return metric["type"] == "proportion" or "率" in metric["label"]


def fmt_value(v, metric):
    if v is None or not np.isfinite(v):
        return "—"
    return f"{v * 100:.2f}%" if is_pct(metric) else f"{v:,.4f}"


def fmt_diff(v, metric):
    if v is None or not np.isfinite(v):
        return "—"
    return f"{v * 100:+.2f} pp" if is_pct(metric) else f"{v:+,.4f}"


def fmt_ci(lo, hi, metric):
    if lo is None or not (np.isfinite(lo) and np.isfinite(hi)):
        return "—"
    if is_pct(metric):
        return f"[{lo * 100:+.2f}, {hi * 100:+.2f}] pp"
    return f"[{lo:+,.4f}, {hi:+,.4f}]"


def fmt_rel(v):
    return "—" if v is None or not np.isfinite(v) else f"{v * 100:+.2f}%"


def fmt_p(v):
    if v is None or not np.isfinite(v):
        return "无法检验"
    return "<0.0001" if v < 1e-4 else f"{v:.4f}"


def verdict(diff, p_bh):
    if p_bh is None or not np.isfinite(p_bh):
        return "无法检验"
    if p_bh >= ALPHA:
        return "不显著"
    return "显著正向 ↑" if diff > 0 else "显著负向 ↓"


def md_table(header, rows):
    lines = ["| " + " | ".join(header) + " |", "|" + "|".join(["---"] * len(header)) + "|"]
    lines += ["| " + " | ".join(str(c) for c in row) + " |" for row in rows]
    return "\n".join(lines)


# ---------------------------------------------------------------- 累积增量趋势图
def pick_font():
    from matplotlib import font_manager
    for name in ("PingFang SC", "PingFang HK", "Heiti SC", "Hiragino Sans GB", "Arial Unicode MS",
                 "Noto Sans CJK SC", "Microsoft YaHei", "SimHei"):
        if any(f.name == name for f in font_manager.fontManager.ttflist):
            return name
    return None


def trend_points(df, args, window, metrics, control, treatment, retention_specs):
    """逐日重算：截至 d 日已进组的单元、截至 d 日的行为，得到绝对增量与 95% 置信区间。"""
    last = min(args.end_date, args.metric_end_date)
    points = []
    for day in pd.date_range(args.start_date, last, freq="D"):
        units, _ = build_units(df, window, args.end_date, args.metric_end_date, args.pre_days,
                               retention_specs, as_of=day)
        for metric in metrics:
            res = test_one(units, metric, control, treatment, not args.no_cuped)
            if not res:
                continue
            cuped = "cuped_diff" in res
            diff, lo, hi = ((res["cuped_diff"], res["cuped_ci_low"], res["cuped_ci_high"]) if cuped
                            else (res["diff"], res["ci_low"], res["ci_high"]))
            if np.isfinite([diff, lo, hi]).all():
                points.append({"date": day, "metric": metric["name"], "diff": diff, "lo": lo, "hi": hi,
                               "cuped": cuped, "n_control": res["n_control"], "n_treatment": res["n_treatment"]})
    points = pd.DataFrame(points)
    if points.empty:
        return points
    # 每个指标去掉最早能算出的前几个点：样本太少、区间极宽，会把后面的累积变化压扁（留存类指标第一个点本身就晚 N 天）
    points = points.sort_values("date")
    return points[points.groupby("metric").cumcount() >= args.trend_skip_days]


def plot_trend(points, metrics, control, treatment, title, path):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    import matplotlib.dates as mdates

    font = pick_font()
    if font:
        plt.rcParams["font.family"] = font
    plt.rcParams["axes.unicode_minus"] = False
    shown = [m for m in metrics if not points.empty and (points["metric"] == m["name"]).any()]
    if not shown:
        return None
    ncols = 2 if len(shown) > 1 else 1
    nrows = math.ceil(len(shown) / ncols)
    fig, axes = plt.subplots(nrows, ncols, figsize=(7.2 * ncols, 4.0 * nrows + 0.9), squeeze=False)
    color, sig_color = "#2563EB", "#1D4ED8"
    for ax, metric in zip(axes.flat, shown):
        pts = points[points["metric"] == metric["name"]].sort_values("date")
        scale = 100 if is_pct(metric) else 1
        y, lo, hi = pts["diff"] * scale, pts["lo"] * scale, pts["hi"] * scale
        ax.errorbar(pts["date"], y, yerr=[(y - lo).clip(lower=0), (hi - y).clip(lower=0)],
                    fmt="-", color=color, linewidth=1.8, elinewidth=1.2, capsize=4, capthick=1.2, zorder=2)
        significant = (lo > 0) | (hi < 0)
        ax.scatter(pts["date"][~significant], y[~significant], s=34, facecolor="white",
                   edgecolor=color, linewidth=1.6, zorder=3)
        ax.scatter(pts["date"][significant], y[significant], s=34, facecolor=sig_color,
                   edgecolor=sig_color, linewidth=1.6, zorder=3)
        ax.axhline(0, color="#6B7280", linestyle="--", linewidth=1)
        ax.grid(axis="y", color="#E5E7EB")
        ax.set_axisbelow(True)
        last = pts.iloc[-1]
        unit = " pp" if scale == 100 else ""
        tag = "CUPED" if pts["cuped"].all() else "原始"
        ax.set_title(f"{metric['label']}（{tag}，{'百分点' if scale == 100 else '绝对增量'}）\n"
                     f"截至 {last['date']:%m/%d}：{last['diff'] * scale:+.4g}{unit}，"
                     f"95% CI [{last['lo'] * scale:+.4g}, {last['hi'] * scale:+.4g}]",
                     loc="left", fontsize=10)
        ax.set_xlabel(f"样本量 {control} {int(last['n_control']):,} / {treatment} {int(last['n_treatment']):,}",
                      fontsize=8.5, color="#6B7280")
        ax.xaxis.set_major_formatter(mdates.DateFormatter("%m/%d"))
        ax.tick_params(labelsize=8.5)
    for ax in list(axes.flat)[len(shown):]:
        ax.set_visible(False)
    from matplotlib.lines import Line2D
    handles = [Line2D([], [], marker="o", linestyle="", markerfacecolor="white", markeredgecolor=color, label="当日 95% CI 含 0"),
               Line2D([], [], marker="o", linestyle="", markerfacecolor=sig_color, markeredgecolor=sig_color, label="当日 95% CI 不含 0")]
    fig.legend(handles=handles, loc="upper right", ncol=2, frameon=False, fontsize=9)
    fig.suptitle(title, fontsize=13, x=0.01, ha="left")
    fig.tight_layout(rect=(0, 0, 1, 0.95))
    fig.savefig(path, dpi=170, facecolor="white")
    plt.close(fig)
    return path


# ---------------------------------------------------------------- 主流程
def parse_args():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    src = ap.add_mutually_exclusive_group(required=True)
    src.add_argument("--sql-file", help="experiment/sql 下的回收明细 SQL")
    src.add_argument("--input-csv", help="已导出的回收明细 CSV（列与明细 SQL 一致）")
    ap.add_argument("--param", action="append", default=[], help="SQL 参数 key=value，可重复")
    ap.add_argument("--start-date", help="实验开始日 yyyymmdd；用 SQL 时默认取 start_date 参数")
    ap.add_argument("--end-date", help="实验结束日 yyyymmdd；用 SQL 时默认取 end_date 参数")
    ap.add_argument("--metric-end-date", help="行为数据截止日，默认 = 实验结束日")
    ap.add_argument("--pre-days", type=int, help="CUPED 实验前窗口天数，默认 14")
    ap.add_argument("--window", default="full", help="full / days:N / first_day / each_day")
    ap.add_argument("--control", help="对照组；不填时按 control / v0 / none 等常见名识别")
    ap.add_argument("--treatments", help="实验组，逗号分隔；默认除对照组外全部")
    ap.add_argument("--expected-ratios", help="期望分流占比，按 对照组, 实验组… 顺序，默认均分")
    ap.add_argument("--metric-config", default=str(TOOLS_DIR.parent / "metrics.yaml"), help="指标口径，默认 experiment/metrics.yaml")
    ap.add_argument("--metrics", help="只检验这些指标：逗号分隔的中文名、火山 ID 或原子写法；默认 metrics.yaml 里明细能算的全部")
    ap.add_argument("--trend-metrics", help="累积趋势图指标：逗号分隔的中文名、火山 ID 或原子写法；不填不出图")
    ap.add_argument("--trend-skip-days", type=int, default=1, help="趋势图每个指标去掉最早的几个点，默认 1（去掉第一天）")
    ap.add_argument("--no-cuped", action="store_true", help="不做 CUPED")
    ap.add_argument("--experiment-name", help="报告标题与文件名，默认取 exp_id")
    ap.add_argument("--output-dir", default=".")
    ap.add_argument("--save-detail", help="另存取到的明细 CSV，方便换口径重跑而不重新取数")
    return ap.parse_args()


def main():
    args = parse_args()
    params = dict(p.split("=", 1) for p in args.param)
    args.start_date = pd.Timestamp(args.start_date or params.get("start_date"))
    args.end_date = pd.Timestamp(args.end_date or params.get("end_date"))
    args.metric_end_date = pd.Timestamp(args.metric_end_date or params.get("metric_end_date") or args.end_date)
    args.pre_days = args.pre_days or int(params.get("pre_days", 14))
    name = args.experiment_name or params.get("exp_id") or "experiment"
    window = Window(args.window)
    out_dir = Path(args.output_dir)
    out_dir.mkdir(parents=True, exist_ok=True)

    if args.sql_file:
        params.setdefault("metric_end_date", args.metric_end_date.strftime("%Y%m%d"))
        params.setdefault("pre_days", str(args.pre_days))
        raw = run_query(render_sql(args.sql_file, params))
        if args.save_detail:
            raw.to_csv(args.save_detail, index=False)
        unit_kind = "did（设备）" if "did_" in Path(args.sql_file).name else "uid（用户）"
    else:
        raw = pd.read_csv(args.input_csv)
        unit_kind = "见输入文件"
    df = prepare_detail(raw)

    groups_all = sorted(df["group_label"].unique())
    control = args.control or next((g for c in CONTROL_NAMES for g in groups_all if g.lower() == c), None)
    if control not in groups_all:
        raise SystemExit(f"请用 --control 指定对照组，现有组别：{groups_all}")
    treatments = args.treatments.split(",") if args.treatments else [g for g in groups_all if g != control]
    groups = [control] + treatments
    df = df[df["group_label"].isin(groups)]
    ratios = ([float(x) for x in args.expected_ratios.split(",")] if args.expected_ratios
              else [1 / len(groups)] * len(groups))
    if len(ratios) != len(groups) or abs(sum(ratios) - 1) > 1e-6:
        raise SystemExit("--expected-ratios 个数要等于组数且合计为 1")

    metrics = load_metrics(args.metric_config)
    if args.metrics:
        metrics = select_metrics(metrics, args.metrics)
    columns = set(metric_columns(df))
    retention_specs, usable, skipped = [], [], []
    for m in metrics:
        match = RETENTION_RE.match(m["name"])
        if match:
            base_col = RETENTION_BASE[match.group(1)]
            if window.kind != "each_day" and base_col in columns:
                retention_specs.append((m["name"], base_col, int(match.group(2))))
                usable.append({**m, "covariate": base_col})  # 留存的 CUPED 协变量：实验前是否创作 / 访问
            else:
                skipped.append(m["label"])
        elif all(c in columns for c in metric_cols(m)):
            usable.append(m)
        else:
            skipped.append(m["label"])
    metrics = usable

    units, immature = build_units(df, window, args.end_date, args.metric_end_date, args.pre_days, retention_specs)
    srm_table, srm = run_srm(units, groups, ratios)

    records = []
    for treatment in treatments:
        for m in metrics:
            res = test_one(units, m, control, treatment, not args.no_cuped)
            if res:
                records.append({"treatment": treatment, "metric": m["name"], **res})
    result = pd.DataFrame(records)
    result["p_bh"] = bh_valid_only(result["p"])
    if "cuped_p" in result:
        result["cuped_p_bh"] = bh_valid_only(result["cuped_p"])
    result.to_csv(out_dir / f"{name}_results.csv", index=False)

    # 累积趋势图
    charts = {}
    if args.trend_metrics:
        trend = select_metrics(metrics, args.trend_metrics)
        for i, treatment in enumerate(treatments, start=1):
            pts = trend_points(df, args, window, trend, control, treatment, retention_specs)
            safe = re.sub(r"[^A-Za-z0-9_-]+", "_", treatment)
            charts[treatment] = plot_trend(pts, trend, control, treatment,
                                           f"{name}：{treatment} − {control} 累积绝对增量与 95% 置信区间",
                                           out_dir / f"{name}_trend_{i}_{safe}.png")

    write_report(out_dir / f"{name}_report.md", name, unit_kind, window, args, groups, control, treatments,
                 ratios, units, srm_table, srm, metrics, result, charts, immature, skipped)
    print(f"报告：{out_dir / (name + '_report.md')}")


def write_report(path, name, unit_kind, window, args, groups, control, treatments, ratios, units,
                 srm_table, srm, metrics, result, charts, immature, skipped):
    lookup = {m["name"]: m for m in metrics}
    has_cuped = "cuped_diff" in result.columns
    srm_ok = srm["p_value"] >= ALPHA
    lines = [f"# {name} 实验回收报告", ""]

    # 结论先行
    lines += ["## 结论", ""]
    lines.append(f"- SRM：{'通过' if srm_ok else '**未通过**'}（卡方 p = {fmt_p(srm['p_value'])}）。"
                 + ("" if srm_ok else "分流不均，以下结论不可直接采信，先排查分流和曝光触发。"))
    for t in treatments:
        sub = result[result["treatment"] == t]
        p_col, d_col = ("cuped_p_bh", "cuped_diff") if has_cuped else ("p_bh", "diff")
        p_use = sub[p_col].where(sub[p_col].notna(), sub["p_bh"]) if has_cuped else sub["p_bh"]
        d_use = sub[d_col].where(sub[d_col].notna(), sub["diff"]) if has_cuped else sub["diff"]
        ups = [lookup[m]["label"] for m, d, p in zip(sub["metric"], d_use, p_use) if p < ALPHA and d > 0]
        downs = [lookup[m]["label"] for m, d, p in zip(sub["metric"], d_use, p_use) if p < ALPHA and d < 0]
        lines.append(f"- {t} 对比 {control}：显著提升 {('、'.join(ups)) or '无'}；显著下降 {('、'.join(downs)) or '无'}。")
    lines += ["", "## 实验信息", ""]
    lines.append(md_table(["项目", "内容"], [
        ["分流主键", unit_kind],
        ["分析口径", window.label],
        ["实验窗口", f"{args.start_date:%Y-%m-%d} ~ {args.end_date:%Y-%m-%d}；行为数据截止 {args.metric_end_date:%Y-%m-%d}"],
        ["对照组 / 实验组", f"{control} / {'、'.join(treatments)}"],
        ["CUPED", "关闭" if args.no_cuped else f"开启：协变量为首次命中日前 {args.pre_days} 天的同名指标"],
        ["显著性", "双侧 α = 0.05；p 值按全部指标 × 实验组做 BH 校正"],
    ]))

    lines += ["", "## SRM 检验", ""]
    total = int(units.shape[0])
    rows = []
    for g, r in zip(groups, ratios):
        obs = int(srm_table.loc[g, "observed"])
        rows.append([g, f"{obs:,}", f"{obs / total:.2%}", f"{r:.2%}", f"{srm_table.loc[g, 'relative_diff']:+.2%}"])
    lines.append(md_table(["组别", "样本量", "实际占比", "期望占比", "相对偏差"], rows))
    lines.append(f"\n卡方统计量 {srm['chi2_stat']:.3f}，p = {fmt_p(srm['p_value'])}。")

    for t in treatments:
        lines += ["", f"## {t} 对比 {control}", ""]
        sub = result[result["treatment"] == t]
        current_group = None
        header = ["指标", control, t, "绝对增量", "相对变化", "95% 置信区间", "p（BH）"]
        if has_cuped:
            header += ["CUPED 绝对增量", "CUPED 95% 置信区间", "CUPED p（BH）", "方差缩减"]
        header.append("结论")
        table = []
        for _, r in sub.iterrows():
            m = lookup[r["metric"]]
            if m.get("group") != current_group:
                current_group = m.get("group")
                table.append([f"**{current_group}**"] + [""] * (len(header) - 1))
            row = [m["label"], fmt_value(r["value_control"], m), fmt_value(r["value_treatment"], m),
                   fmt_diff(r["diff"], m), fmt_rel(r["rel"]), fmt_ci(r["ci_low"], r["ci_high"], m), fmt_p(r["p_bh"])]
            use_cuped = has_cuped and pd.notna(r.get("cuped_diff"))
            if has_cuped:
                row += ([fmt_diff(r["cuped_diff"], m), fmt_ci(r["cuped_ci_low"], r["cuped_ci_high"], m),
                         fmt_p(r["cuped_p_bh"]), f"{r['var_reduction']:.1%}"] if use_cuped else ["—", "—", "—", "—"])
            row.append(verdict(r["cuped_diff"], r["cuped_p_bh"]) if use_cuped else verdict(r["diff"], r["p_bh"]))
            table.append(row)
        lines.append(md_table(header, table))
        if charts.get(t):
            lines += ["", f"![{t} 累积趋势]({Path(charts[t]).name})"]

    notes = [
        "比率指标（如提交率、客单价、任务成功率）用 delta 方法，分子分母先汇总到同一个实验单元；暂不做 CUPED。",
        "CUPED 只调整方差、不改变点估计的期望；结论列优先看 CUPED 结果，没有 CUPED 的指标看原始结果。",
        f"累积趋势图每个点 = 截至当天已进组的单元、截至当天的行为；实心点表示该日 95% 置信区间不含 0；每个指标最早的 {args.trend_skip_days} 个点样本太少、区间过宽，不画。逐日区间未做多重校正，只看趋势，不按单日下结论。",
    ]
    if window.kind == "each_day":
        notes.append("每次命中当天口径把同一用户的不同命中日当作不同单元（按《实验分析口径》），同一用户多天之间的相关性没有计入方差，置信区间偏窄；结论临界时用全周期口径复核。")
    if immature:
        notes.append(f"首次命中后 {window.n} 天口径：{immature:,} 个单元在行为数据截止日前没走完窗口，已剔除。")
    if any(RETENTION_RE.match(m["name"]) for m in metrics):
        notes.append("点位留存只统计「首次命中日 + N 天」已有数据的单元，未到期的不计入分母。")
    if skipped:
        notes.append("明细里没有、本次未检验的指标：" + "、".join(skipped) + "。")
    lines += ["", "## 说明", ""] + [f"- {n}" for n in notes]
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
