#!/usr/bin/env python3
"""Look up an exact business term, metric ID or dimension term; this is not a question-answering Agent."""
import argparse
import json
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent


def normalize(value):
    return "".join(value.split()).casefold()


EXPERIMENT_NOTE = ("实验域指标：只在 AB 实验回收语境下用，分母多为进组UV，与大盘同名指标不同义；"
                   "口径见 experiment/指标口径.md，取数走 experiment/README.md 的回收流程。")


def experiment_metrics(key):
    """按中文名或火山指标 ID 精确匹配实验域指标（experiment/metrics.yaml）。"""
    spec = yaml.safe_load((ROOT / "experiment/metrics.yaml").read_text())
    return [m for m in spec["metrics"]
            if key in {normalize(str(v)) for v in [m["name"], m.get("volc_id")] if v is not None}]


def with_experiment(result, key):
    """大盘命中时，若实验域也有同名指标，附上提示，避免把实验指标当大盘指标或反过来。"""
    matched = experiment_metrics(key)
    if matched:
        result["experiment_metrics"] = matched
        result["experiment_note"] = "同名实验指标存在；问题在 AB 实验语境时改用它。" + EXPERIMENT_NOTE
    return result


def lookup(term):
    glossary = yaml.safe_load((ROOT / "L3_glossary.yaml").read_text())
    metrics = {m["id"]: m for p in (ROOT / "L2_metrics").glob("*.yaml")
               for m in yaml.safe_load(p.read_text())["metrics"]}
    key = normalize(term)
    for section in ("unsupported_terms", "ambiguous_terms", "terms", "experiment_terms", "analysis_terms"):
        matched = [entry for entry in glossary.get(section, [])
                   if key in {normalize(v) for v in [entry["term"], *entry.get("aliases", [])]}]
        if matched:
            ids = set()
            for entry in matched:
                ids.update(entry.get("candidate_metrics", []))
                if entry.get("metric"):
                    ids.add(entry["metric"])
            return with_experiment({"term": term, "source": "L3_glossary.yaml", "rule_group": section,
                                    "rules": matched, "metrics": [metrics[i] for i in sorted(ids)]}, key)
    dims = {d["id"]: d for d in yaml.safe_load((ROOT / "L2_dimensions.yaml").read_text())["dimensions"]}
    matched = [entry for entry in glossary.get("dimension_terms", [])
               if key in {normalize(v) for v in [entry["term"], *entry.get("aliases", [])]}]
    if matched:
        ids = sorted({i for entry in matched for i in entry.get("dimensions", [])})
        return {"term": term, "source": "L3_glossary.yaml", "rule_group": "dimension_terms",
                "rules": matched, "dimensions": [dims[i] for i in ids], "metrics": []}
    matched = [m for m in metrics.values()
               if key in {normalize(v) for v in [m["id"], m["name"], *m.get("synonyms", [])]}]
    if matched:
        return with_experiment({"term": term, "source": "L2_metrics", "rule_group": "metric_aliases",
                                "metrics": matched, "action": "read_contract" if len(matched) == 1 else "clarify",
                                "note": "Exact terms only. Read definition, filters, status and evidence; never infer a new metric from a near match."}, key)
    matched = experiment_metrics(key)
    if matched:
        return {"term": term, "source": "experiment/metrics.yaml", "rule_group": "experiment_metrics",
                "metrics": [], "experiment_metrics": matched, "action": "read_experiment", "note": EXPERIMENT_NOTE}
    matched = [d for d in dims.values()
               if key in {normalize(v) for v in [d["id"], d["name"], *d.get("synonyms", [])]}]
    return {"term": term, "source": "L2_dimensions" if matched else "L2_metrics",
            "rule_group": "dimension_aliases" if matched else "not_found",
            "metrics": [], "dimensions": matched,
            "action": ("read_dimension" if len(matched) == 1 else "clarify") if matched else "clarify",
            "note": "Exact terms only. A dimension splits a metric; it is not a metric by itself."}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("term", help="明确的业务词、同义词、M-ID、维度词、实验指标名或火山指标 ID；完整问题先提取关键词")
    args = parser.parse_args()
    print(json.dumps(lookup(args.term), ensure_ascii=False, indent=2, default=str))


if __name__ == "__main__":
    main()
