#!/usr/bin/env python3
"""Compare UI glossary rows with the catalog and optionally a built app."""

import argparse
import json
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
LANGUAGES = ("zh-Hans", "zh-Hant", "en")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--app", type=Path, help="Check compiled Localizable.strings too")
    args = parser.parse_args()
    catalog = json.loads((ROOT / "ImageGallery/Localizable.xcstrings").read_text())["strings"]
    compiled = {}
    if args.app:
        for lang in LANGUAGES:
            path = args.app / "Contents/Resources" / f"{lang}.lproj/Localizable.strings"
            compiled[lang] = json.loads(subprocess.check_output(
                ["plutil", "-convert", "json", "-o", "-", str(path)]
            ))

    glossary = (ROOT / "docs/design/terminology.md").read_text()
    seen = set()
    rows = 0
    errors = []
    for number, line in enumerate(glossary.splitlines(), 1):
        if not line.startswith("|") or line.startswith(("|---", "| 简体中文 |")):
            continue
        cells = [cell.strip() for cell in line.strip("|").split("|")]
        if len(cells) != 4 or not re.fullmatch(r"`\w+`( `\w+`)*", cells[-1]):
            errors.append(f"Malformed glossary row {number}")
            continue
        rows += 1
        for key in cells[-1].replace("`", "").split():
            if key in seen:
                errors.append(f"Duplicate key {key} at row {number}")
            seen.add(key)
            translations = catalog.get(key, {}).get("localizations", {})
            for lang, expected in zip(LANGUAGES, cells):
                unit = translations.get(lang, {}).get("stringUnit", {})
                actual = unit.get("value")
                if unit.get("state") == "new":
                    errors.append(f"{key} [{lang}] unconfirmed value may be omitted at build time")
                if not expected or actual != expected:
                    errors.append(f"{key} [{lang}] expected {expected!r}, catalog has {actual!r}")
                if compiled and compiled[lang].get(key) != expected:
                    errors.append(f"{key} [{lang}] compiled value differs from glossary")

    if not rows:
        errors.append("No glossary rows found")
    for error in errors:
        print(error)
    print(f"{rows} rows, {len(seen)} keys, {len(LANGUAGES)} languages, {len(errors)} errors")
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
