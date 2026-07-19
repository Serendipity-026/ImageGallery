#!/usr/bin/env python3
"""Audit translations for every String(localized:) key used by production Swift."""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[1]
KEY_PATTERN = re.compile(r'String\s*\(\s*localized:\s*"([^"]+)"')
SUPPORTED_LANGUAGES = ("en", "zh-Hans", "zh-Hant")


def referenced_keys(source_root: Path) -> set[str]:
    keys: set[str] = set()
    for path in source_root.rglob("*.swift"):
        keys.update(KEY_PATTERN.findall(path.read_text(encoding="utf-8")))
    return keys


def missing_translations(source_root: Path, catalog_path: Path) -> list[tuple[str, str]]:
    catalog = json.loads(catalog_path.read_text(encoding="utf-8")).get("strings", {})
    missing: list[tuple[str, str]] = []
    for key in sorted(referenced_keys(source_root)):
        entry = catalog.get(key, {})
        for language in SUPPORTED_LANGUAGES:
            value = (
                entry.get("localizations", {})
                .get(language, {})
                .get("stringUnit", {})
                .get("value", "")
            )
            if not value:
                missing.append((key, language))
    return missing


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-root", type=Path, default=REPO_ROOT / "ImageGallery")
    parser.add_argument(
        "--catalog",
        type=Path,
        default=REPO_ROOT / "ImageGallery" / "Localizable.xcstrings",
    )
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()

    missing = missing_translations(args.source_root, args.catalog)
    if not missing:
        print("0 missing production localization values")
        return 0

    for key, language in missing:
        print(f"{key}\t{language}")
    print(f"Total missing values: {len(missing)}")
    return 1 if args.check else 0


if __name__ == "__main__":
    raise SystemExit(main())
