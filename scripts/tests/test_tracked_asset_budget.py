"""Contracts for the tracked-asset budget gate (scripts/check-tracked-asset-budget.py)."""

from __future__ import annotations

import subprocess
import sys
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "scripts" / "check-tracked-asset-budget.py"


class TrackedAssetBudgetTests(unittest.TestCase):
    def run_script(self, *arguments: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, str(SCRIPT), *arguments],
            cwd=REPO_ROOT,
            text=True,
            capture_output=True,
            check=False,
        )

    def test_repository_fits_the_default_budget(self) -> None:
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("budget", result.stdout)

    def test_over_budget_fails_closed(self) -> None:
        result = self.run_script("--budget-mb", "1")
        self.assertEqual(result.returncode, 1)
        self.assertIn("over budget", result.stderr)

    def test_invalid_budget_is_an_infrastructure_error(self) -> None:
        result = self.run_script("--budget-mb", "0")
        self.assertEqual(result.returncode, 2)


if __name__ == "__main__":
    unittest.main()
