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
    active = re.findall(r"^\| ((?:NP-|FS-|EH-|AI-)[\d.]+) \| .*? \| In Progress \|$", plan, re.MULTILINE)
    if active != [active_task]:
        raise ValueError(f"expected one active task, found {active}")
    ai = re.findall(r"^\| (AI-\d+) \| .*? \| ([A-Za-z ]+) \|$", plan, re.MULTILINE)
    if ai or active_task.startswith("AI-"):
        if [key for key, _ in ai] != [f"AI-{n:02}" for n in range(13)]:
            raise ValueError("expected ordered AI-00 through AI-12 exactly once")
        if active_task.startswith("AI-"):
            for key, status in ai:
                expected = "Done" if key < active_task else "Pending"
                if key != active_task and status != expected:
                    raise ValueError(f"{key} expected {expected}, got {status}")
    for number, status in rows:
        key = f"EH-{number}"
        expected = "Done"
        if active_task.startswith("EH-") and key >= active_task:
            expected = "In Progress" if key == active_task else "Pending"
        if status != expected:
            raise ValueError(f"{key} expected {expected}, got {status}")


def validate_design_steps(plan: str, active_task: str) -> str:
    """DS steps belong to NP-1906 and never compete with the product queue."""
    counts = (4, 4, 4, 5, 3, 4, 5, 3, 4, 4)
    expected = [
        f"DS-{group:02}.{step}"
        for group, count in enumerate(counts, 1)
        for step in range(1, count + 1)
    ]
    rows = [
        [cell.strip() for cell in line.strip("|").split("|")]
        for line in plan.splitlines() if line.startswith("| DS-")
    ]
    if [row[0] for row in rows] != expected:
        raise ValueError("expected all 40 ordered DS steps from DS-01.1 to DS-10.4")

    current = None
    for row in rows:
        if len(row) != 7 or not all(row):
            raise ValueError(f"{row[0]} requires seven populated columns")
        key, _, priority, _, _, status, evidence = row
        if priority not in {"P0", "P1"} or status not in {"Pending", "In Progress", "Blocked", "Done"}:
            raise ValueError(f"{key} invalid priority or status")
        if current and status != "Pending":
            raise ValueError(f"{key} must wait for {current}")
        if status == "Done":
            if not re.search(r"\[[^\]]+\]\(\.\./evidence/phase19/[^)\s]+\)", evidence):
                raise ValueError(f"{key} missing Phase 19 evidence link")
        elif current is None:
            if status == "In Progress" and active_task != "NP-1906":
                raise ValueError(f"{key} requires active NP-1906")
            current = f"{key} ({status})"
    return current or "all 40 done"


def main() -> int:
    try:
        plan = PLAN.read_text(encoding="utf-8")
        design_book = DESIGN_BOOK.read_text(encoding="utf-8")
        active_task = required_match(
            r"^\| 当前任务 \| \*\*((?:NP-\d+(?:\.\d+)?|(?:FS|EH)-\d{3}|AI-\d{2})) .*\*\* \|$", plan, "plan current task"
        ).group(1)
        validate_queue(plan, active_task)
        design_step = validate_design_steps(plan, active_task)
        active_status = required_match(
            r"^\| 当前状态 \| \*\*([A-Za-z ]+)\*\* \|$", plan, "plan current status"
        ).group(1).strip()
        task_row = required_match(
            rf"^\| {re.escape(active_task)} \|.*\| ([A-Za-z ]+) \|$", plan,
            f"{active_task} task row",
        )
        task_status = task_row.group(1).strip()
        design_task = required_match(
            r"当前唯一(?:产品|工程)任务是 \*\*((?:NP-\d+(?:\.\d+)?|(?:FS|EH)-\d{3}|AI-\d{2}))", design_book, "design book current task"
        ).group(1)
    except ValueError as error:
        print(f"document status audit: FAIL — {error}")
        return 1

    if active_task == "NP-1906":
        print(f"Design System 2.1: {design_step}")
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
