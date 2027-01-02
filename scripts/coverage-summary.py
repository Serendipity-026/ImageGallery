#!/usr/bin/env python3
"""Summarize an ``xcrun xccov view --report --json`` report as Markdown.

CI archives the raw JSON next to this summary so coverage can be tracked over
time. The summary reports the overall line coverage, each target, each source
layer, and the key transaction areas named in the quality audit. This first
stage records a baseline only; thresholds are added after a stable baseline
exists.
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


def render(summary: dict) -> str:
    lines = [
        "## Coverage baseline",
        "",
        f"- Overall line coverage: **{_ratio(*summary['overall'])}**",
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
    args = parser.parse_args(argv)
    try:
        report = json.loads(args.report.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        print(f"error: cannot read coverage report {args.report}: {error}", file=sys.stderr)
        return 1
    markdown = render(summarize(report))
    if args.output:
        args.output.write_text(markdown, encoding="utf-8")
    else:
        print(markdown, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
