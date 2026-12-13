#!/usr/bin/env python3
"""Checks that every relative link in the documentation resolves.

A link that points at a renamed file is worse than no link: the reader trusts
it, clicks it, and lands on a 404 instead of the answer. This walks every
tracked or non-ignored new Markdown file, resolves each relative target against the file that
contains it, and verifies that the fragment names a heading that exists.

Usage:
    python3 scripts/check-docs-links.py
    python3 scripts/check-docs-links.py --quiet   # only print failures
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parent.parent

LINK_PATTERN = re.compile(r"\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
REFERENCE_PATTERN = re.compile(r"^\s{0,3}\[[^\]]+\]:\s*(\S+)", re.M)
FENCE_PATTERN = re.compile(r"^(```|~~~).*?^\1", re.S | re.M)
HEADING_PATTERN = re.compile(r"^(#{1,6})\s+(.*)$", re.M)
INLINE_CODE = re.compile(r"`[^`]*`")


def project_files() -> set[Path]:
    """Match the files a project snapshot can contain, including new work."""
    output = subprocess.check_output(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard", "-z"],
        cwd=ROOT,
    )
    return {
        ROOT / os.fsdecode(name) for name in output.split(b"\0")
        if name and (ROOT / os.fsdecode(name)).is_file()
    }


def valid_line_range(path: Path, fragment: str) -> bool:
    match = re.fullmatch(r"L([1-9]\d*)(?:-L([1-9]\d*))?", fragment)
    if not match:
        return False
    start = int(match[1])
    end = int(match[2] or start)
    with path.open("rb") as source:
        return start <= end <= sum(1 for _ in source)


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
    headings = {slugify(match.group(2)) for match in HEADING_PATTERN.finditer(text)}
    return headings | set(re.findall(r"""<a\b[^>]*\b(?:id|name)=["']([^"']+)["']""", text, re.I))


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
    existing = project_files()
    files = sorted(path for path in existing if path.suffix.lower() in {".md", ".markdown"})
    directories = {parent for path in existing for parent in path.parents if parent.is_relative_to(ROOT)}
    problems: list[str] = []
    checked = 0

    for source in files:
        for raw_target in links_in(source):
            target = raw_target.strip()
            if not target or is_external(target):
                continue

            path_part, _, fragment = target.partition("#")
            path_part = unquote(path_part.split("?")[0])
            fragment = unquote(fragment)

            if not path_part:
                destination = source
            else:
                destination = Path(os.path.abspath(source.parent / path_part))

            checked += 1
            relative_source = source.relative_to(ROOT)

            if destination in directories:
                continue
            if destination not in existing:
                problems.append(f"{relative_source}: 目标缺失或不在项目清单中 {target}")
                continue
            if not fragment:
                continue
            if valid_line_range(destination, fragment):
                continue
            if destination.suffix.lower() in {".md", ".markdown"}:
                if fragment not in anchors_for(destination):
                    problems.append(f"{relative_source}: 锚点不存在 {target}")
            elif re.fullmatch(r"L\d+(?:-L\d+)?", fragment):
                problems.append(f"{relative_source}: 行号无效 {target}")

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
