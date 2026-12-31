#!/usr/bin/env python3
"""Check target boundaries and keep large Swift files from growing.

Size is reported as an advisory review note, but growth is not: every file
over 400 lines and every directory holding more than 15 Swift files has a
recorded budget in ``size-budgets.json``. A budget may only move down; adding
a file that crosses a threshold or growing an existing one fails the gate until
the code is split or the budget is explicitly ratcheted down in the same change.
"""

from collections import Counter
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUDGETS = Path(__file__).with_name("size-budgets.json")
LINE_LIMIT = 400
DIRECTORY_FILE_LIMIT = 15


def inspect(root: Path) -> tuple[list[str], list[str]]:
    app = root / "ImageGallery"
    tests = root / "ImageGalleryUITests"
    failures, notes = [], []
    for path in (app / "Scenes/MainWindow/Workspace", tests / "Resources/test-fixtures"):
        if not path.is_dir():
            failures.append(f"missing {path.relative_to(root)}")
    for path in (app / "Scenes/MainWindow/PhotosStyle", app / "Docs"):
        if path.exists():
            failures.append(f"retired path {path.relative_to(root)}")
    for path in sorted(tests.glob("*.swift")):
        failures.append(f"group UI tests by scenario: {path.name}")
    files = sorted(app.rglob("*.swift"))
    for folder, count in Counter(path.parent for path in files).items():
        if count > DIRECTORY_FILE_LIMIT:
            notes.append(f"{folder.relative_to(root)}: {count} Swift files")
    for path in files:
        with path.open("rb") as source:
            count = sum(1 for _ in source)
        if count > LINE_LIMIT:
            notes.append(f"{path.relative_to(root)}: {count} lines")
    return failures, notes


def measure_sizes(root: Path) -> dict[str, dict[str, int]]:
    files = sorted((root / "ImageGallery").rglob("*.swift"))
    over_lines: dict[str, int] = {}
    for path in files:
        with path.open("rb") as source:
            count = sum(1 for _ in source)
        if count > LINE_LIMIT:
            over_lines[str(path.relative_to(root))] = count
    over_files: dict[str, int] = {}
    for folder, count in Counter(path.parent for path in files).items():
        if count > DIRECTORY_FILE_LIMIT:
            over_files[str(folder.relative_to(root))] = count
    return {
        "files": dict(sorted(over_lines.items())),
        "directories": dict(sorted(over_files.items())),
    }


def check_budgets(root: Path, budgets: dict[str, dict[str, int]]) -> list[str]:
    current = measure_sizes(root)
    failures: list[str] = []
    for kind, label, threshold in (
        ("files", "file", f"{LINE_LIMIT} lines"),
        ("directories", "directory", f"{DIRECTORY_FILE_LIMIT} Swift files"),
    ):
        recorded = budgets.get(kind, {})
        for path, count in current[kind].items():
            allowed = recorded.get(path)
            if allowed is None:
                failures.append(f"new over-budget {label} {path}: {count} (limit {threshold}); split it")
            elif count > allowed:
                failures.append(
                    f"{label} {path} grew from {allowed} to {count}; split it instead of raising the budget"
                )
            elif count < allowed:
                failures.append(
                    f"stale budget for {label} {path}: {count} < recorded {allowed}; run --update-budgets"
                )
        for path in recorded:
            if path not in current[kind]:
                failures.append(
                    f"stale budget entry for {label} {path}: no longer above {threshold}; run --update-budgets"
                )
    return failures


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--update-budgets",
        action="store_true",
        help="rewrite size-budgets.json from the current tree, then exit",
    )
    args = parser.parse_args(argv)
    if args.update_budgets:
        budgets = measure_sizes(ROOT)
        BUDGETS.write_text(json.dumps(budgets, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        print(
            f"updated {BUDGETS.relative_to(ROOT)}: "
            f"{len(budgets['files'])} files, {len(budgets['directories'])} directories"
        )
        return 0

    failures, notes = inspect(ROOT)
    for note in notes:
        print("review:", note)
    budgets = json.loads(BUDGETS.read_text(encoding="utf-8")) if BUDGETS.exists() else {}
    failures += check_budgets(ROOT, budgets)
    for message in failures:
        print("error:", message)
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
