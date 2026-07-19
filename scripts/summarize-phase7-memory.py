#!/usr/bin/env python3
"""Summarize exported Activity Monitor rows and companion RSS samples."""

from __future__ import annotations

import argparse
import csv
import json
import statistics
import xml.etree.ElementTree as ET
from pathlib import Path


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("activity_monitor_xml", type=Path)
    parser.add_argument("rss_csv", type=Path)
    parser.add_argument("--photo-count", type=int, required=True)
    parser.add_argument("--output", type=Path, required=True)
    return parser.parse_args()


def resolve_numeric(element: ET.Element, values_by_id: dict[str, int]) -> int:
    reference = element.get("ref")
    if reference is not None:
        return values_by_id[reference]
    value = int(element.text or "0")
    identifier = element.get("id")
    if identifier is not None:
        values_by_id[identifier] = value
    return value


def activity_monitor_footprints(path: Path) -> list[int]:
    root = ET.parse(path).getroot()
    values_by_id: dict[str, int] = {}
    footprints: list[int] = []
    for row in root.findall(".//row"):
        memory_columns = row.findall("size-in-bytes")
        if not memory_columns:
            continue
        footprints.append(resolve_numeric(memory_columns[0], values_by_id))
        for column in memory_columns[1:]:
            resolve_numeric(column, values_by_id)
    if not footprints:
        raise ValueError("Activity Monitor export contains no footprint samples")
    return footprints


def rss_samples(path: Path) -> list[int]:
    with path.open(newline="", encoding="utf-8") as handle:
        reader = csv.DictReader(handle)
        values = [
            value * 1024
            for row in reader
            if row["rss_kib"] and (value := int(row["rss_kib"])) > 0
        ]
    if not values:
        raise ValueError("RSS CSV contains no samples")
    return values


def summary(values: list[int]) -> dict[str, int]:
    return {
        "sample_count": len(values),
        "minimum_bytes": min(values),
        "mean_bytes": round(statistics.fmean(values)),
        "maximum_bytes": max(values),
    }


def main() -> None:
    args = parse_args()
    result = {
        "photo_count": args.photo_count,
        "activity_monitor_physical_footprint": summary(
            activity_monitor_footprints(args.activity_monitor_xml)
        ),
        "resident_set_size": summary(rss_samples(args.rss_csv)),
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
