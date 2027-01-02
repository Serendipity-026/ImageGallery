#!/usr/bin/env python3
"""Export the app's String Catalog as a test-only lookup table.

UI tests run in a separate process from the app, so they cannot read the app's
compiled `Localizable.strings`. This script projects `Localizable.xcstrings`
into `TestSupport/TestLocalizations.json`, which both test bundles bundle as a
resource and `TestCopy` reads to resolve expected copy in the active test
language. Run without arguments to regenerate; ``--check`` fails when the
committed JSON no longer matches the catalog.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "ImageGallery" / "Localizable.xcstrings"
OUTPUT = ROOT / "TestSupport" / "TestLocalizations.json"
LANGUAGES = ("zh-Hans", "zh-Hant", "en")


def project(catalog_path: Path = CATALOG) -> dict:
    raw = json.loads(catalog_path.read_text(encoding="utf-8"))
    strings: dict[str, dict[str, str]] = {}
    for key, entry in sorted(raw["strings"].items()):
        # The catalog contains one empty placeholder entry with no translations.
        if not key:
            continue
        localizations = entry.get("localizations", {})
        values = {}
        for language in LANGUAGES:
            unit = localizations.get(language, {}).get("stringUnit", {})
            value = unit.get("value")
            if value is None:
                raise SystemExit(f"error: {key} has no {language} value in {catalog_path.name}")
            values[language] = value
        strings[key] = values
    return {
        "version": 1,
        "source": "ImageGallery/Localizable.xcstrings",
        "languages": list(LANGUAGES),
        "strings": strings,
    }


def render(projection: dict) -> str:
    return json.dumps(projection, ensure_ascii=False, indent=2, sort_keys=True) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="verify the committed JSON is current")
    args = parser.parse_args(argv)
    rendered = render(project())
    if args.check:
        if not OUTPUT.is_file():
            print(f"error: {OUTPUT.relative_to(ROOT)} is missing; run scripts/export-test-strings.py", file=sys.stderr)
            return 1
        if OUTPUT.read_text(encoding="utf-8") != rendered:
            print(
                f"error: {OUTPUT.relative_to(ROOT)} is stale; run scripts/export-test-strings.py",
                file=sys.stderr,
            )
            return 1
        print(f"Test string catalogue is current: {len(json.loads(rendered)['strings'])} keys")
        return 0
    OUTPUT.write_text(rendered, encoding="utf-8")
    print(f"wrote {OUTPUT.relative_to(ROOT)}: {len(json.loads(rendered)['strings'])} keys")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
