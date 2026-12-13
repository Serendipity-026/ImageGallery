#!/usr/bin/env python3
"""Check target boundaries and report Swift growth without enforcing arbitrary splits."""

from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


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
        if count > 15:
            notes.append(f"{folder.relative_to(root)}: {count} Swift files")
    for path in files:
        with path.open("rb") as source:
            count = sum(1 for _ in source)
        if count > 400:
            notes.append(f"{path.relative_to(root)}: {count} lines")
    return failures, notes


if __name__ == "__main__":
    failures, notes = inspect(ROOT)
    for note in notes:
        print("review:", note)
    for message in failures:
        print("error:", message)
    raise SystemExit(1 if failures else 0)
