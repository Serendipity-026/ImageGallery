from __future__ import annotations

import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[2]


def load_bug_scan():
    spec = importlib.util.spec_from_file_location("bug_scan", REPO_ROOT / "bug-scan.py")
    assert spec and spec.loader
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


BUG_SCAN = load_bug_scan()


def scan_source(source: str) -> list[dict[str, object]]:
    with tempfile.TemporaryDirectory() as temporary:
        path = Path(temporary) / "Probe.swift"
        path.write_text(source, encoding="utf-8")
        findings = BUG_SCAN.scan_file(path, BUG_SCAN.PATTERNS)
    return [
        {"line": finding.line, "pattern": finding.pattern_id, "severity": finding.severity}
        for finding in findings
    ]


class BugScanContextTests(unittest.TestCase):
    def test_bare_try_bang_is_a_high_finding(self) -> None:
        findings = scan_source("let value = try! makeValue()\n")
        self.assertEqual(findings, [{"line": 1, "pattern": "force_try_runtime", "severity": "HIGH"}])

    def test_preview_body_exempts_try_bang(self) -> None:
        source = (
            "#Preview {\n"
            "    let container = try! ModelContainer(for: Photo.self)\n"
            "    ContentView(container: container)\n"
            "}\n"
            "let outside = try! makeValue()\n"
        )
        findings = scan_source(source)
        self.assertEqual(findings, [{"line": 5, "pattern": "force_try_runtime", "severity": "HIGH"}])

    def test_debug_conditional_scaffold_exempts_findings(self) -> None:
        source = (
            "#if DEBUG\n"
            "func hook() {\n"
            "    print(\"debug\")\n"
            "    let value = try! makeValue()\n"
            "}\n"
            "#endif\n"
            "func production() {\n"
            "    print(\"prod\")\n"
            "}\n"
        )
        findings = scan_source(source)
        self.assertEqual([(f["line"], f["pattern"]) for f in findings], [(8, "debug_print")])

    def test_else_branch_of_debug_conditional_is_scanned(self) -> None:
        source = (
            "#if DEBUG\n"
            "let preview = true\n"
            "#else\n"
            "let shipped = try! makeValue()\n"
            "#endif\n"
        )
        findings = scan_source(source)
        self.assertEqual(findings, [{"line": 4, "pattern": "force_try_runtime", "severity": "HIGH"}])

    def test_empty_catch_reports_silent_returns_only(self) -> None:
        silent = scan_source("func f() {\n    do { try g() } catch { return }\n}\n")
        self.assertEqual(silent, [{"line": 2, "pattern": "empty_catch", "severity": "MED"}])

        reported = scan_source("func f() -> [Error] {\n    do { try g() } catch { return [error] }\n}\n")
        self.assertEqual(reported, [])

        explicit = scan_source("func f() {\n    do { try await Task.sleep(for: .seconds(1)) } catch is CancellationError { return }\n}\n")
        self.assertEqual(explicit, [])

        multiline = scan_source(
            "func f() {\n"
            "    do { try g() } catch {\n"
            "        // Only cancellation reaches this branch.\n"
            "        return\n"
            "    }\n"
            "}\n"
        )
        self.assertEqual(multiline, [])


if __name__ == "__main__":
    unittest.main()
