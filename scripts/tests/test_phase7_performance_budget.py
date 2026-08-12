import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
CHECKER = ROOT / "scripts" / "check-phase7-performance-budget.py"


class Phase7PerformanceBudgetTests(unittest.TestCase):
    def setUp(self):
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary_directory.name)
        self.budget = self.root / "budget.json"
        metrics = {
            "photoIdentitySnapshotTotal": 10,
            "gridDataMapBuildTotal": 10,
            "visiblePhotoDerivationMaximum": 10,
            "externalFileAvailabilityFetchTotal": 10,
            "externalFileAvailabilityScanTotal": 10,
            "gridSnapshotApplyMaximum": 10,
        }
        self.budget.write_text(
            json.dumps(
                {
                    "minimumSampleCount": 3,
                    "relativeTolerance": 1.3,
                    "datasets": {
                        "10000": {
                            "referenceMediansMilliseconds": metrics,
                            "absoluteBudgetsMilliseconds": {
                                key: 20 for key in metrics
                            },
                        }
                    },
                }
            ),
            encoding="utf-8",
        )

    def tearDown(self):
        self.temporary_directory.cleanup()

    def write_sample(self, name: str, milliseconds: float) -> Path:
        path = self.root / name
        interval = {
            "totalNanoseconds": int(milliseconds * 1_000_000),
            "maximumNanoseconds": int(milliseconds * 1_000_000),
        }
        path.write_text(
            json.dumps(
                {
                    "intervals": {
                        "PhotoIdentitySnapshotBuild": interval,
                        "GridDataMapBuild": interval,
                        "VisiblePhotoDerivation": interval,
                        "ExternalFileAvailabilityFetch": interval,
                        "ExternalFileAvailabilityScan": interval,
                        "GridSnapshotApply": interval,
                    }
                }
            ),
            encoding="utf-8",
        )
        return path

    def run_checker(self, samples: list[Path], check: bool = False):
        command = [
            sys.executable,
            str(CHECKER),
            str(self.budget),
            "--photo-count",
            "10000",
            "--metrics",
            *(str(sample) for sample in samples),
        ]
        if check:
            command.append("--check")
        return subprocess.run(command, check=False, capture_output=True, text=True)

    def test_three_samples_use_median_and_pass(self):
        samples = [
            self.write_sample("one.json", 9),
            self.write_sample("two.json", 10),
            self.write_sample("three.json", 11),
        ]
        result = self.run_checker(samples, check=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertTrue(json.loads(result.stdout)["passed"])

    def test_advisory_reports_regression_without_failing_process(self):
        samples = [
            self.write_sample("one.json", 15),
            self.write_sample("two.json", 16),
            self.write_sample("three.json", 17),
        ]
        advisory = self.run_checker(samples)
        self.assertEqual(advisory.returncode, 0)
        self.assertFalse(json.loads(advisory.stdout)["passed"])
        enforced = self.run_checker(samples, check=True)
        self.assertEqual(enforced.returncode, 1)

    def test_check_requires_minimum_sample_count(self):
        samples = [self.write_sample("one.json", 10)]
        result = self.run_checker(samples, check=True)
        self.assertEqual(result.returncode, 1)
        self.assertIn("requires at least 3 samples", result.stdout)


if __name__ == "__main__":
    unittest.main()
