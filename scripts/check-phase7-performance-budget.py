#!/usr/bin/env python3
"""Evaluate Phase 7 aggregate metrics with noise-resistant relative budgets."""

from __future__ import annotations

import argparse
import json
import statistics
from pathlib import Path


METRICS = {
    "photoIdentitySnapshotTotal": ("PhotoIdentitySnapshotBuild", "totalNanoseconds"),
    "gridDataMapBuildTotal": ("GridDataMapBuild", "totalNanoseconds"),
    "visiblePhotoDerivationMaximum": ("VisiblePhotoDerivation", "maximumNanoseconds"),
    "externalFileAvailabilityFetchTotal": ("ExternalFileAvailabilityFetch", "totalNanoseconds"),
    "externalFileAvailabilityScanTotal": ("ExternalFileAvailabilityScan", "totalNanoseconds"),
    "gridSnapshotApplyMaximum": ("GridSnapshotApply", "maximumNanoseconds"),
}

LARGE_LIBRARY_COLD_START_METRIC = {
    "gridInitialSnapshotApplyMaximum": ("GridInitialSnapshotApply", "maximumNanoseconds"),
}


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("budget", type=Path)
    parser.add_argument("--photo-count", choices=("10000", "50000"), required=True)
    parser.add_argument("--metrics", type=Path, nargs="+", required=True)
    parser.add_argument("--output", type=Path)
    parser.add_argument(
        "--check",
        action="store_true",
        help="Exit non-zero on insufficient samples or a regression. Default is advisory.",
    )
    return parser.parse_args()


def milliseconds(payload: dict, interval: str, field: str) -> float:
    return payload["intervals"][interval][field] / 1_000_000


def main() -> int:
    args = parse_args()
    budget = json.loads(args.budget.read_text(encoding="utf-8"))
    samples = [json.loads(path.read_text(encoding="utf-8")) for path in args.metrics]
    dataset = budget["datasets"][args.photo_count]
    metrics_to_check = dict(METRICS)
    if args.photo_count == "50000":
        # A first 50k Diffable snapshot establishes the collection's complete
        # scroll range. It is a cold-start frame, not an in-place interaction
        # update, so it has an explicit one-frame budget of its own.
        metrics_to_check.pop("gridSnapshotApplyMaximum")
        metrics_to_check.update(LARGE_LIBRARY_COLD_START_METRIC)
    minimum_samples = budget["minimumSampleCount"]
    tolerance = budget["relativeTolerance"]
    issues: list[str] = []
    if len(samples) < minimum_samples:
        issues.append(f"requires at least {minimum_samples} samples; received {len(samples)}")

    results: dict[str, dict[str, float | bool]] = {}
    for name, (interval, field) in metrics_to_check.items():
        values = [milliseconds(sample, interval, field) for sample in samples]
        median = statistics.median(values)
        reference = dataset["referenceMediansMilliseconds"][name]
        relative_limit = reference * tolerance
        absolute_limit = dataset["absoluteBudgetsMilliseconds"][name]
        passed = median <= relative_limit and max(values) <= absolute_limit
        if not passed:
            issues.append(
                f"{name}: median={median:.3f} ms, relativeLimit={relative_limit:.3f} ms, "
                f"sampleMax={max(values):.3f} ms, absoluteLimit={absolute_limit:.3f} ms"
            )
        results[name] = {
            "medianMilliseconds": round(median, 3),
            "relativeLimitMilliseconds": round(relative_limit, 3),
            "sampleMaximumMilliseconds": round(max(values), 3),
            "absoluteLimitMilliseconds": round(absolute_limit, 3),
            "passed": passed,
        }

    report = {
        "photoCount": int(args.photo_count),
        "sampleCount": len(samples),
        "minimumSampleCount": minimum_samples,
        "advisory": not args.check,
        "passed": not issues,
        "issues": issues,
        "metrics": results,
    }
    output = json.dumps(report, indent=2) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(output, encoding="utf-8")
    print(output, end="")
    return 1 if args.check and issues else 0


if __name__ == "__main__":
    raise SystemExit(main())
