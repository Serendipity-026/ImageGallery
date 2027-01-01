import json
import runpy
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
layout = runpy.run_path(str(SCRIPTS / "check-project-layout.py"))
inspect = layout["inspect"]
measure_sizes = layout["measure_sizes"]
check_budgets = layout["check_budgets"]


class ProjectLayoutTests(unittest.TestCase):
    def _root(self, tmp: str) -> Path:
        root = Path(tmp)
        (root / "ImageGallery/Scenes/MainWindow/Workspace").mkdir(parents=True)
        (root / "ImageGalleryUITests/Resources/test-fixtures").mkdir(parents=True)
        return root

    def test_size_is_advisory_but_retired_paths_and_flat_tests_fail(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = self._root(tmp)
            workspace = root / "ImageGallery/Scenes/MainWindow/Workspace"
            tests = root / "ImageGalleryUITests"
            for index in range(16):
                (workspace / f"View{index}.swift").touch()
            (workspace / "View0.swift").write_text("// line\n" * 401)
            errors, notes = inspect(root)
            self.assertEqual(errors, [])
            self.assertEqual(len(notes), 2)
            workspace.rename(workspace.with_name("PhotosStyle"))
            (tests / "Example.swift").touch()
            errors, _ = inspect(root)
            self.assertEqual(len(errors), 3)

    def test_file_budget_ratchets_down_and_rejects_growth(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = self._root(tmp)
            workspace = root / "ImageGallery/Scenes/MainWindow/Workspace"
            large = workspace / "Large.swift"
            large.write_text("// line\n" * 401)
            self.assertEqual(measure_sizes(root)["files"], {
                "ImageGallery/Scenes/MainWindow/Workspace/Large.swift": 401,
            })
            failures = check_budgets(root, {"files": {}, "directories": {}})
            self.assertEqual(len(failures), 1)
            self.assertIn("new over-budget file", failures[0])

            budgets = {"files": {"ImageGallery/Scenes/MainWindow/Workspace/Large.swift": 401}, "directories": {}}
            self.assertEqual(check_budgets(root, budgets), [])

            large.write_text("// line\n" * 405)
            failures = check_budgets(root, budgets)
            self.assertEqual(len(failures), 1)
            self.assertIn("grew from 401 to 405", failures[0])

            large.write_text("// line\n" * 399)
            failures = check_budgets(root, budgets)
            self.assertEqual(len(failures), 1)
            self.assertIn("stale budget", failures[0])
            self.assertEqual(check_budgets(root, {"files": {}, "directories": {}}), [])

    def test_directory_budget_caps_fragment_count(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = self._root(tmp)
            workspace = root / "ImageGallery/Scenes/MainWindow/Workspace"
            for index in range(16):
                (workspace / f"View{index}.swift").touch()
            key = "ImageGallery/Scenes/MainWindow/Workspace"
            self.assertEqual(measure_sizes(root)["directories"], {key: 16})
            self.assertEqual(len(check_budgets(root, {})), 1)
            budgets = {"files": {}, "directories": {key: 16}}
            self.assertEqual(check_budgets(root, budgets), [])
            (workspace / "View16.swift").touch()
            failures = check_budgets(root, budgets)
            self.assertEqual(len(failures), 1)
            self.assertIn("grew from 16 to 17", failures[0])

    def _write_type(self, folder: Path, name: str, fragment_lines: int) -> None:
        (folder / f"{name}.swift").write_text(f"struct {name} {{\n}}\n", encoding="utf-8")
        for index in range(3):
            body = "    var value = 0\n" * fragment_lines
            (folder / f"{name}+Part{index}.swift").write_text(
                f"extension {name} {{\n{body}}}\n", encoding="utf-8"
            )

    def test_type_budget_ratchets_down_and_ignores_extension_only_targets(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = self._root(tmp)
            folder = root / "ImageGallery/Scenes/MainWindow/Workspace"
            self._write_type(folder, "Model", 100)
            # 800-line threshold: fragments totalling ~600 lines are not over budget.
            self.assertEqual(measure_sizes(root)["types"], {})
            self._write_type(folder, "Model", 270)
            recorded = measure_sizes(root)["types"]
            self.assertEqual(set(recorded), {"Model"})
            self.assertEqual(recorded["Model"], 818)
            budgets = {"files": {}, "directories": {}, "types": recorded}
            self.assertEqual(check_budgets(root, budgets), [])
            # Extending an external type (for example `extension View`) is a
            # helper surface, not project-owned state, so it has no budget.
            helper = folder / "Helpers.swift"
            helper.write_text("extension View {\n" + "    func helper() {}\n" * 300 + "}\n", encoding="utf-8")
            self.assertEqual(measure_sizes(root)["types"], recorded)
            # Growing the type trips the gate.
            self._write_type(folder, "Model", 280)
            failures = check_budgets(root, budgets)
            self.assertEqual(len(failures), 1)
            self.assertIn("type Model grew from 818", failures[0])
            # Shrinking it requires ratcheting the budget down.
            self._write_type(folder, "Model", 268)
            smaller = measure_sizes(root)["types"]["Model"]
            failures = check_budgets(root, budgets)
            self.assertEqual(len(failures), 1)
            self.assertIn("stale budget for type Model", failures[0])
            self.assertEqual(check_budgets(root, {"files": {}, "directories": {}, "types": {"Model": smaller}}), [])

    def test_type_budget_rejects_a_new_oversized_type(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = self._root(tmp)
            folder = root / "ImageGallery/Scenes/MainWindow/Workspace"
            self._write_type(folder, "Model", 280)
            failures = check_budgets(root, {"files": {}, "directories": {}, "types": {}})
            self.assertEqual(len(failures), 1)
            self.assertIn("new over-budget type Model", failures[0])
            self.assertIn("800 lines across fragments", failures[0])

    def test_repository_budgets_match_the_current_tree(self):
        recorded = json.loads((SCRIPTS / "size-budgets.json").read_text(encoding="utf-8"))
        self.assertEqual(check_budgets(SCRIPTS.parent, recorded), [])
        self.assertEqual(measure_sizes(SCRIPTS.parent), recorded)


if __name__ == "__main__":
    unittest.main()
