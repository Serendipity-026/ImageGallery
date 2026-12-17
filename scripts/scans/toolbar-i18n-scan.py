#!/usr/bin/env python3
"""Find inline Chinese user-facing strings in production SwiftUI views.

The default invocation is advisory and exits zero after printing findings.
Pass ``--check`` when a zero-debt source tree should be enforced as a gate.
"""

from __future__ import annotations

import argparse
import re
import sys
from collections import defaultdict
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_SOURCE_ROOT = REPO_ROOT / "ImageGallery"

PATTERNS = {
    "Label_inline_zh": re.compile(r'\bLabel\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"'),
    "Text_inline_zh": re.compile(r'\bText\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"'),
    "Button_inline_zh": re.compile(r'\bButton\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"'),
    "Menu_inline_zh": re.compile(r'\bMenu\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"'),
    "help_inline_zh": re.compile(r'\.help\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"'),
    "a11y_label_inline_zh": re.compile(
        r'\.accessibilityLabel\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"'
    ),
    "a11y_hint_inline_zh": re.compile(
        r'\.accessibilityHint\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"'
    ),
    "a11y_value_inline_zh": re.compile(
        r'\.accessibilityValue\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"'
    ),
    "alert_message_inline_zh": re.compile(
        r'\b(?:messageText|informativeText)\s*=\s*"([^"]*[\u4e00-\u9fff][^"]*)"'
    ),
    "panel_copy_inline_zh": re.compile(
        r'\b(?:message|prompt)\s*=\s*"([^"]*[\u4e00-\u9fff][^"]*)"'
    ),
    "table_column_inline_zh": re.compile(
        r'\bTableColumn\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"'
    ),
    "window_title_inline_zh": re.compile(
        r'\breturn\s+"(ImageGallery[^"\n]*[\u4e00-\u9fff][^"]*)"'
    ),
}


def scan(source_root: Path) -> dict[str, list[tuple[Path, int, str]]]:
    findings: dict[str, list[tuple[Path, int, str]]] = defaultdict(list)
    for path in sorted(source_root.rglob("*.swift")):
        try:
            text = path.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        in_block_comment = False
        for line_number, line in enumerate(text.splitlines(), 1):
            stripped = line.strip()
            if in_block_comment:
                if "*/" in stripped:
                    in_block_comment = False
                continue
            if stripped.startswith("/*"):
                in_block_comment = "*/" not in stripped
                continue
            if stripped.startswith("//") or stripped.startswith("*"):
                continue
            for category, pattern in PATTERNS.items():
                for match in pattern.finditer(line):
                    content = match.group(1)
                    if "\\(" in content and category not in {
                        "alert_message_inline_zh",
                        "panel_copy_inline_zh",
                        "window_title_inline_zh",
                    }:
                        continue
                    findings[category].append((path, line_number, content[:60]))
    return findings


def display_path(path: Path) -> str:
    try:
        return str(path.resolve().relative_to(REPO_ROOT))
    except ValueError:
        return str(path)


def main() -> int:
    parser = argparse.ArgumentParser(description="ImageGallery inline i18n scanner")
    parser.add_argument(
        "--root",
        type=Path,
        default=DEFAULT_SOURCE_ROOT,
        help="production Swift source root (default: ImageGallery)",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="exit 1 when findings exist; default mode is advisory",
    )
    args = parser.parse_args()

    source_root = args.root.resolve()
    if not source_root.is_dir():
        print(f"error: source root does not exist: {source_root}", file=sys.stderr)
        return 2

    findings = scan(source_root)
    total = sum(len(items) for items in findings.values())
    if total == 0:
        print(f"✅ 0 issue ({len(list(source_root.rglob('*.swift')))} Swift files scanned)")
        return 0

    for category in sorted(findings):
        items = findings[category]
        print(f"=== {category} ({len(items)}) ===")
        for path, line, content in items:
            print(f'  {display_path(path)}:{line} "{content}"')
    print(f"\nTotal: {total}")
    print("Mode: gate" if args.check else "Mode: advisory")
    return 1 if args.check else 0


if __name__ == "__main__":
    raise SystemExit(main())
