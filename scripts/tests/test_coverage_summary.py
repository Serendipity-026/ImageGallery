import json
import runpy
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
coverage = runpy.run_path(str(SCRIPTS / "coverage-summary.py"))
summarize = coverage["summarize"]
render = coverage["render"]
relative_source_path = coverage["relative_source_path"]


def sample_report() -> dict:
    return {
        "coveredLines": 30,
        "executableLines": 100,
        "targets": [
            {
                "name": "ImageGallery.app",
                "coveredLines": 30,
                "executableLines": 100,
                "files": [
                    {
                        "path": "/work/ImageGallery/ImageGallery/Services/FileOperations/PhotoStorage.swift",
                        "name": "PhotoStorage.swift",
                        "coveredLines": 8,
                        "executableLines": 10,
                    },
                    {
                        "path": "/work/ImageGallery/Services/Library/Backup/LibraryBackupService.swift",
                        "name": "LibraryBackupService.swift",
                        "coveredLines": 4,
                        "executableLines": 20,
                    },
                    {
                        "path": "/work/ImageGallery/Presentation/App.swift",
                        "name": "App.swift",
                        "coveredLines": 1,
                        "executableLines": 2,
                    },
                ],
            },
            {
                "name": "ImageGalleryTests.xctest",
                "coveredLines": 50,
                "executableLines": 50,
                "files": [
                    {
                        "path": "/work/ImageGallery/ImageGalleryTests/Foo.swift",
                        "name": "Foo.swift",
                        "coveredLines": 50,
                        "executableLines": 50,
                    }
                ],
            },
        ],
    }


class CoverageSummaryTests(unittest.TestCase):
    def test_normalizes_source_paths_and_rejects_test_paths(self) -> None:
        self.assertEqual(
            relative_source_path("/runner/ImageGallery/ImageGallery/Services/RecycleBin/RecycleBinService.swift"),
            "Services/RecycleBin/RecycleBinService.swift",
        )
        self.assertEqual(
            relative_source_path("/runner/ImageGallery/Presentation/App.swift"),
            "Presentation/App.swift",
        )
        self.assertIsNone(relative_source_path("/runner/ImageGalleryTests/Foo.swift"))

    def test_aggregates_overall_targets_layers_and_key_areas(self) -> None:
        summary = summarize(sample_report())
        self.assertEqual(summary["overall"], (30, 100))
        self.assertEqual(summary["targets"][0][0], "ImageGallery.app")
        self.assertEqual(summary["targets"][1][1:], (50, 50))
        layers = {layer: (covered, executable) for layer, covered, executable in summary["layers"]}
        self.assertEqual(layers["Services"], (12, 30))
        self.assertEqual(layers["Presentation"], (1, 2))
        areas = {area: (covered, executable, count) for area, covered, executable, count in summary["areas"]}
        self.assertEqual(areas["PhotoStorage"], (8, 10, 1))
        self.assertEqual(areas["Backup"], (4, 20, 1))
        self.assertEqual(areas["Restore"], (0, 0, 0))

    def test_falls_back_to_target_totals_when_top_level_is_absent(self) -> None:
        report = sample_report()
        report.pop("coveredLines")
        report.pop("executableLines")
        summary = summarize(report)
        self.assertEqual(summary["overall"], (80, 150))

    def test_markdown_reports_baseline_and_key_transactions(self) -> None:
        markdown = render(summarize(sample_report()))
        self.assertIn("Coverage baseline", markdown)
        self.assertIn("30.00% (30 / 100)", markdown)
        self.assertIn("| Services | 40.00% (12 / 30) |", markdown)
        self.assertIn("| PhotoStorage | 80.00% (8 / 10) | 1 |", markdown)
        self.assertIn("| Restore | n/a | 0 |", markdown)

    def test_cli_writes_output_and_reports_unreadable_json(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            report = Path(tmp) / "coverage.json"
            output = Path(tmp) / "summary.md"
            report.write_text(json.dumps(sample_report()), encoding="utf-8")
            subprocess.run(
                [sys.executable, str(SCRIPTS / "coverage-summary.py"), str(report), "--output", str(output)],
                check=True,
            )
            self.assertIn("Coverage baseline", output.read_text(encoding="utf-8"))
            broken = Path(tmp) / "broken.json"
            broken.write_text("{not json", encoding="utf-8")
            result = subprocess.run(
                [sys.executable, str(SCRIPTS / "coverage-summary.py"), str(broken)],
                capture_output=True,
                text=True,
            )
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("cannot read coverage report", result.stderr)


if __name__ == "__main__":
    unittest.main()
