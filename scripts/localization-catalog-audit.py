#!/usr/bin/env python3
"""Audit translations for every String(localized:) key used by production Swift."""

from __future__ import annotations

import argparse
import json
import re
import subprocess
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


FORMAT = re.compile(r"%(?:(\d+)\$)?(lld|ld|@|%)")


def signature(value: str) -> tuple:
    """Compare argument positions and ABI types, allowing positional reordering."""
    if "%" in FORMAT.sub("", value):
        raise ValueError("unsupported or incomplete placeholder")
    arguments = []
    escapes = 0
    positional = set()
    for position, kind in FORMAT.findall(value):
        if kind == "%" and not position:
            escapes += 1
            continue
        positional.add(bool(position))
        arguments.append((int(position or len(arguments) + 1), kind))
    if len(positional) > 1 or sorted(i for i, _ in arguments) != list(range(1, len(arguments) + 1)):
        raise ValueError("invalid argument positions")
    return sorted(arguments), escapes


def audit_catalog(path: Path, app: Path | None) -> list[str]:
    catalog = json.loads(path.read_text(encoding="utf-8"))["strings"]
    compiled = {}
    if app:
        for lang in SUPPORTED_LANGUAGES:
            resource = app / "Contents/Resources" / f"{lang}.lproj/Localizable.strings"
            compiled[lang] = json.loads(subprocess.check_output(
                ["plutil", "-convert", "json", "-o", "-", str(resource)]
            ))
    errors = []
    for key, entry in catalog.items():
        if not key:
            continue
        signatures = {}
        for lang in SUPPORTED_LANGUAGES:
            unit = entry.get("localizations", {}).get(lang, {}).get("stringUnit", {})
            value = unit.get("value", "")
            if not value.strip() or unit.get("state") != "translated":
                errors.append(f"{key!r} [{lang}] missing or unconfirmed")
            if app and compiled[lang].get(key) != value:
                errors.append(f"{key!r} [{lang}] compiled value differs")
            try:
                signatures[lang] = signature(value)
            except ValueError as error:
                errors.append(f"{key!r} [{lang}] {error}")
        if any(sig != signatures.get("zh-Hans") for sig in signatures.values()):
            errors.append(f"{key!r} format mismatch {signatures}")
    scope = "catalog and compiled strings" if app else "catalog"
    print(f"{scope}: {sum(bool(key) for key in catalog)} keys x {len(SUPPORTED_LANGUAGES)} languages, {len(errors)} errors")
    return errors


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-root", type=Path, default=REPO_ROOT / "ImageGallery")
    parser.add_argument(
        "--catalog",
        type=Path,
        default=REPO_ROOT / "ImageGallery" / "Localizable.xcstrings",
    )
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--all-keys", action="store_true", help="Also check catalog states and formats")
    parser.add_argument("--app", type=Path, help="Compare all keys to the built macOS app")
    args = parser.parse_args()

    errors = audit_catalog(args.catalog, args.app) if args.all_keys or args.app else []
    for error in errors:
        print(error)

    missing = missing_translations(args.source_root, args.catalog)
    if not missing:
        print("0 missing production localization values")
        return int(args.check and bool(errors))

    for key, language in missing:
        print(f"{key}\t{language}")
    print(f"Total missing values: {len(missing)}")
    return 1 if args.check else 0


if __name__ == "__main__":
    raise SystemExit(main())
