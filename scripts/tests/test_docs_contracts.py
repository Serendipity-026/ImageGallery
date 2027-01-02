"""Contracts that keep the published documentation true.

Documentation rots in two ways that no reviewer catches by reading a diff: a
link keeps its text while its target is renamed, and a path or account detail
from one machine ends up in a file the whole world can read. Both are checked
here so they fail the build instead of shipping.
"""

from __future__ import annotations

import re
import runpy
import tempfile
import subprocess
import sys
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
LINK_CHECKER = REPO_ROOT / "scripts" / "check-docs-links.py"

# 面向使用者的六篇文档：缺一篇、改名、或从索引里消失都会让入口失效
REQUIRED_DOCUMENTS = [
    "README.md",
    "CONTRIBUTING.md",
    "CHANGELOG.md",
    "LICENSE",
    "docs/README.md",
    "docs/install.md",
    "docs/features.md",
    "docs/usage.md",
    "docs/configuration.md",
    "docs/faq.md",
]

# 本机路径、开发者团队标识、真实姓名。文档是公开的，这些都不该出现。
SENSITIVE_PATTERNS = [
    re.compile(r"/Users/[A-Za-z0-9._-]+/"),
    re.compile(r"/home/[A-Za-z0-9._-]+/"),
    re.compile(r"\b[A-Z0-9]{10}\b(?=\s*(?:\)|$))"),  # Apple Team ID
]

def all_documents() -> list[Path]:
    try:
        output = subprocess.run(
            ["git", "ls-files", "-co", "--exclude-standard", "-z", "*.md", "LICENSE"],
            cwd=REPO_ROOT,
            capture_output=True,
            text=True,
            check=True,
        ).stdout
        paths = [REPO_ROOT / line for line in output.split("\0") if line.strip()]
    except (subprocess.CalledProcessError, FileNotFoundError):
        paths = list(REPO_ROOT.rglob("*.md"))

    return [
        path
        for path in paths
        if path.is_file() and "build" not in path.relative_to(REPO_ROOT).parts
    ]


class DocumentationEntryPointTests(unittest.TestCase):
    def test_every_document_the_index_promises_exists(self) -> None:
        for relative in REQUIRED_DOCUMENTS:
            with self.subTest(document=relative):
                self.assertTrue(
                    (REPO_ROOT / relative).is_file(),
                    f"missing {relative}; the doc index points at it",
                )

    def test_the_index_lists_each_reader_facing_document(self) -> None:
        index = (REPO_ROOT / "docs" / "README.md").read_text(encoding="utf-8")
        for name in ("install.md", "features.md", "usage.md", "configuration.md", "faq.md"):
            with self.subTest(document=name):
                self.assertIn(name, index, f"docs/README.md does not link {name}")


class DocumentationLinkTests(unittest.TestCase):
    def test_new_documents_and_archive_targets_are_checked(self) -> None:
        checker = runpy.run_path(str(LINK_CHECKER))["check"]
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            subprocess.run(["git", "init", "-q"], cwd=root, check=True)
            checker.__globals__["ROOT"] = root
            folder = root / "docs" / "design"
            folder.mkdir(parents=True)
            (root / ".gitignore").write_text("ignored.png\n")
            (folder / "ignored.png").touch()
            (folder / "参考.md").write_text('<a id="finding-1"></a>\n')
            (folder / "新文件.md").write_text(
                "[anchor](参考.md#finding-1) [line](参考.md#L1)\n"
                "[bad](参考.md#L2) ![missing](missing.png) ![ignored](ignored.png)\n"
                "~~~sh\n[example](example.png)\n~~~\n"
            )
            count, problems = checker()
            self.assertEqual(count, 5)
            self.assertEqual(len(problems), 3)
            for target in ["#L2", "missing.png", "ignored.png"]:
                self.assertTrue(any(target in problem for problem in problems))

    def test_every_relative_link_resolves(self) -> None:
        self.assertTrue(LINK_CHECKER.is_file(), "missing scripts/check-docs-links.py")
        result = subprocess.run(
            [sys.executable, str(LINK_CHECKER), "--quiet"],
            capture_output=True,
            text=True,
            timeout=120,
        )
        self.assertEqual(
            result.returncode,
            0,
            msg=f"broken documentation links:\n{result.stdout}\n{result.stderr}",
        )


class EvidenceBatchSummaryTests(unittest.TestCase):
    def test_every_evidence_batch_has_a_summary_readme(self) -> None:
        evidence = REPO_ROOT / "docs" / "evidence"
        missing = [
            str(directory.relative_to(REPO_ROOT))
            for directory in sorted(evidence.iterdir())
            if directory.is_dir() and not (directory / "README.md").is_file()
        ]
        self.assertEqual(missing, [], "evidence batches need a README summary")


class DocumentationPrivacyTests(unittest.TestCase):
    def test_maintained_documents_carry_no_local_paths_or_account_ids(self) -> None:
        # 一个本机路径在 issue 里出现无所谓，出现在仓库首页就是长期泄露
        findings: list[str] = []
        for path in all_documents():
            text = path.read_text(encoding="utf-8", errors="ignore")
            for pattern in SENSITIVE_PATTERNS:
                for match in pattern.finditer(text):
                    findings.append(f"{path.relative_to(REPO_ROOT)}: {match.group(0)}")

        self.assertEqual(findings, [], "sensitive data in published docs:\n" + "\n".join(findings))


class ToolchainAndSchemaFactTests(unittest.TestCase):
    """Keep the three most drift-prone facts sourced from code, not prose."""

    def test_docs_state_the_current_schema_version(self) -> None:
        schema = (REPO_ROOT / "ImageGallery/Data/Persistence/ImageGallerySchema.swift").read_text(
            encoding="utf-8"
        )
        declared = re.search(r"enum ImageGallerySchemaV(\d+): VersionedSchema", schema)
        self.assertIsNotNone(declared, "cannot locate the current VersionedSchema")
        version = int(declared.group(1))
        expected_markers = {
            "ARCHITECTURE.md": r"当前只发布一个版本：V(\d+)",
            "CONTRIBUTING.md": r"Only the current version \(`ImageGalleryCurrentSchema`, V(\d+)\)",
            "docs/architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md": r"`ImageGallerySchemaV(\d+)`",
            "docs/architecture/MULTIMEDIA-LIBRARY-PLAN.md": r"当前为 V(\d+)",
        }
        for relative, pattern in expected_markers.items():
            with self.subTest(document=relative):
                text = (REPO_ROOT / relative).read_text(encoding="utf-8")
                match = re.search(pattern, text)
                self.assertIsNotNone(match, f"{relative} no longer states the current schema version")
                self.assertEqual(int(match.group(1)), version, f"{relative} names a stale schema version")

    def test_test_targets_check_complete_concurrency(self) -> None:
        project = (REPO_ROOT / "ImageGallery.xcodeproj/project.pbxproj").read_text(encoding="utf-8")
        configurations = re.findall(
            r"isa = XCBuildConfiguration;\n\t\t\tbuildSettings = \{(.*?)\n\t\t\t\};\n\t\t\tname = (Debug|Release);",
            project,
            re.S,
        )
        for target in ("ImageGalleryTests", "ImageGalleryUITests"):
            bodies = [
                body for body, _ in configurations
                if f"PRODUCT_BUNDLE_IDENTIFIER = com.iridescent.{target};" in body
            ]
            self.assertEqual(len(bodies), 2, f"expected Debug and Release for {target}")
            for body in bodies:
                self.assertIn("SWIFT_STRICT_CONCURRENCY = complete;", body)
                self.assertIn("SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor;", body)

    def test_every_swift_target_uses_language_mode_6(self) -> None:
        project = (REPO_ROOT / "ImageGallery.xcodeproj/project.pbxproj").read_text(encoding="utf-8")
        # Five Swift targets (app, Safari extension, Tests, UITests, NativeHost)
        # each carry Debug and Release configurations.
        self.assertEqual(project.count("SWIFT_VERSION = 6.0;"), 10)
        self.assertNotIn("SWIFT_VERSION = 5.", project)
        self.assertEqual(project.count("SWIFT_STRICT_CONCURRENCY = complete;"), 10)
        self.assertNotIn("SWIFT_STRICT_CONCURRENCY = minimal;", project)

    def test_docs_state_the_xcode_version_the_project_requires(self) -> None:
        project = (REPO_ROOT / "ImageGallery.xcodeproj/project.pbxproj").read_text(encoding="utf-8")
        object_version = re.search(r"objectVersion = (\d+);", project)
        self.assertIsNotNone(object_version)
        # objectVersion 77 was introduced with Xcode 26; older toolchains refuse
        # to open the project, so the published requirement must match.
        self.assertEqual(object_version.group(1), "77")
        readme = (REPO_ROOT / "README.md").read_text(encoding="utf-8")
        self.assertIn("Xcode 26", readme)
        self.assertNotIn("Xcode 16.4 或更高", readme)
        workflow = (REPO_ROOT / ".github/workflows/test.yml").read_text(encoding="utf-8")
        self.assertIn("Xcode 26", workflow)


if __name__ == "__main__":
    unittest.main()
