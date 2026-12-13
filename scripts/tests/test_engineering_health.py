import os
import runpy
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
validate = runpy.run_path(str(SCRIPTS / "check_documents.py"))["validate"]
queue = runpy.run_path(str(SCRIPTS / "document-status-audit.py"))["validate_queue"]
measure = runpy.run_path(str(SCRIPTS / "engineering-health.py"))["measure"]


class EngineeringHealthTests(unittest.TestCase):
    def test_header_detects_invalid_and_duplicate_documents(self):
        source = """---
id: STANDARD-SWIFT
title: Swift
type: standard
status: active
version: 1.0
created: 2026-12-13
updated: 2026-12-13
scope: Swift
---

# Swift
"""
        seen = {}
        validate(source, "original.md", seen)
        with self.assertRaisesRegex(ValueError, "duplicate id"):
            validate(source, "copy.md", seen)
        for before, after in [
            ("scope:", "missing:"), ("status: active", "status: invalid"),
            ("updated: 2026-12-13", "updated: 1900-01-01"),
            ("created: 2026-12-13", "created: 2026-02-30"), ("# Swift", "# Other"),
            ("status: active", "status: active\nstatus: active"),
        ]:
            with self.subTest(before=before), self.assertRaises(ValueError):
                validate(source.replace(before, after), "bad.md", {})

    def test_queue_prevents_early_product_work_and_missing_rows(self):
        rows = [f"| EH-{n:03} | task | Done |" for n in range(1, 41)]
        rows.append("| NP-1906 | product | In Progress |")
        queue("\n".join(rows), "NP-1906")
        for invalid in (rows[1:], rows + [rows[0]], rows + ["| NP-1907 | next | In Progress |"],
                        [rows[0].replace("Done", "Pending"), *rows[1:]]):
            with self.assertRaises(ValueError):
                queue("\n".join(invalid), "NP-1906")

    def test_inventory_ignores_comments_strings_and_extensions_as_owners(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for layer in ("Core", "Presentation"):
                (root / "ImageGallery" / layer).mkdir(parents=True)
            (root / "ImageGallery/Presentation/Model.swift").write_text("struct Model {}\n")
            core = root / "ImageGallery/Core/Value.swift"
            core.write_text('struct Value {\n    let name = "Model" // Model\n}\n')
            self.assertNotIn("Core -> Presentation", measure(root)["edges"])
            core.write_text("private extension Model {}\n")
            self.assertEqual(measure(root)["edges"]["Core -> Presentation"], ["Model"])

    def test_failed_build_never_runs_stale_test_products(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "DerivedData/Build/Products").mkdir(parents=True)
            stub = root / "xcodebuild"
            stub.write_text('#!/bin/sh\necho "$1" >> "$IG_WORK_DIR/calls"\nexit 65\n')
            stub.chmod(0o755)
            result = subprocess.run(
                ["bash", str(SCRIPTS / "run-acceptance.sh"), "--skip-static", "--skip-release", "--keep"],
                env={**os.environ, "IG_WORK_DIR": tmp, "PATH": tmp + os.pathsep + os.environ["PATH"]},
                text=True, capture_output=True,
            )
            self.assertEqual(result.returncode, 1, result.stdout)
            self.assertEqual((root / "calls").read_text().splitlines(), ["build-for-testing"])
            self.assertEqual(result.stdout.count("build-for-testing 失败"), 2)
