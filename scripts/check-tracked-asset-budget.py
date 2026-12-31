#!/usr/bin/env python3
"""Fail when tracked large assets exceed the repository budget.

Acceptance evidence, fixtures and release bundles are recorded in-repo on
purpose, but that cost has to stay bounded. Every tracked file at or above
--min-kb counts towards --budget-mb. When the budget is exceeded, move the new
batch to external storage or raise the budget deliberately after a size review;
do not silently keep adding binary evidence.
"""

from __future__ import annotations

import argparse
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_BUDGET_MB = 420.0
DEFAULT_MIN_KB = 256.0


def tracked_files(root: Path) -> list[str]:
    result = subprocess.run(
        ["git", "-C", str(root), "ls-files", "-z"],
        capture_output=True,
        check=False,
    )
    if result.returncode != 0:
        message = result.stderr.decode("utf-8", "replace").strip()
        raise RuntimeError(message or "git ls-files failed")
    return [entry for entry in result.stdout.decode("utf-8", "surrogateescape").split("\0") if entry]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=REPO_ROOT, help="repository root (default: this checkout)")
    parser.add_argument("--budget-mb", type=float, default=DEFAULT_BUDGET_MB, help="total budget for large tracked files")
    parser.add_argument("--min-kb", type=float, default=DEFAULT_MIN_KB, help="files at or above this size count")
    args = parser.parse_args()

    if args.budget_mb <= 0 or args.min_kb <= 0:
        print("error: --budget-mb and --min-kb must be positive", file=sys.stderr)
        return 2

    try:
        files = tracked_files(args.root)
    except RuntimeError as error:
        print(f"error: cannot enumerate tracked files: {error}", file=sys.stderr)
        return 2

    threshold = int(args.min_kb * 1024)
    budget = int(args.budget_mb * 1024 * 1024)
    total = 0
    count = 0
    largest: list[tuple[int, str]] = []
    for relative in files:
        try:
            size = (args.root / relative).stat().st_size
        except OSError:
            continue
        if size >= threshold:
            total += size
            count += 1
            largest.append((size, relative))

    print(
        f"tracked assets >= {args.min_kb:g} KB: {count} files, "
        f"{total / 1048576:.1f} MB (budget {args.budget_mb:g} MB)"
    )
    if total <= budget:
        return 0

    largest.sort(reverse=True)
    print(
        f"over budget by {(total - budget) / 1048576:.1f} MB; move new evidence to external "
        "storage or raise the budget deliberately.",
        file=sys.stderr,
    )
    for size, relative in largest[:5]:
        print(f"  {size / 1048576:6.1f} MB  {relative}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
