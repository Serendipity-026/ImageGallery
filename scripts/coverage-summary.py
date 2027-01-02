#!/usr/bin/env python3
"""Summarize an ``xcrun xccov view --report --json`` report as Markdown.

CI archives the raw JSON next to this summary so coverage can be tracked over
time. The summary reports the overall line coverage, each target, each source
layer, and the key transaction areas named in the quality audit. With
``--baseline`` the app target must stay within the recorded tolerance of
``scripts/coverage-baseline.json``; the summary is still written before a
non-zero exit so the gate result lands in the job summary and artifact.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

SOURCE_LAYERS = (
    "App",
    "Core",
    "Data",
    "Domain",
    "Features",
    "Presentation",
    "Scenes",
    "Services",
    "UI",
)

KEY_AREAS = (
    ("PhotoStorage", ("Services/FileOperations/PhotoStorage.swift",)),
    ("RecycleBinService", ("Services/RecycleBin/RecycleBinService.swift",)),
    ("Backup", ("Services/Library/Backup/",)),
    ("Restore", ("Services/Library/Restore/",)),
    ("Import", ("Services/Import/", "Services/FileOperations/ImportOperationJournal.swift")),
    (
        "PhotoMetadata",
        (
            "Domain/Models/PhotoMetadata.swift",
            "Domain/Models/PhotoMetadataSnapshot.swift",
            "Core/Metadata/PhotoMetadataResolver.swift",
        ),
    ),
)


def relative_source_path(path: str) -> str | None:
    """Return ``Layer/...`` for app source paths, or None for other paths."""
    parts = path.replace("\\", "/").split("/")
    for index in range(len(parts) - 1):
        if parts[index] == "ImageGallery" and parts[index + 1] in SOURCE_LAYERS:
            return "/".join(parts[index + 1:])
    for index in range(len(parts) - 1):
        if parts[index] in SOURCE_LAYERS:
            return "/".join(parts[index:])
    return None


def _counts(entry: dict) -> tuple[int, int]:
    return int(entry.get("coveredLines", 0)), int(entry.get("executableLines", 0))


def target_counts(report: dict, target_name: str) -> tuple[int, int] | None:
    """Return covered/executable line counts for one target, or None."""
    for target in report.get("targets") or []:
        if str(target.get("name", "")) == target_name:
            return _counts(target)
    return None


def load_baseline(path: Path) -> dict:
    """Load and validate the app-coverage baseline file."""
    data = json.loads(path.read_text(encoding="utf-8"))
    target = data.get("target")
    baseline = data.get("baselinePercent")
    tolerance = data.get("tolerancePoints", 0)
    if not isinstance(target, str) or not target:
        raise ValueError("baseline needs a non-empty target")
    if not isinstance(baseline, (int, float)) or not 0 < float(baseline) <= 100:
        raise ValueError("baselinePercent must be between 0 and 100")
    if not isinstance(tolerance, (int, float)) or float(tolerance) < 0:
        raise ValueError("tolerancePoints must be zero or positive")
    return {"target": target, "baselinePercent": float(baseline), "tolerancePoints": float(tolerance)}


def gate_result(report: dict, baseline: dict) -> dict:
    """Compare one target's line coverage against the baseline floor."""
    floor = baseline["baselinePercent"] - baseline["tolerancePoints"]
    result = {
        "target": baseline["target"],
        "baselinePercent": baseline["baselinePercent"],
        "tolerancePoints": baseline["tolerancePoints"],
        "floorPercent": floor,
        "percent": None,
        "covered": 0,
        "executable": 0,
        "passed": False,
    }
    counts = target_counts(report, baseline["target"])
    if counts is None or counts[1] <= 0:
        return result
    covered, executable = counts
    percent = covered / executable * 100
    result.update(percent=percent, covered=covered, executable=executable, passed=percent >= floor)
    return result


def _ratio(covered: int, executable: int) -> str:
    if executable <= 0:
        return "n/a"
    return f"{covered / executable * 100:.2f}% ({covered:,} / {executable:,})"


def summarize(report: dict) -> dict:
    targets = report.get("targets") or []
    target_rows = []
    files: list[tuple[str, str, int, int]] = []
    total_covered = int(report.get("coveredLines", 0))
    total_executable = int(report.get("executableLines", 0))
    for target in targets:
        name = str(target.get("name", "Unknown"))
        covered, executable = _counts(target)
        target_rows.append((name, covered, executable))
        for entry in target.get("files") or []:
            relative = relative_source_path(str(entry.get("path", "")))
            if relative is None:
                continue
            file_covered, file_executable = _counts(entry)
            files.append((relative, name, file_covered, file_executable))
    if not total_executable:
        total_covered = sum(row[1] for row in target_rows)
        total_executable = sum(row[2] for row in target_rows)

    layer_order = [layer for layer in SOURCE_LAYERS]
    layers: dict[str, list[int]] = {}
    for relative, _, covered, executable in files:
        layer = relative.split("/", 1)[0]
        bucket = layers.setdefault(layer, [0, 0])
        bucket[0] += covered
        bucket[1] += executable
    layer_rows = [
        (layer, layers[layer][0], layers[layer][1])
        for layer in layer_order
        if layer in layers
    ]

    area_rows = []
    for area, prefixes in KEY_AREAS:
        matched = [
            (relative, covered, executable)
            for relative, _, covered, executable in files
            if any(relative.startswith(prefix) for prefix in prefixes)
        ]
        covered = sum(item[1] for item in matched)
        executable = sum(item[2] for item in matched)
        area_rows.append((area, covered, executable, len(matched)))
    return {
        "overall": (total_covered, total_executable),
        "targets": target_rows,
        "layers": layer_rows,
        "areas": area_rows,
    }


def render(summary: dict, gate: dict | None = None) -> str:
    lines = [
        "## Coverage baseline",
        "",
        f"- Overall line coverage: **{_ratio(*summary['overall'])}**",
    ]
    if gate is not None:
        if gate["percent"] is None:
            lines.append(f"- {gate['target']} line coverage gate: **FAIL** — target missing from report")
        else:
            status = "PASS" if gate["passed"] else "FAIL"
            lines.append(
                f"- {gate['target']} line coverage gate: **{status}** — {gate['percent']:.2f}% "
                f"({gate['covered']:,} / {gate['executable']:,}); floor {gate['floorPercent']:.2f}% "
                f"(baseline {gate['baselinePercent']:.2f}% − {gate['tolerancePoints']:.2f} pp)"
            )
    lines += [
        "",
        "### Targets",
        "",
        "| Target | Line coverage (covered / executable) |",
        "|---|---|",
    ]
    for name, covered, executable in summary["targets"]:
        lines.append(f"| {name} | {_ratio(covered, executable)} |")
    lines += [
        "",
        "### Layers",
        "",
        "| Layer | Line coverage (covered / executable) |",
        "|---|---|",
    ]
    for layer, covered, executable in summary["layers"]:
        lines.append(f"| {layer} | {_ratio(covered, executable)} |")
    lines += [
        "",
        "### Key transaction areas",
        "",
        "| Area | Line coverage (covered / executable) | Files |",
        "|---|---|---|",
    ]
    for area, covered, executable, count in summary["areas"]:
        lines.append(f"| {area} | {_ratio(covered, executable)} | {count} |")
    lines.append("")
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path, help="xccov JSON report produced by xcrun xccov")
    parser.add_argument("--output", type=Path, help="write Markdown here instead of stdout")
    parser.add_argument("--baseline", type=Path, help="coverage baseline JSON; exit non-zero when below its floor")
    args = parser.parse_args(argv)
    try:
        report = json.loads(args.report.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        print(f"error: cannot read coverage report {args.report}: {error}", file=sys.stderr)
        return 1
    gate = None
    if args.baseline:
        try:
            baseline = load_baseline(args.baseline)
        except (OSError, json.JSONDecodeError, ValueError) as error:
            print(f"error: cannot read coverage baseline {args.baseline}: {error}", file=sys.stderr)
            return 1
        gate = gate_result(report, baseline)
    markdown = render(summarize(report), gate)
    if args.output:
        args.output.write_text(markdown, encoding="utf-8")
    else:
        print(markdown, end="")
    if gate is not None and not gate["passed"]:
        if gate["percent"] is None:
            print(f"error: coverage gate failed: {gate['target']} missing from report", file=sys.stderr)
        else:
            print(
                f"error: {gate['target']} line coverage {gate['percent']:.2f}% is below the "
                f"{gate['floorPercent']:.2f}% floor",
                file=sys.stderr,
            )
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
