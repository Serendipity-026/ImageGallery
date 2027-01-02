import json
import re
import unittest
from collections import Counter
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
LEDGER = REPO_ROOT / "docs" / "quality" / "skipped-tests.md"
PBXPROJ = REPO_ROOT / "ImageGallery.xcodeproj" / "project.pbxproj"
WORKFLOW = REPO_ROOT / ".github" / "workflows" / "test.yml"
TEST_PLAN = REPO_ROOT / "ImageGallery.xctestplan"
SKIP_PATTERN = re.compile(r"XCTSkipUnless\(|XCTSkipIf\(|XCTSkip\(|@Test\(\.disabled\(")


def skip_sites(root: Path) -> Counter:
    sites = Counter()
    for folder in ("ImageGalleryTests", "ImageGalleryUITests"):
        for path in sorted((root / folder).rglob("*.swift")):
            for line in path.read_text(encoding="utf-8").splitlines():
                if line.lstrip().startswith("//"):
                    continue
                if SKIP_PATTERN.search(line):
                    sites[str(path.relative_to(root))] += 1
    return sites


def ledger_sites(path: Path) -> Counter:
    sites = Counter()
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line.startswith("| ImageGallery"):
            continue
        cell = line.split("|")[1].strip().strip("`")
        sites[cell] += 1
    return sites


class TestingConfigurationContractTests(unittest.TestCase):
    def test_every_skip_site_is_registered_in_the_ledger(self) -> None:
        self.assertEqual(skip_sites(REPO_ROOT), ledger_sites(LEDGER))

    def test_warnings_are_errors_for_app_and_test_targets(self) -> None:
        text = PBXPROJ.read_text(encoding="utf-8")
        blocks = re.findall(
            r"/\* (?:Debug|Release) \*/ = \{\n\t\t\tisa = XCBuildConfiguration;\n"
            r"\t\t\tbuildSettings = \{(.*?)\n\t\t\t\};\n\t\t\tname = (?:Debug|Release);",
            text,
            re.S,
        )
        for bundle_id in (
            "com.iridescent.ImageGallery",
            "com.iridescent.ImageGalleryTests",
            "com.iridescent.ImageGalleryUITests",
        ):
            matching = [
                body for body in blocks
                if f"PRODUCT_BUNDLE_IDENTIFIER = {bundle_id};" in body
            ]
            self.assertEqual(len(matching), 2, bundle_id)
            for body in matching:
                self.assertIn(
                    "SWIFT_TREAT_WARNINGS_AS_ERRORS = YES;",
                    body,
                    f"{bundle_id} must fail local builds on Swift warnings",
                )

    def test_test_plan_runs_both_suites_in_chinese_and_english(self) -> None:
        plan = json.loads(TEST_PLAN.read_text(encoding="utf-8"))
        configurations = plan["configurations"]
        self.assertEqual({config["options"]["language"] for config in configurations}, {"zh-Hans", "en"})
        self.assertEqual(len({config["id"] for config in configurations}), len(configurations))
        self.assertEqual(len({config["name"] for config in configurations}), len(configurations))
        for configuration in configurations:
            options = configuration["options"]
            self.assertEqual(
                options["region"],
                {"zh-Hans": "CN", "en": "US"}[options["language"]],
            )
            entries = {entry["key"]: entry for entry in options["environmentVariableEntries"]}
            baseline = entries["IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES"]
            self.assertFalse(baseline["isEnabled"], "performance baselines stay opt-in in every language")
            if options["language"] == "en":
                self.assertTrue(entries["IG_TEST_LANGUAGE"]["isEnabled"])
                self.assertEqual(entries["IG_TEST_LANGUAGE"]["value"], "en")
            elif "IG_TEST_LANGUAGE" in entries:
                self.assertEqual(entries["IG_TEST_LANGUAGE"]["value"], "zh-Hans")

    def test_ci_collects_and_archives_the_coverage_baseline(self) -> None:
        workflow = WORKFLOW.read_text(encoding="utf-8")
        self.assertIn("-enableCodeCoverage YES", workflow)
        self.assertIn("xcrun xccov view --report --json", workflow)
        self.assertIn("python3 scripts/coverage-summary.py", workflow)
        self.assertIn("--baseline scripts/coverage-baseline.json", workflow)
        self.assertIn("name: coverage-${{ github.run_id }}", workflow)
        self.assertIn("GITHUB_STEP_SUMMARY", workflow)

    def test_ci_static_analysis_timeout_keeps_headroom(self) -> None:
        workflow = WORKFLOW.read_text(encoding="utf-8")
        match = re.search(r"static-analysis:.*?timeout-minutes:\s*(\d+)", workflow, re.S)
        self.assertIsNotNone(match, "Static Analysis job needs an explicit timeout")
        self.assertGreaterEqual(int(match.group(1)), 5)


if __name__ == "__main__":
    unittest.main()
