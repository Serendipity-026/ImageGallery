#!/usr/bin/env python3
"""Check Swift comment conventions that the compiler cannot enforce.

Two gates:

- Legacy production files are grandfathered in ``comment-style-baseline.json``.
  Files outside that baseline must start with the standard file header and
  keep comments in English (CJK characters are rejected).
- Every production ``@unchecked Sendable`` declaration must carry a
  ``// Sync discipline:`` comment explaining what protects its shared state.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_BASELINE = Path(__file__).with_name("comment-style-baseline.json")
CJK_PATTERN = re.compile(r"[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]")
LINE_COMMENT_PATTERN = re.compile(r"//[^\n]*")
BLOCK_COMMENT_PATTERN = re.compile(r"/\*.*?\*/", re.DOTALL)
MULTILINE_STRING_PATTERN = re.compile(r'"""(?:.|\n)*?"""')
STRING_PATTERN = re.compile(r'"(?:[^"\\\n]|\\.)*"')
SYNC_DISCIPLINE_MARKER = "Sync discipline:"


def production_files(root: Path) -> list[Path]:
    return sorted((root / "ImageGallery").rglob("*.swift"))


def relative_to_root(path: Path, root: Path) -> str:
    return str(path.relative_to(root))


def comment_texts(source: str) -> list[str]:
    """Return comments with string literals removed so URLs do not count."""
    cleaned = MULTILINE_STRING_PATTERN.sub('""', source)
    cleaned = STRING_PATTERN.sub('""', cleaned)
    return LINE_COMMENT_PATTERN.findall(cleaned) + BLOCK_COMMENT_PATTERN.findall(cleaned)


def has_standard_header(path: Path, source: str) -> bool:
    lines = source.splitlines()
    if len(lines) < 3 or lines[0].strip() != "//":
        return False
    head = lines[:4]
    name_pattern = re.compile(r"^//\s+" + re.escape(path.name) + r"\s*$")
    module_pattern = re.compile(r"^//\s+ImageGallery\s*$")
    return any(name_pattern.match(line) for line in head) and any(
        module_pattern.match(line) for line in head
    )


def check_file(path: Path, root: Path, legacy: bool) -> list[str]:
    errors: list[str] = []
    source = path.read_text(encoding="utf-8")
    relative = relative_to_root(path, root)
    if not legacy:
        if not has_standard_header(path, source):
            errors.append(
                f"{relative}: missing standard file header "
                "(`//` + file name + `//  ImageGallery` block)"
            )
        for comment in comment_texts(source):
            match = CJK_PATTERN.search(comment)
            if match:
                excerpt = comment.strip().splitlines()[0][:80]
                errors.append(
                    f"{relative}: comment contains non-English text: {excerpt}"
                )
                break

    lines = source.splitlines()
    for index, line in enumerate(lines):
        stripped = line.strip()
        if stripped.startswith("//") or "@unchecked Sendable" not in line:
            continue
        window = lines[max(0, index - 10) : index + 1]
        if not any(SYNC_DISCIPLINE_MARKER in candidate for candidate in window):
            errors.append(
                f"{relative}:{index + 1}: @unchecked Sendable needs a "
                "`// Sync discipline:` comment"
            )
    return errors


def load_baseline(path: Path) -> set[str]:
    if not path.is_file():
        return set()
    payload = json.loads(path.read_text(encoding="utf-8"))
    return set(payload.get("legacyFiles", []))


def write_baseline(root: Path, baseline_path: Path) -> int:
    files = [relative_to_root(path, root) for path in production_files(root)]
    payload = {
        "description": (
            "Production Swift files that predate the comment-style gate. "
            "New files must carry the standard header, English comments and "
            "sync-discipline annotations. Regenerate only after a reviewed "
            "move/rename with: python3 scripts/check-comment-style.py --update-baseline"
        ),
        "legacyFiles": files,
    }
    baseline_path.write_text(
        json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    print(f"updated {baseline_path}: {len(files)} legacy files")
    return 0


def baseline_stats(root: Path, baseline_path: Path) -> dict[str, int]:
    """Count the paydown backlog tracked by ``docs/quality/engineering-health.md``."""
    legacy = load_baseline(baseline_path)
    production = production_files(root)
    stats = {
        "productionFiles": len(production),
        "legacyBaseline": len(legacy),
        "filesWithCJKComments": 0,
        "filesMissingHeader": 0,
        "legacyFilesWithCJKComments": 0,
        "legacyFilesMissingHeader": 0,
    }
    for path in production:
        source = path.read_text(encoding="utf-8")
        has_cjk = any(CJK_PATTERN.search(comment) for comment in comment_texts(source))
        has_header = has_standard_header(path, source)
        relative = relative_to_root(path, root)
        if has_cjk:
            stats["filesWithCJKComments"] += 1
            if relative in legacy:
                stats["legacyFilesWithCJKComments"] += 1
        if not has_header:
            stats["filesMissingHeader"] += 1
            if relative in legacy:
                stats["legacyFilesMissingHeader"] += 1
    return stats


def check_tree(root: Path, baseline_path: Path) -> list[str]:
    legacy = load_baseline(baseline_path)
    errors: list[str] = []
    for path in production_files(root):
        relative = relative_to_root(path, root)
        errors.extend(check_file(path, root, legacy=relative in legacy))
    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=REPO_ROOT)
    parser.add_argument("--baseline", type=Path, default=DEFAULT_BASELINE)
    parser.add_argument("--update-baseline", action="store_true")
    parser.add_argument(
        "--stats",
        action="store_true",
        help="print baseline and CJK-comment metrics as JSON, then exit",
    )
    args = parser.parse_args(argv)
    root = args.root.resolve()
    if args.update_baseline:
        return write_baseline(root, args.baseline)
    if args.stats:
        print(json.dumps(baseline_stats(root, args.baseline), indent=2, sort_keys=True))
        return 0
    errors = check_tree(root, args.baseline)
    print(f"Comment style checked: {len(production_files(root))} production Swift files")
    for message in errors:
        print(f"error: {message}", file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
