#!/usr/bin/env python3
"""Reject public OSLog interpolations that can contain user-derived content."""

from __future__ import annotations

import argparse
import re
from pathlib import Path


SENSITIVE_VALUE = re.compile(
    r"(?:\burl\b|\.path\b|lastPathComponent|filename|\bquery\b|\bsearch\b|"
    r"\btrimmed\b|legacyString|\bname\b|localizedDescription|technicalDetail|"
    r"userMessage|report\.message|String\s*\(\s*describing\s*:\s*error)",
    re.IGNORECASE,
)


def interpolations(source: str):
    """Yield each Swift string interpolation body with its source offset."""
    start = 0
    while (marker := source.find("\\(", start)) != -1:
        depth = 1
        index = marker + 2
        while index < len(source) and depth:
            if source[index] == "(":
                depth += 1
            elif source[index] == ")":
                depth -= 1
            index += 1
        if depth == 0:
            yield marker, source[marker + 2 : index - 1]
        start = index


def main() -> int:
    parser = argparse.ArgumentParser(description="Check OSLog privacy annotations")
    parser.add_argument("--root", type=Path, required=True)
    args = parser.parse_args()

    findings: list[str] = []
    for path in sorted(args.root.rglob("*.swift")):
        source = path.read_text(encoding="utf-8")
        for offset, body in interpolations(source):
            if "privacy: .public" not in body or not SENSITIVE_VALUE.search(body):
                continue
            line = source.count("\n", 0, offset) + 1
            findings.append(f"{path}:{line}: user-derived OSLog value must be private")

    if findings:
        print("\n".join(findings))
        return 1
    print("0 public user-derived OSLog interpolations")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
