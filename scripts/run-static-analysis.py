#!/usr/bin/env python3
"""Run the repository's static scanners with an explicit CI contract.

Current classification:
- private-accessor-scan: gate (trusted compiler-error patterns)
- log-privacy-scan: gate (user-derived OSLog values are private)
- document-status-audit: gate (active NP task is consistent across project records)
- toolbar-i18n-scan: advisory (existing localization debt)
- localization-catalog-audit: gate (all production references have three values)
"""

from __future__ import annotations

import argparse
import subprocess
import sys
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[1]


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


def main() -> int:
    parser = argparse.ArgumentParser(description="Run ImageGallery static analysis")
    parser.add_argument(
        "--source-root",
        type=Path,
        default=REPO_ROOT / "ImageGallery",
        help="Swift source root passed to every scanner",
    )
    parser.add_argument(
        "--report-dir",
        type=Path,
        help="optional directory for CI artifact reports",
    )
    args = parser.parse_args()

    source_root = args.source_root.resolve()
    python = sys.executable
    scans = [
        (
            "private-accessor",
            "gate",
            [python, str(REPO_ROOT / "private-accessor-scan.py"), "--root", str(source_root), "--check"],
        ),
        (
            "log-privacy",
            "gate",
            [python, str(REPO_ROOT / "scripts" / "log-privacy-scan.py"), "--root", str(source_root)],
        ),
        (
            "document-status",
            "gate",
            [python, str(REPO_ROOT / "scripts" / "document-status-audit.py")],
        ),
        (
            "i18n",
            "advisory",
            [python, str(REPO_ROOT / "toolbar-i18n-scan.py"), "--root", str(source_root)],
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

    gate_status = 0
    for name, classification, command in scans:
        status = run_scanner(name, classification, command, args.report_dir)
        gate_status = max(gate_status, status)

    print("\nStatic analysis gate: PASS" if gate_status == 0 else "\nStatic analysis gate: FAIL")
    return gate_status


if __name__ == "__main__":
    raise SystemExit(main())
