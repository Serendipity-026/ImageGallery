#!/usr/bin/env python3
"""Summarize exported xctrace Time Profiler XML without retaining user data."""

from __future__ import annotations

import argparse
import collections
import json
import pathlib
import xml.etree.ElementTree as ET


def element_id(element: ET.Element | None) -> str | None:
    return None if element is None else element.attrib.get("id")


def element_ref(element: ET.Element | None) -> str | None:
    return None if element is None else element.attrib.get("ref")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("xml", type=pathlib.Path)
    parser.add_argument("--scenario", required=True)
    parser.add_argument("--photo-count", type=int, required=True)
    parser.add_argument("--output", type=pathlib.Path)
    args = parser.parse_args()

    root = ET.parse(args.xml).getroot()
    binaries: dict[str, str] = {}
    for binary in root.findall(".//binary"):
        if binary.attrib.get("id"):
            binaries[binary.attrib["id"]] = binary.attrib.get("name", "")

    frames: dict[str, tuple[str, str]] = {}
    for frame in root.findall(".//frame"):
        frame_id = element_id(frame)
        if not frame_id:
            continue
        binary = frame.find("binary")
        binary_id = element_id(binary) or element_ref(binary)
        frames[frame_id] = (frame.attrib.get("name", "<unknown>"), binaries.get(binary_id or "", ""))

    backtraces: dict[str, list[str]] = {}
    for tagged in root.findall(".//tagged-backtrace"):
        tagged_id = element_id(tagged)
        backtrace = tagged.find("backtrace")
        if not tagged_id or backtrace is None:
            continue
        backtraces[tagged_id] = [
            frame_id
            for frame in backtrace.findall("frame")
            if (frame_id := element_id(frame) or element_ref(frame))
        ]

    thread_formats = {
        item.attrib["id"]: item.attrib.get("fmt", "")
        for item in root.findall(".//thread")
        if item.attrib.get("id")
    }
    state_formats = {
        item.attrib["id"]: item.attrib.get("fmt", "")
        for item in root.findall(".//thread-state")
        if item.attrib.get("id")
    }
    weights = {
        item.attrib["id"]: item.text or "0"
        for item in root.findall(".//weight")
        if item.attrib.get("id")
    }

    total_running_ns = 0
    main_running_ns = 0
    sample_count = 0
    main_sample_count = 0
    leaf_app_ns: collections.Counter[str] = collections.Counter()
    inclusive_app_ns: collections.Counter[str] = collections.Counter()

    for row in root.findall(".//row"):
        weight = row.find("weight")
        thread = row.find("thread")
        state = row.find("thread-state")
        tagged = row.find("tagged-backtrace")
        if weight is None or thread is None or state is None or tagged is None:
            continue
        state_format = state.attrib.get("fmt") or state_formats.get(element_ref(state) or "", "")
        if state_format != "Running":
            continue
        try:
            weight_ns = int(weight.text or weights.get(element_ref(weight) or "", "0"))
        except ValueError:
            continue
        sample_count += 1
        total_running_ns += weight_ns
        thread_format = thread.attrib.get("fmt") or thread_formats.get(element_ref(thread) or "", "")
        is_main = thread_format.startswith("Main Thread")
        if is_main:
            main_sample_count += 1
            main_running_ns += weight_ns

        tagged_id = element_id(tagged) or element_ref(tagged)
        frame_ids = backtraces.get(tagged_id or "", [])
        app_names = [frames[frame_id][0] for frame_id in frame_ids if frames.get(frame_id, ("", ""))[1] == "ImageGallery"]
        if app_names:
            leaf_app_ns[app_names[0]] += weight_ns
            for name in set(app_names):
                inclusive_app_ns[name] += weight_ns

    result = {
        "photoCount": args.photo_count,
        "scenario": args.scenario,
        "runningCPUMilliseconds": round(total_running_ns / 1_000_000, 3),
        "mainThreadRunningMilliseconds": round(main_running_ns / 1_000_000, 3),
        "runningSampleCount": sample_count,
        "mainThreadRunningSampleCount": main_sample_count,
        "topLeafAppFrames": [
            {"symbol": name, "milliseconds": round(value / 1_000_000, 3)}
            for name, value in leaf_app_ns.most_common(10)
        ],
        "topInclusiveAppFrames": [
            {"symbol": name, "milliseconds": round(value / 1_000_000, 3)}
            for name, value in inclusive_app_ns.most_common(10)
        ],
    }
    payload = json.dumps(result, ensure_ascii=False, indent=2) + "\n"
    if args.output:
        args.output.write_text(payload, encoding="utf-8")
    else:
        print(payload, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
