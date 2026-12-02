#!/usr/bin/env python3
"""由 experiment/metrics.yaml 生成 experiment/指标口径.md（只读 YAML，改口径请改 YAML 后重跑本脚本）。"""
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
spec = yaml.safe_load((ROOT / "metrics.yaml").read_text(encoding="utf-8"))
atoms = {a["id"]: a for a in spec["atoms"]}
names = {**{a["id"]: a["name"] for a in spec["atoms"]},
         **{f"is_creation_d{n}": f"首次命中后第 {n} 天创作UV" for n in (1, 3, 7, 30)},
         **{f"is_visit_d{n}": f"首次命中后第 {n} 天访问UV" for n in (1, 7)}}


def method(m):
    if m["denominator"] != "units":
        return "delta 方法"
    return "比例检验" if m["numerator"].startswith("is_") else "Welch t 检验"


lines = ["# 实验回收指标口径", "",
         "由 `metrics.yaml` 生成（`python3 experiment/tools/build_metric_doc.py`），不要手改本文件。状态 pilot（DS 2026-12-02 确认）。", "",
         "派生指标 = 原子指标 ÷ 原子指标；火山截图里的 DAU 就是进组UV。原子指标按实验单元在回收窗口内汇总："
         "0/1 标记取「是否发生过」，其余求和。指标名只在实验域内有效，例如这里付费墙曝光率的分母是进组UV，"
         "大盘指标卡 M-PAY-013 的分母是付费墙登录DAU。", "", "## 派生指标", ""]
group = None
for m in spec["metrics"]:
    if m.get("group") != group:
        group = m.get("group")
        lines += ["", f"### {group}", "", "| 指标 | 公式 | 检验方法 |", "|---|---|---|"]
    title = m["name"] + (f"（火山 {m['volc_id']}）" if m.get("volc_id") else "")
    formula = f"{names[m['numerator']]} ÷ {names[m['denominator']]}"
    if m.get("note"):
        formula += f"；{m['note']}"
    lines.append(f"| {title} | {formula} | {method(m)} |")

lines += ["", "## 原子指标", "", "| 原子指标（明细列） | 计算 | 来源 |", "|---|---|---|"]
for a in spec["atoms"]:
    col = f"`{a['column']}`" if a.get("column") else "—"
    lines.append(f"| {a['name']}（{col}） | {a['expr']} | {a['source']} |")
lines += ["", "来源表：T-001 订单明细 `dwd_pollo_transaction_order_detail_view`，T-002 付费墙日表 "
          "`ads_pollo_transaction_paywall_user_daily_dip`，T-006 创作任务表 `dwd_pollo_creation_task_dip`，T-012 用户采纳日表 `dws_pollo_creation_user_adopt_daily_dip`，"
          "T-007 埋点表 `ods_pollo_log_event_dip`，T-009 用户画像表 `ads_pollo_user_profile_dfp`。", ""]
(ROOT / "指标口径.md").write_text("\n".join(lines), encoding="utf-8")
print(ROOT / "指标口径.md")
