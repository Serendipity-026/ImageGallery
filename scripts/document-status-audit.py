#!/usr/bin/env python3
"""Verify that the active engineering or product task has one status across project documents."""

from __future__ import annotations

import re
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[1]
PLAN = REPO_ROOT / "docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md"
DESIGN_BOOK = REPO_ROOT / "docs/design/PROJECT-DESIGN-BOOK-2026-08-01.md"


def required_match(pattern: str, source: str, label: str) -> re.Match[str]:
    match = re.search(pattern, source, re.MULTILINE)
    if match is None:
        raise ValueError(f"missing {label}")
    return match


def main() -> int:
    try:
        plan = PLAN.read_text(encoding="utf-8")
        design_book = DESIGN_BOOK.read_text(encoding="utf-8")
        active_task = required_match(
            r"^\| 当前任务 \| \*\*((?:NP-\d+(?:\.\d+)?|FS-\d{3})) .*\*\* \|$", plan, "plan current task"
        ).group(1)
        active_status = required_match(
            r"^\| 当前状态 \| \*\*([A-Za-z ]+)\*\* \|$", plan, "plan current status"
        ).group(1).strip()
        task_row = required_match(
            rf"^\| {re.escape(active_task)} \|.*\| ([A-Za-z ]+) \|$", plan,
            f"{active_task} task row",
        )
        task_status = task_row.group(1).strip()
        design_task = required_match(
            r"当前唯一(?:产品|工程)任务是 \*\*((?:NP-\d+(?:\.\d+)?|FS-\d{3}))", design_book, "design book current task"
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
