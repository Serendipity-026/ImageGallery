import os
import runpy
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
validate = runpy.run_path(str(SCRIPTS / "check_documents.py"))["validate"]
audit = runpy.run_path(str(SCRIPTS / "document-status-audit.py"))
queue = audit["validate_queue"]
design_steps = audit["validate_design_steps"]
health = runpy.run_path(str(SCRIPTS / "engineering-health.py"))
measure = health["measure"]


class EngineeringHealthTests(unittest.TestCase):
    def test_design_steps_require_order_and_evidence(self):
        rows = [
            f"| DS-{group:02}.{step} | group | P0 | title | check | Pending | — |"
            for group, count in enumerate((4, 4, 4, 5, 3, 4, 5, 3, 4, 4), 1)
            for step in range(1, count + 1)
        ]
        plan = "\n".join(rows)
        self.assertEqual(design_steps(plan, "NP-1906"), "DS-01.1 (Pending)")
        for invalid in (rows[:-1], rows[::-1], rows + rows[:1]):
            with self.assertRaisesRegex(ValueError, "40 ordered"):
                design_steps("\n".join(invalid), "NP-1906")
        with self.assertRaisesRegex(ValueError, "evidence"):
            design_steps(plan.replace("Pending", "Done", 1), "NP-1906")
        with self.assertRaisesRegex(ValueError, "must wait"):
            design_steps(plan.replace("Pending", "In Progress", 2), "NP-1906")
        with self.assertRaisesRegex(ValueError, "active NP-1906"):
            design_steps(plan.replace("Pending", "In Progress", 1), "NP-1907")
        done = "Done | [report](../evidence/phase19/ds21/report.md)"
        partial = plan.replace("Pending | —", done, 1).replace("Pending", "Blocked", 1)
        self.assertEqual(design_steps(partial, "NP-1906"), "DS-01.2 (Blocked)")
        self.assertEqual(design_steps(plan.replace("Pending | —", done), "NP-1906"), "all 40 done")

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

    def test_ai_queue_preserves_one_active_task_and_order(self):
        health = [f"| EH-{n:03} | task | Done |" for n in range(1, 41)]
        ai = ["| AI-00 | probe | Done |", "| AI-01 | engines | In Progress |"]
        ai.extend(f"| AI-{n:02} | task | Pending |" for n in range(2, 13))
        queue("\n".join(health + ai), "AI-01")
        for invalid in (ai[1:], ai + [ai[-1]], ai + ["| NP-1906 | UI | In Progress |"],
                        [ai[0].replace("Done", "Pending"), *ai[1:]]):
            with self.assertRaises(ValueError):
                queue("\n".join(health + invalid), "AI-01")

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

    def test_inventory_groups_nested_extension_targets_separately(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "ImageGallery" / "Domain").mkdir(parents=True)
            (root / "ImageGallery/Domain/Copy.swift").write_text(
                "enum Copy {\n    enum Panel {}\n}\n", encoding="utf-8"
            )
            (root / "ImageGallery/Domain/Copy+Panel.swift").write_text(
                "extension Copy.Panel {\n    static let title = \"T\"\n}\n", encoding="utf-8"
            )
            types = measure(root)["types"]
            self.assertIn("Copy.Panel", types)
            self.assertEqual(types["Copy.Panel"]["parts"], 1)
            self.assertEqual(types["Copy.Panel"]["variables"], 1)
            self.assertNotIn("Panel", types)

    def test_layer_ratchet_reports_new_and_retired_dependencies(self):
        changes = health["boundary_changes"]
        known = {"Domain -> Presentation": ["FilterState"]}
        self.assertEqual(changes(known, known), ([], []))
        new = {"Domain -> Presentation": ["SelectionState"], "UI -> Presentation": ["Model"]}
        self.assertEqual(changes(new, known), (
            [("Domain -> Presentation", "SelectionState"), ("UI -> Presentation", "Model")],
            [("Domain -> Presentation", "FilterState")],
        ))
        with self.assertRaises(ValueError):
            changes({}, {"Core -> Presentation": ["Model"]})

    def test_layer_exception_metadata_requires_owner_reason_and_deadline(self):
        check = health["check_exception_metadata"]
        import datetime
        today = datetime.date(2026, 12, 31)
        allowed = {"Domain -> Services": ["LibraryBackupActivity"]}
        good = {"Domain -> Services": {
            "owner": "file-safety", "reason": "rotation joins the backup window", "reviewBy": "2027-06-30",
        }}
        self.assertEqual(check(allowed, good, today), [])
        self.assertEqual(check(allowed, {}, today), ["missing exception metadata: Domain -> Services"])
        self.assertEqual(check(allowed, {**good, "Core -> UI": good["Domain -> Services"]}, today),
                         ["stale exception metadata: Core -> UI"])
        missing_owner = {"Domain -> Services": {**good["Domain -> Services"], "owner": " "}}
        self.assertEqual(check(allowed, missing_owner, today),
                         ["exception metadata missing owner: Domain -> Services"])
        overdue = {"Domain -> Services": {**good["Domain -> Services"], "reviewBy": "2026-01-01"}}
        self.assertEqual(check(allowed, overdue, today),
                         ["exception review overdue (2026-01-01): Domain -> Services"])
        invalid = {"Domain -> Services": {**good["Domain -> Services"], "reviewBy": "soon"}}
        self.assertEqual(check(allowed, invalid, today),
                         ["exception metadata has invalid reviewBy: Domain -> Services"])

    def test_health_delta_distinguishes_line_shifts_from_new_or_removed_blocks(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            app = root / "ImageGallery/Core"
            app.mkdir(parents=True)
            block = "".join(f"    let longVariableForTestNumber{i} = {i}\n" for i in range(9))
            a = app / "A.swift"
            a.write_text(block)
            before = measure(root)
            b = app / "B.swift"
            b.write_text(block + "func large() {\n" + "    if enabled {}\n" * 12 + "}\n")
            after = measure(root)
            delta = health["compare"](before, after)
            self.assertTrue(delta["added"]["duplicate_windows"])
            self.assertEqual(delta["added"]["functions"][0][:2], ("Core/B.swift", "large"))
            self.assertEqual(health["compare"](after, before)["removed"], delta["added"])
            b.write_text("// shift\n" + b.read_text())
            self.assertFalse(any(health["compare"](after, measure(root))["added"].values()))
            with self.assertRaises(ValueError):
                health["compare"](measure(root / "absent"), after)

    def test_sidebar_menu_strings_have_all_three_translations(self):
        import json
        catalog = json.loads((SCRIPTS.parent / "ImageGallery/Localizable.xcstrings").read_text())
        for key in ("albumFolderTopLevel", "albumMoveToParent", "albumCreateChild"):
            translations = catalog["strings"][key]["localizations"]
            for language in ("zh-Hans", "zh-Hant", "en"):
                self.assertTrue(translations[language]["stringUnit"]["value"].strip())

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
