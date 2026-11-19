#!/usr/bin/env python3
"""Checks that every relative link in the documentation resolves.

A link that points at a renamed file is worse than no link: the reader trusts
it, clicks it, and lands on a 404 instead of the answer. This walks every
tracked Markdown file, resolves each relative target against the file that
contains it, and verifies that the fragment names a heading that exists.

Usage:
    python3 scripts/check-docs-links.py
    python3 scripts/check-docs-links.py --quiet   # only print failures
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

SKIP_DIRECTORIES = {
    ".git",
    "build",
    "DerivedData",
    "node_modules",
    "__pycache__",
    ".workbuddy",
    "docs/Output",
}

# 过程材料：审计、设计稿、评审、验收证据。它们是某个时间点的记录，冻结不改；
# 里面的链接指向当时的目录结构，翻修它们只会制造与事实无关的 diff。
PROCESS_PREFIXES = (
    "docs/audit/",
    "docs/design/",
    "docs/reviews/",
    "docs/evidence/",
)

LINK_PATTERN = re.compile(r"\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
REFERENCE_PATTERN = re.compile(r"^\s{0,3}\[[^\]]+\]:\s*(\S+)", re.M)
FENCE_PATTERN = re.compile(r"^```.*?^```", re.S | re.M)
HEADING_PATTERN = re.compile(r"^(#{1,6})\s+(.*)$", re.M)
INLINE_CODE = re.compile(r"`[^`]*`")


def tracked_markdown() -> list[Path]:
    """Files Git knows about, so untracked scratch notes never fail the check."""
    try:
        output = subprocess.run(
            ["git", "ls-files", "*.md"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=True,
        ).stdout
        paths = [ROOT / line for line in output.splitlines() if line.strip()]
    except (subprocess.CalledProcessError, FileNotFoundError):
        paths = list(ROOT.rglob("*.md"))

    return [
        path
        for path in paths
        if path.is_file()
        and not any(part in SKIP_DIRECTORIES for part in path.relative_to(ROOT).parts)
        and not str(path.relative_to(ROOT)).startswith(PROCESS_PREFIXES)
    ]


def slugify(heading: str) -> str:
    """Approximates GitHub's heading anchors.

    GitHub lowercases, drops punctuation, and turns spaces into hyphens while
    keeping letters from any script. Emphasis markers and inline code are
    removed first because they do not survive into the anchor.
    """
    text = INLINE_CODE.sub("", heading)
    text = re.sub(r"[*_~]", "", text)
    text = text.strip().lower()
    kept = []
    for character in text:
        if character.isalnum() or character in {" ", "-", "_"}:
            kept.append(character)
    return "".join(kept).replace(" ", "-")


def anchors_for(path: Path) -> set[str]:
    text = FENCE_PATTERN.sub("", path.read_text(encoding="utf-8", errors="ignore"))
    return {slugify(match.group(2)) for match in HEADING_PATTERN.finditer(text)}


def links_in(path: Path) -> list[str]:
    text = FENCE_PATTERN.sub("", path.read_text(encoding="utf-8", errors="ignore"))
    found = LINK_PATTERN.findall(text) + REFERENCE_PATTERN.findall(text)
    # Images are links too, but a missing screenshot is caught by the same rule.
    return [link for link in found if link]


def is_external(target: str) -> bool:
    return bool(
        re.match(r"^[a-zA-Z][a-zA-Z0-9+.-]*:", target)  # scheme: http, mailto, x-apple
        or target.startswith("//")
    )


def check() -> tuple[int, list[str]]:
    files = tracked_markdown()
    existing = {path.resolve() for path in files}
    problems: list[str] = []
    checked = 0

    for source in files:
        for raw_target in links_in(source):
            target = raw_target.strip()
            if not target or is_external(target):
                continue

            path_part, _, fragment = target.partition("#")
            path_part = path_part.split("?")[0]

            if not path_part:
                destination = source
            else:
                destination = (source.parent / path_part).resolve()

            checked += 1
            relative_source = source.relative_to(ROOT)

            if not destination.exists():
                problems.append(f"{relative_source}: 目标不存在 {target}")
                continue

            if destination.is_dir():
                # GitHub renders a directory link as its file listing, so a
                # folder is a valid target even without a README inside.
                continue
            elif destination.suffix.lower() not in {".md", ".markdown"}:
                continue  # 指向图片或其他资源，存在即可

            if fragment:
                if destination not in existing and not destination.is_file():
                    continue
                if fragment not in anchors_for(destination):
                    problems.append(f"{relative_source}: 锚点不存在 {target}")

    return checked, problems


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--quiet", action="store_true", help="only print failures")
    arguments = parser.parse_args()

    checked, problems = check()

    if problems:
        for problem in problems:
            print(f"  FAIL {problem}", file=sys.stderr)
        print(f"\n{len(problems)} broken link(s) out of {checked} checked", file=sys.stderr)
        return 1

    if not arguments.quiet:
        print(f"  {checked} relative links checked, all resolve")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
