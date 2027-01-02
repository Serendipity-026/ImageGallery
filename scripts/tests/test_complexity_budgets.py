import json
import runpy
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
complexity = runpy.run_path(str(SCRIPTS / "check-complexity.py"))
inventory = complexity["inventory"]
check_budgets = complexity["check_budgets"]
update_problems = complexity["update_problems"]


def source(ifs: int, name: str = "probe") -> str:
    branches = "\n".join(
        f"    if value > {index} {{ count += 1 }}" for index in range(ifs)
    )
    return (
        f"func {name}(_ value: Int) -> Int {{\n"
        "    var count = 0\n"
        f"{branches}\n"
        "    return count\n"
        "}\n"
    )


class ComplexityBudgetTests(unittest.TestCase):
    def _root(self, tmp: str) -> Path:
        root = Path(tmp)
        folder = root / "ImageGallery/Core"
        folder.mkdir(parents=True)
        return root

    def test_new_candidate_requires_a_budget(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = self._root(tmp)
            (root / "ImageGallery/Core/Sample.swift").write_text(source(11), encoding="utf-8")
            current = inventory(root)
            self.assertEqual(list(current), ["Core/Sample.swift::probe"])
            self.assertEqual(current["Core/Sample.swift::probe"]["branches"], 11)
            failures = check_budgets(current, {})
            self.assertEqual(len(failures), 1)
            self.assertIn("new complexity candidate", failures[0])
            self.assertEqual(check_budgets(current, current), [])

    def test_non_candidate_functions_are_not_budgeted(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = self._root(tmp)
            (root / "ImageGallery/Core/Sample.swift").write_text(source(10), encoding="utf-8")
            self.assertEqual(inventory(root), {})

    def test_growth_fails_and_shrinking_ratchets_down(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = self._root(tmp)
            path = root / "ImageGallery/Core/Sample.swift"
            path.write_text(source(12), encoding="utf-8")
            recorded = inventory(root)
            self.assertEqual(recorded["Core/Sample.swift::probe"]["branches"], 12)

            path.write_text(source(13), encoding="utf-8")
            grown = inventory(root)
            failures = check_budgets(grown, recorded)
            self.assertEqual(len(failures), 1)
            self.assertIn("grew", failures[0])
            self.assertEqual(len(update_problems(recorded, grown)), 1)

            path.write_text(source(11), encoding="utf-8")
            shrunk = inventory(root)
            failures = check_budgets(shrunk, recorded)
            self.assertEqual(len(failures), 1)
            self.assertIn("stale complexity budget", failures[0])
            self.assertEqual(update_problems(recorded, shrunk), [])
            self.assertEqual(check_budgets(shrunk, shrunk), [])

    def test_candidate_that_drops_below_threshold_clears_its_budget(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = self._root(tmp)
            path = root / "ImageGallery/Core/Sample.swift"
            path.write_text(source(11), encoding="utf-8")
            recorded = inventory(root)
            path.write_text(source(10), encoding="utf-8")
            failures = check_budgets(inventory(root), recorded)
            self.assertEqual(len(failures), 1)
            self.assertIn("no longer a candidate", failures[0])

    def test_overloaded_methods_get_distinct_keys(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = self._root(tmp)
            text = source(11, "probe") + source(12, "probe")
            (root / "ImageGallery/Core/Sample.swift").write_text(text, encoding="utf-8")
            current = inventory(root)
            self.assertEqual(
                list(current),
                ["Core/Sample.swift::probe#1", "Core/Sample.swift::probe#2"],
            )
            self.assertEqual(current["Core/Sample.swift::probe#1"]["branches"], 11)
            self.assertEqual(current["Core/Sample.swift::probe#2"]["branches"], 12)

    def test_repository_budgets_match_the_current_tree(self) -> None:
        recorded = json.loads(
            (SCRIPTS / "complexity-budgets.json").read_text(encoding="utf-8")
        )
        current = inventory(SCRIPTS.parent)
        self.assertEqual(check_budgets(current, recorded), [])
        self.assertEqual(current, recorded)


if __name__ == "__main__":
    unittest.main()
