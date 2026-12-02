#!/usr/bin/env python3
"""校验 experiment/evals.yaml：结构、指标名、路由文件、参考值与保存的回收结果一致。不等于 Agent 实测。"""
import json
import sys
from pathlib import Path

import pandas as pd
import yaml

ROOT = Path(__file__).resolve().parent.parent.parent
WINDOWS = {"full", "first_day", "each_day"}


def main():
    suite = yaml.safe_load((ROOT / "experiment/evals.yaml").read_text(encoding="utf-8"))
    metric_names = {m["name"] for m in yaml.safe_load((ROOT / "experiment/metrics.yaml").read_text(encoding="utf-8"))["metrics"]}
    behaviors = set(suite["behaviors"])
    errors, ids, questions, values = [], set(), set(), 0

    for case in suite["cases"]:
        cid, exp = case["id"], case["expected"]
        if cid in ids or case["question"] in questions:
            errors.append(f"{cid}: ID 或题目重复")
        ids.add(cid)
        questions.add(case["question"])
        if exp["behavior"] not in behaviors:
            errors.append(f"{cid}: 未知 behavior {exp['behavior']}")
        for name in exp.get("metrics", []):
            if name not in metric_names:
                errors.append(f"{cid}: metrics.yaml 里没有指标「{name}」")
        if exp["behavior"] == "clarify" and not exp.get("must_ask"):
            errors.append(f"{cid}: 回问题必须写 must_ask")
        route = exp.get("route")
        if exp["behavior"] == "answer":
            if not route:
                errors.append(f"{cid}: 取数题必须写 route")
            else:
                if not (ROOT / route["sql"]).is_file():
                    errors.append(f"{cid}: 路由 SQL 不存在 {route['sql']}")
                w = str(route["window"])
                if w not in WINDOWS and not (w.startswith("days:") and w[5:].isdigit()):
                    errors.append(f"{cid}: 未知分析口径 {w}")
                ratios = route.get("expected_ratios", [])
                if ratios and abs(sum(ratios) - 1) > 1e-9:
                    errors.append(f"{cid}: 期望分流比例合计不为 1")
        for src in case.get("decision_sources", []):
            if not (ROOT / src).is_file():
                errors.append(f"{cid}: 依据文件不存在 {src}")
        for ref in case.get("reference", []):
            path = ROOT / ref["file"]
            if not path.is_file():
                errors.append(f"{cid}: 参考文件不存在 {ref['file']}")
                continue
            rows = pd.read_csv(path)
            row = rows[rows["metric"] == ref["metric"]]
            if len(row) != 1:
                errors.append(f"{cid}: 参考文件里指标 {ref['metric']} 有 {len(row)} 行")
                continue
            for col, want in ref["values"].items():
                got = float(row.iloc[0][col])
                values += 1
                if abs(got - float(want)) > ref.get("absolute_tolerance", 0):
                    errors.append(f"{cid}: {ref['metric']}.{col} 参考值 {want}，文件里是 {got}")

    report = {"cases": len(suite["cases"]), "value_checks": values, "errors": errors,
              "passed": not errors, "agent_evaluation_run": False}
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
