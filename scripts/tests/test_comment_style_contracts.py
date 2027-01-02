from __future__ import annotations

import json
import runpy
import tempfile
import unittest
from pathlib import Path


SCRIPTS = Path(__file__).resolve().parents[1]
CHECKER = runpy.run_path(str(SCRIPTS / "check-comment-style.py"))

VALID_FILE = """//
//  Probe.swift
//  ImageGallery
//
//  Probe description.
//

// Sync discipline: immutable value; no shared state.
struct Probe: @unchecked Sendable {
    let value: Int
}
"""


class CommentStyleContractTests(unittest.TestCase):
    def _baseline(self, root: Path, entries: list[str] | None = None) -> Path:
        baseline = root / "baseline.json"
        baseline.write_text(
            json.dumps({"legacyFiles": entries or []}), encoding="utf-8"
        )
        return baseline

    def test_new_file_with_header_and_english_comments_passes(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "ImageGallery/Domain/Probe.swift"
            source.parent.mkdir(parents=True)
            source.write_text(VALID_FILE, encoding="utf-8")
            baseline = self._baseline(root)
            self.assertEqual(CHECKER["check_tree"](root, baseline), [])

    def test_new_file_without_header_or_with_chinese_comment_fails(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "ImageGallery/Domain/Probe.swift"
            source.parent.mkdir(parents=True)
            source.write_text(
                "struct Probe {\n    // 中文注释\n    let value = 1\n}\n",
                encoding="utf-8",
            )
            baseline = self._baseline(root)
            errors = CHECKER["check_tree"](root, baseline)
            self.assertEqual(len(errors), 2)
            self.assertTrue(any("missing standard file header" in e for e in errors))
            self.assertTrue(any("non-English text" in e for e in errors))

    def test_legacy_baseline_keeps_old_files_exempt(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "ImageGallery/Domain/Legacy.swift"
            source.parent.mkdir(parents=True)
            source.write_text(
                "struct Legacy {\n    // 历史中文注释\n    let value = 1\n}\n",
                encoding="utf-8",
            )
            baseline = self._baseline(root, ["ImageGallery/Domain/Legacy.swift"])
            self.assertEqual(CHECKER["check_tree"](root, baseline), [])

    def test_unchecked_sendable_requires_sync_discipline_comment(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "ImageGallery/Domain/Box.swift"
            source.parent.mkdir(parents=True)
            source.write_text(
                "//\n//  Box.swift\n//  ImageGallery\n//\n//  Box.\n//\n\n"
                "final class Box: @unchecked Sendable {\n    var value = 0\n}\n",
                encoding="utf-8",
            )
            baseline = self._baseline(root, ["ImageGallery/Domain/Box.swift"])
            errors = CHECKER["check_tree"](root, baseline)
            self.assertEqual(len(errors), 1)
            self.assertIn("Sync discipline:", errors[0])

            source.write_text(
                "//\n//  Box.swift\n//  ImageGallery\n//\n//  Box.\n//\n\n"
                "// Sync discipline: guarded by one OSAllocatedUnfairLock.\n"
                "final class Box: @unchecked Sendable {\n    var value = 0\n}\n",
                encoding="utf-8",
            )
            self.assertEqual(CHECKER["check_tree"](root, baseline), [])

    def test_repository_matches_its_baseline(self) -> None:
        errors = CHECKER["check_tree"](
            SCRIPTS.parent, SCRIPTS / "comment-style-baseline.json"
        )
        self.assertEqual(errors, [])

    def test_baseline_only_lists_files_that_still_need_paydown(self) -> None:
        root = SCRIPTS.parent
        legacy = CHECKER["load_baseline"](SCRIPTS / "comment-style-baseline.json")
        repaid: list[str] = []
        for relative in sorted(legacy):
            path = root / relative
            if not path.is_file():
                repaid.append(f"{relative} (missing)")
                continue
            source = path.read_text(encoding="utf-8")
            missing_header = not CHECKER["has_standard_header"](path, source)
            cjk = any(
                CHECKER["CJK_PATTERN"].search(comment)
                for comment in CHECKER["comment_texts"](source)
            )
            if not missing_header and not cjk:
                repaid.append(relative)
        self.assertEqual(
            repaid,
            [],
            "files that are already compliant must be removed from comment-style-baseline.json",
        )

    def test_stats_report_baseline_and_cjk_backlog(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "ImageGallery/Domain/Compliant.swift"
            source.parent.mkdir(parents=True)
            source.write_text(VALID_FILE.replace("Probe.swift", "Compliant.swift"), encoding="utf-8")
            legacy = root / "ImageGallery/Domain/Legacy.swift"
            legacy.write_text("struct Legacy {\n    // 中文注释\n    let value = 1\n}\n", encoding="utf-8")
            baseline = self._baseline(root, ["ImageGallery/Domain/Legacy.swift"])
            stats = CHECKER["baseline_stats"](root, baseline)
            self.assertEqual(
                stats,
                {
                    "productionFiles": 2,
                    "legacyBaseline": 1,
                    "filesWithCJKComments": 1,
                    "filesMissingHeader": 1,
                    "legacyFilesWithCJKComments": 1,
                    "legacyFilesMissingHeader": 1,
                },
            )

    def test_swift_format_config_is_read_only_and_matches_repo_style(self) -> None:
        config = json.loads((SCRIPTS.parent / ".swift-format").read_text(encoding="utf-8"))
        self.assertEqual(config["indentation"], {"spaces": 4})
        self.assertEqual(config["lineLength"], 120)
        script = (SCRIPTS / "lint-swift-format.sh").read_text(encoding="utf-8")
        self.assertIn("swift-format lint --strict", script)
        self.assertNotIn("swift-format format", script)
        self.assertIn("--changed-since", script)
        self.assertIn("--head-commit", script)
        # Shallow CI checkouts have no merge base: compare the two trees
        # directly and refuse to pass silently when the diff itself fails.
        self.assertNotIn("${REF}...HEAD", script)
        self.assertIn('--diff-filter=ACMR "$REF" HEAD', script)
        self.assertIn("git rev-parse --verify --quiet HEAD^", script)
        workflow = (SCRIPTS.parent / ".github/workflows/test.yml").read_text(encoding="utf-8")
        self.assertIn("Lint changed Swift files", workflow)
        self.assertIn("scripts/lint-swift-format.sh --changed-since", workflow)
        self.assertIn("scripts/lint-swift-format.sh --head-commit", workflow)
        self.assertIn('EVENT_NAME" = "workflow_dispatch"', workflow)


if __name__ == "__main__":
    unittest.main()
