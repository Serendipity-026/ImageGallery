#!/usr/bin/env python3
"""Keep candidate function complexity on a one-way budget.

`engineering-health.py` flags functions longer than 60 lines, nested deeper
than 4, with more than 10 branches or more than 6 parameters. Those candidates
are recorded in ``complexity-budgets.json`` by file path and method name with
their branches, depth, lines and parameters. Budgets may only move down:

- a new candidate function fails until it is split;
- any metric growth fails instead of raising the budget;
- a shrinking candidate requires ``--update-budgets`` so the gain is locked in.

``--update-budgets`` refuses to add candidates or raise any metric unless
``--allow-growth`` is passed explicitly for a reviewed exception.
"""

from __future__ import annotations

import argparse
import importlib.util
import json
from collections import Counter
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
BUDGETS = Path(__file__).with_name("complexity-budgets.json")
METRICS = ("branches", "depth", "lines", "parameters")
_HEALTH = None


def _health():
    global _HEALTH
    if _HEALTH is None:
        spec = importlib.util.spec_from_file_location(
            "engineering_health", Path(__file__).with_name("engineering-health.py")
        )
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        _HEALTH = module
    return _HEALTH


def inventory(root: Path) -> dict[str, dict[str, int]]:
    """Candidate functions keyed by ``path::method`` with metrics as JSON-safe ints."""
    data = _health().measure(root, top_types=None)
    ordered = sorted(data["functions"], key=lambda item: (item["path"], item["line"]))
    occurrences = Counter((item["path"], item["method"]) for item in ordered)
    seen: Counter[str] = Counter()
    result: dict[str, dict[str, int]] = {}
    for item in ordered:
        base = f"{item['path']}::{item['method']}"
        if occurrences[(item["path"], item["method"])] > 1:
            seen[base] += 1
            key = f"{base}#{seen[base]}"
        else:
            key = base
        result[key] = {metric: int(item[metric]) for metric in METRICS}
    return dict(sorted(result.items()))


def _summary(metrics: dict[str, int]) -> str:
    return ", ".join(f"{metric}={metrics.get(metric, '?')}" for metric in METRICS)


def check_budgets(
    current: dict[str, dict[str, int]], budgets: dict[str, dict[str, int]]
) -> list[str]:
    failures: list[str] = []
    for key, metrics in current.items():
        allowed = budgets.get(key)
        if allowed is None:
            failures.append(f"new complexity candidate {key}: {_summary(metrics)}; split it")
            continue
        grown = [
            metric for metric in METRICS
            if metrics[metric] > int(allowed.get(metric, -1))
        ]
        if grown:
            failures.append(
                f"complexity candidate {key} grew ({_summary(allowed)} -> {_summary(metrics)}); "
                "split it instead of raising the budget"
            )
        elif any(metrics[metric] < int(allowed.get(metric, 0)) for metric in METRICS):
            failures.append(
                f"stale complexity budget for {key}: now {_summary(metrics)}; run --update-budgets"
            )
    for key in budgets:
        if key not in current:
            failures.append(
                f"stale complexity budget for {key}: no longer a candidate; run --update-budgets"
            )
    return failures


def update_problems(
    existing: dict[str, dict[str, int]], current: dict[str, dict[str, int]]
) -> list[str]:
    """Growth or newly entered candidates require an explicit --allow-growth."""
    problems: list[str] = []
    for key, metrics in current.items():
        allowed = existing.get(key)
        if allowed is None:
            problems.append(f"new complexity candidate {key}: {_summary(metrics)}; split it")
            continue
        grown = [
            metric for metric in METRICS
            if metrics[metric] > int(allowed.get(metric, -1))
        ]
        if grown:
            problems.append(
                f"complexity candidate {key} grew ({_summary(allowed)} -> {_summary(metrics)})"
            )
    return problems


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--update-budgets",
        action="store_true",
        help="rewrite complexity-budgets.json from the current tree, then exit",
    )
    parser.add_argument(
        "--allow-growth",
        action="store_true",
        help="permit new or growing candidates while updating (reviewed exception only)",
    )
    args = parser.parse_args(argv)
    current = inventory(ROOT)
    if args.update_budgets:
        existing = {}
        if BUDGETS.exists():
            existing = json.loads(BUDGETS.read_text(encoding="utf-8"))
        if not args.allow_growth:
            problems = update_problems(existing, current)
            if problems:
                for problem in problems:
                    print(f"error: {problem}", file=sys.stderr)
                print(
                    "refusing to raise the complexity budget; split the function "
                    "or pass --allow-growth for a reviewed exception",
                    file=sys.stderr,
                )
                return 1
        BUDGETS.write_text(json.dumps(current, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        print(f"updated {BUDGETS.name}: {len(current)} candidate functions")
        return 0

    budgets = json.loads(BUDGETS.read_text(encoding="utf-8"))
    failures = check_budgets(current, budgets)
    for failure in failures:
        print(f"error: {failure}", file=sys.stderr)
    if failures:
        return 1
    print(f"Complexity budget check passed: {len(current)} candidate functions")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
