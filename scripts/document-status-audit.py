#!/usr/bin/env python3
"""Verify that the active engineering or product task has one status across project documents."""

from __future__ import annotations

import re
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[1]
PLAN = REPO_ROOT / "docs/plans/master-plan.md"
DESIGN_BOOK = REPO_ROOT / "docs/design/product-design.md"


def required_match(pattern: str, source: str, label: str) -> re.Match[str]:
    match = re.search(pattern, source, re.MULTILINE)
    if match is None:
        raise ValueError(f"missing {label}")
    return match


def validate_queue(plan: str, active_task: str) -> None:
    rows = re.findall(r"^\| EH-(\d{3}) \| .*? \| ([A-Za-z ]+) \|$", plan, re.MULTILINE)
    if [number for number, _ in rows] != [f"{i:03}" for i in range(1, 41)]:
        raise ValueError("expected ordered EH-001 through EH-040 exactly once")
    active = re.findall(r"^\| ((?:NP-|FS-|EH-)[\d.]+) \| .*? \| In Progress \|$", plan, re.MULTILINE)
    if active != [active_task]:
        raise ValueError(f"expected one active task, found {active}")
    for number, status in rows:
        key = f"EH-{number}"
        expected = "Done"
        if active_task.startswith("EH-") and key >= active_task:
            expected = "In Progress" if key == active_task else "Pending"
        if status != expected:
            raise ValueError(f"{key} expected {expected}, got {status}")


def main() -> int:
    try:
        plan = PLAN.read_text(encoding="utf-8")
        design_book = DESIGN_BOOK.read_text(encoding="utf-8")
        active_task = required_match(
            r"^\| 当前任务 \| \*\*((?:NP-\d+(?:\.\d+)?|(?:FS|EH)-\d{3})) .*\*\* \|$", plan, "plan current task"
        ).group(1)
        validate_queue(plan, active_task)
        active_status = required_match(
            r"^\| 当前状态 \| \*\*([A-Za-z ]+)\*\* \|$", plan, "plan current status"
        ).group(1).strip()
        task_row = required_match(
            rf"^\| {re.escape(active_task)} \|.*\| ([A-Za-z ]+) \|$", plan,
            f"{active_task} task row",
        )
        task_status = task_row.group(1).strip()
        design_task = required_match(
            r"当前唯一(?:产品|工程)任务是 \*\*((?:NP-\d+(?:\.\d+)?|(?:FS|EH)-\d{3}))", design_book, "design book current task"
        ).group(1)
    except ValueError as error:
        print(f"document status audit: FAIL — {error}")
        return 1

    if task_status != active_status:
        print(
            "document status audit: FAIL — "
            f"{active_task} snapshot={active_status}, task table={task_status}"
        )
        return 1
    if design_task != active_task:
        print(
            "document status audit: FAIL — "
            f"plan={active_task}, design book={design_task}"
        )
        return 1

    print(f"document status audit: PASS — {active_task} is {active_status}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
