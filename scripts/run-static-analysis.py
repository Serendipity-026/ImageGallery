#!/usr/bin/env python3
"""Run the repository's static scanners with an explicit CI contract.

Current classification:
- private-accessor-scan: gate (trusted compiler-error patterns)
- log-privacy-scan: gate (user-derived OSLog values are private)
- document-status-audit: gate (active NP, EH or FS task is consistent across project records)
- toolbar-i18n-scan: gate (inline Chinese interface strings)
- localization-catalog-audit: gate (all production references have three values)
- project-layout: gate (target boundaries, advisory size report)
- complexity-budgets: gate (candidate function complexity only ratchets down)
- test-strings: gate (test string catalogue matches Localizable.xcstrings)
- comment-style: gate (new Swift files follow header/English comment rules; @unchecked Sendable documents sync discipline)
- docs-links: gate (documentation links resolve to existing files and headings)

Every per-source scanner runs on the app target AND on each extra source root
(the Safari extension and shared security code by default), so new extension
code cannot bypass the gate. Repo-wide checks run exactly once.
"""

from __future__ import annotations

import argparse
import subprocess
import sys
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_EXTRA_ROOTS = [Path("ImageGallerySafariExtension"), Path("Shared"), Path("NativeHost")]


def run_scanner(
    name: str,
    classification: str,
    command: list[str],
    report_dir: Path | None,
) -> int:
    result = subprocess.run(
        command,
        cwd=REPO_ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        check=False,
    )
    heading = f"[{classification.upper()}] {name}"
    print(f"\n=== {heading} ===")
    print(result.stdout, end="" if result.stdout.endswith("\n") else "\n")
    print(f"exit={result.returncode}")

    if report_dir is not None:
        report_dir.mkdir(parents=True, exist_ok=True)
        (report_dir / f"{name}.txt").write_text(
            f"classification={classification}\nexit={result.returncode}\n\n{result.stdout}",
            encoding="utf-8",
        )

    if result.returncode < 0:
        # subprocess uses negative codes for Unix signal termination. Never
        # feed that value to max(0, status), which would turn SIGKILL into PASS.
        return 2
    if classification == "gate":
        return result.returncode
    # Advisory scanners encode findings in their report while returning zero.
    # Any non-zero status therefore means invocation/parser failure, not debt,
    # and must fail the job instead of being mistaken for an advisory finding.
    return result.returncode


def per_root_scans(source_root: Path) -> list[tuple[str, str, list[str]]]:
    python = sys.executable
    return [
        (
            "private-accessor",
            "gate",
            [python, str(REPO_ROOT / "scripts" / "scans" / "private-accessor-scan.py"), "--root", str(source_root), "--check"],
        ),
        (
            "log-privacy",
            "gate",
            [python, str(REPO_ROOT / "scripts" / "log-privacy-scan.py"), "--root", str(source_root)],
        ),
        (
            "i18n",
            "gate",
            [python, str(REPO_ROOT / "scripts" / "scans" / "toolbar-i18n-scan.py"), "--root", str(source_root), "--check"],
        ),
        (
            "localization-catalog",
            "gate",
            [
                python,
                str(REPO_ROOT / "scripts" / "localization-catalog-audit.py"),
                "--source-root",
                str(source_root),
                "--check",
            ],
        ),
    ]


def repo_wide_scans() -> list[tuple[str, str, list[str]]]:
    return [
        (
            "extension-access",
            "gate",
            ["swift", "-D", "EXTENSION_ACCESS_SCAN",
             str(REPO_ROOT / "ImageGalleryTests/BrowserExtension/ExtensionAccessTests.swift")],
        ),
        (
            "document-headers", "gate",
            [sys.executable, str(REPO_ROOT / "scripts" / "check_documents.py")],
        ),
        (
            "comment-style", "gate",
            [sys.executable, str(REPO_ROOT / "scripts" / "check-comment-style.py")],
        ),
        (
            "layer-boundaries", "gate",
            [sys.executable, str(REPO_ROOT / "scripts" / "engineering-health.py"), "--check"],
        ),
        (
            "document-status",
            "gate",
            [sys.executable, str(REPO_ROOT / "scripts" / "document-status-audit.py")],
        ),
        (
            "project-layout",
            "gate",
            [sys.executable, str(REPO_ROOT / "scripts" / "check-project-layout.py")],
        ),
        (
            "complexity-budgets",
            "gate",
            [sys.executable, str(REPO_ROOT / "scripts" / "check-complexity.py")],
        ),
        (
            "test-strings",
            "gate",
            [sys.executable, str(REPO_ROOT / "scripts" / "export-test-strings.py"), "--check"],
        ),
        (
            "tracked-asset-budget",
            "gate",
            [sys.executable, str(REPO_ROOT / "scripts" / "check-tracked-asset-budget.py")],
        ),
        # A link that points at a renamed file is worse than no link: the reader
        # trusts it, clicks it, and lands on a 404 instead of the answer. This
        # gate joined the CI contract in 2026-11-30 after the check ran out of
        # band (89 links) while the gate set still let stale links through.
        (
            "docs-links",
            "gate",
            [sys.executable, str(REPO_ROOT / "scripts" / "check-docs-links.py"), "--quiet"],
        ),
    ]


def main() -> int:
    parser = argparse.ArgumentParser(description="Run ImageGallery static analysis")
    parser.add_argument(
        "--source-root",
        type=Path,
        default=REPO_ROOT / "ImageGallery",
        help="Primary Swift source root passed to every per-root scanner",
    )
    parser.add_argument(
        "--extra-source-root",
        type=Path,
        action="append",
        default=None,
        help="Additional Swift source root to scan with the same scanners "
             "(repeatable). Defaults to the Safari extension directory.",
    )
    parser.add_argument(
        "--report-dir",
        type=Path,
        help="optional directory for CI artifact reports",
    )
    args = parser.parse_args()

    extras = args.extra_source_root if args.extra_source_root is not None else DEFAULT_EXTRA_ROOTS
    roots: list[Path] = [args.source_root.resolve()]
    for extra in extras:
        candidate = (REPO_ROOT / extra).resolve() if not extra.is_absolute() else extra.resolve()
        if not candidate.is_dir():
            print(f"❌ extra source root missing: {candidate}", file=sys.stderr)
            return 2
        if candidate not in roots:
            roots.append(candidate)

    gate_status = 0
    for name, classification, command in repo_wide_scans():
        gate_status = max(
            gate_status, run_scanner(name, classification, command, args.report_dir)
        )

    for index, root in enumerate(roots):
        suffix = "" if index == 0 else f"-{root.name}"
        for name, classification, command in per_root_scans(root):
            gate_status = max(
                gate_status,
                run_scanner(f"{name}{suffix}", classification, command, args.report_dir),
            )

    print("\nStatic analysis gate: PASS" if gate_status == 0 else "\nStatic analysis gate: FAIL")
    return gate_status


if __name__ == "__main__":
    raise SystemExit(main())
