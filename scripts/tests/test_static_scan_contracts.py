from __future__ import annotations

import json
import re
import subprocess
import sys
import tempfile
import unittest
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
from unittest.mock import patch


REPO_ROOT = Path(__file__).resolve().parents[2]


class StaticScanContractTests(unittest.TestCase):
    def run_script(self, script: str, *arguments: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, str(REPO_ROOT / script), *arguments],
            cwd=REPO_ROOT,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            check=False,
        )

    def make_source_root(self, files: dict[str, str]) -> tuple[tempfile.TemporaryDirectory[str], Path]:
        temporary = tempfile.TemporaryDirectory()
        root = Path(temporary.name) / "ImageGallery"
        root.mkdir()
        for relative_path, source in files.items():
            path = root / relative_path
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(source, encoding="utf-8")
        return temporary, root

    def test_i18n_advisory_reports_current_tree_without_failing(self) -> None:
        temporary, root = self.make_source_root({"Probe.swift": 'import SwiftUI\nlet body = Text("硬编码")\n'})
        self.addCleanup(temporary.cleanup)

        result = self.run_script("toolbar-i18n-scan.py", "--root", str(root))

        self.assertEqual(result.returncode, 0)
        self.assertIn("Text_inline_zh", result.stdout)
        self.assertIn("Mode: advisory", result.stdout)

    def test_i18n_check_can_be_used_as_a_future_zero_debt_gate(self) -> None:
        temporary, root = self.make_source_root({"Probe.swift": 'import SwiftUI\nlet body = Text("硬编码")\n'})
        self.addCleanup(temporary.cleanup)

        result = self.run_script("toolbar-i18n-scan.py", "--root", str(root), "--check")

        self.assertEqual(result.returncode, 1)
        self.assertIn("Mode: gate", result.stdout)

    def test_catalog_check_fails_when_a_referenced_language_value_is_missing(self) -> None:
        temporary, root = self.make_source_root(
            {"Probe.swift": 'let value = String(localized: "probeKey")\n'}
        )
        self.addCleanup(temporary.cleanup)
        catalog = Path(temporary.name) / "Localizable.xcstrings"
        catalog.write_text(
            json.dumps(
                {
                    "strings": {
                        "probeKey": {
                            "localizations": {
                                "en": {"stringUnit": {"value": "Probe"}},
                                "zh-Hans": {"stringUnit": {"value": "探针"}},
                            }
                        }
                    }
                }
            ),
            encoding="utf-8",
        )

        result = self.run_script(
            "scripts/localization-catalog-audit.py",
            "--source-root",
            str(root),
            "--catalog",
            str(catalog),
            "--check",
        )

        self.assertEqual(result.returncode, 1)
        self.assertIn("probeKey\tzh-Hant", result.stdout)
        self.assertIn("Total missing values: 1", result.stdout)

    def test_catalog_check_only_requires_production_referenced_keys(self) -> None:
        temporary, root = self.make_source_root(
            {"Probe.swift": 'let value = String(localized: "completeKey")\n'}
        )
        self.addCleanup(temporary.cleanup)
        catalog = Path(temporary.name) / "Localizable.xcstrings"
        complete = {
            language: {"stringUnit": {"value": value}}
            for language, value in (("en", "Complete"), ("zh-Hans", "完整"), ("zh-Hant", "完整"))
        }
        catalog.write_text(
            json.dumps(
                {
                    "strings": {
                        "completeKey": {"localizations": complete},
                        "unusedIncompleteKey": {},
                    }
                }
            ),
            encoding="utf-8",
        )

        result = self.run_script(
            "scripts/localization-catalog-audit.py",
            "--source-root",
            str(root),
            "--catalog",
            str(catalog),
            "--check",
        )

        self.assertEqual(result.returncode, 0)
        self.assertIn("0 missing production localization values", result.stdout)

    def test_private_accessor_gate_ignores_symbol_names_in_strings(self) -> None:
        temporary, root = self.make_source_root(
            {
                "PrivateType.swift": "private struct HiddenProbe {}\n",
                "Signpost.swift": 'let eventName = "HiddenProbe"\n',
            }
        )
        self.addCleanup(temporary.cleanup)

        result = self.run_script("private-accessor-scan.py", "--root", str(root), "--check")

        self.assertEqual(result.returncode, 0)
        self.assertIn("0 issue", result.stdout)

    def test_private_accessor_gate_fails_for_cross_file_private_access(self) -> None:
        temporary, root = self.make_source_root(
            {
                "Probe.swift": "struct Probe {\n private var secret = 1\n}\n",
                "Probe+Extension.swift": "extension Probe {\n func expose() -> Int { secret }\n}\n",
            }
        )
        self.addCleanup(temporary.cleanup)

        result = self.run_script("private-accessor-scan.py", "--root", str(root), "--check")

        self.assertEqual(result.returncode, 1)
        self.assertIn("private_var_cross_file", result.stdout)
        self.assertIn("Mode: gate", result.stdout)

    def test_private_accessor_gate_preserves_string_interpolation_references(self) -> None:
        temporary, root = self.make_source_root(
            {
                "PrivateType.swift": "private struct HiddenProbe {}\n",
                "Consumer.swift": (
                    "struct Consumer {\n"
                    ' let description = "\\(HiddenProbe.self)"\n'
                    "}\n"
                ),
            }
        )
        self.addCleanup(temporary.cleanup)

        result = self.run_script("private-accessor-scan.py", "--root", str(root), "--check")

        self.assertEqual(result.returncode, 1)
        self.assertIn("private_struct_cross_file", result.stdout)

    def test_private_accessor_gate_preserves_interpolation_after_url_literal(self) -> None:
        temporary, root = self.make_source_root(
            {
                "PrivateType.swift": "private struct HiddenProbe {}\n",
                "Consumer.swift": (
                    "struct Consumer {\n"
                    ' let url = "https://host/\\(HiddenProbe.self)"\n'
                    "}\n"
                ),
            }
        )
        self.addCleanup(temporary.cleanup)

        result = self.run_script("private-accessor-scan.py", "--root", str(root), "--check")

        self.assertEqual(result.returncode, 1)
        self.assertIn("private_struct_cross_file", result.stdout)

    def test_private_accessor_gate_restores_mixed_string_delimiters(self) -> None:
        temporary, root = self.make_source_root(
            {
                "PrivateType.swift": "private struct HiddenProbe {}\n",
                "Consumer.swift": (
                    "struct Consumer {\n"
                    ' let nested = "\\(String(describing: \"\"\"value\"\"\"))"\n'
                    " let reference = HiddenProbe.self\n"
                    "}\n"
                ),
            }
        )
        self.addCleanup(temporary.cleanup)

        result = self.run_script("private-accessor-scan.py", "--root", str(root), "--check")

        self.assertEqual(result.returncode, 1)
        self.assertIn("private_struct_cross_file", result.stdout)

    def test_combined_runner_fails_when_gate_fixture_is_injected(self) -> None:
        temporary, root = self.make_source_root(
            {
                "Probe.swift": "struct Probe {\n private var secret = 1\n}\n",
                "Probe+Extension.swift": "extension Probe {\n func expose() -> Int { secret }\n}\n",
            }
        )
        self.addCleanup(temporary.cleanup)

        result = self.run_script("scripts/run-static-analysis.py", "--source-root", str(root))

        self.assertEqual(result.returncode, 1)
        self.assertIn("[GATE] private-accessor", result.stdout)
        self.assertIn("Static analysis gate: FAIL", result.stdout)

    def test_combined_runner_fails_closed_for_missing_source_root(self) -> None:
        missing_root = Path(tempfile.gettempdir()) / "imagegallery-missing-static-scan-root"

        result = self.run_script(
            "scripts/run-static-analysis.py",
            "--source-root",
            str(missing_root),
        )

        self.assertEqual(result.returncode, 2)
        self.assertIn("source root does not exist", result.stdout)
        self.assertIn("Static analysis gate: FAIL", result.stdout)

    def test_shared_security_source_is_covered_by_default(self) -> None:
        module_path = REPO_ROOT / "scripts" / "run-static-analysis.py"
        spec = spec_from_file_location("run_static_analysis", module_path)
        self.assertIsNotNone(spec)
        self.assertIsNotNone(spec.loader)
        module = module_from_spec(spec)
        spec.loader.exec_module(module)

        self.assertEqual(
            module.DEFAULT_EXTRA_ROOTS,
            [Path("ImageGallerySafariExtension"), Path("Shared")],
        )
        self.assertTrue((REPO_ROOT / "Shared" / "RemoteImageHostPolicy.swift").is_file())

    def test_runner_normalizes_signal_termination_to_infrastructure_failure(self) -> None:
        module_path = REPO_ROOT / "scripts" / "run-static-analysis.py"
        spec = spec_from_file_location("run_static_analysis", module_path)
        self.assertIsNotNone(spec)
        self.assertIsNotNone(spec.loader)
        module = module_from_spec(spec)
        spec.loader.exec_module(module)

        killed = subprocess.CompletedProcess(args=["scanner"], returncode=-9, stdout="killed\n")
        with patch.object(module.subprocess, "run", return_value=killed):
            status = module.run_scanner("probe", "advisory", ["scanner"], None)

        self.assertEqual(status, 2)


class NativeTypographyContractTests(unittest.TestCase):
    """Keep viewer chrome text on macOS system fonts, not decorative faces."""

    typography_root = REPO_ROOT / "ImageGallery" / "UI" / "DesignTokens"

    def typography_source(self, filename: str) -> str:
        return (self.typography_root / filename).read_text(encoding="utf-8")

    def test_no_rounded_design_in_typography_tokens(self) -> None:
        for filename in ("Typography.swift", "Typography+ChromeOverlay.swift"):
            with self.subTest(filename=filename):
                self.assertNotIn("design: .rounded", self.typography_source(filename))

    def test_viewer_counter_uses_semantic_body_with_monospaced_digits(self) -> None:
        source = self.typography_source("Typography+ChromeOverlay.swift")
        declaration = re.search(
            r"static let chromeIndex\s*=\s*([^\n]+)", source
        )
        self.assertIsNotNone(declaration)
        token = declaration.group(1)
        self.assertIn("Font.body", token)
        self.assertIn(".monospacedDigit()", token)
        self.assertNotIn("Font.system(size", token)

    def test_fixed_size_fonts_are_decorative_icons_only(self) -> None:
        """Every hardcoded font size must be a named decorative icon token.

        Text must stay on Dynamic-Type-aware semantic fonts; this closes the
        loophole where a new `Font.system(size:)` text token could slip in
        under the "native design language" convention.
        """
        allowed_suffixes = ("Icon", "IconLarge", "Count", "Chevron")
        for filename in ("Typography.swift", "Typography+ChromeOverlay.swift"):
            source = self.typography_source(filename)
            for token_name in re.findall(
                r"static let (\w+)\s*=\s*Font\.system\(size:", source
            ):
                with self.subTest(filename=filename, token=token_name):
                    self.assertTrue(
                        token_name.endswith(allowed_suffixes),
                        f"{token_name} uses a fixed size but is not an icon token",
                    )


class NativeSurfaceContractTests(unittest.TestCase):
    """Guard the macOS-native surface rules that are easy to regress."""

    production_root = REPO_ROOT / "ImageGallery"

    def production_sources(self) -> list[Path]:
        return sorted(self.production_root.rglob("*.swift"))

    def test_status_colors_come_from_semantic_surface_tokens(self) -> None:
        fixed_color = re.compile(r"\bColor\.(green|red|orange)\b")
        offenders = [
            str(path.relative_to(REPO_ROOT))
            for path in self.production_sources()
            if fixed_color.search(path.read_text(encoding="utf-8"))
        ]
        self.assertEqual(offenders, [], "status tints must use Surface tokens")

    def test_no_hand_rolled_option_list_popover(self) -> None:
        """AppKit popovers that imitate NSMenu were retired in favor of system menus."""
        retired_symbols = (
            "OptionListPopoverController",
            "PopoverItemFactory",
            "PopoverChrome",
            "OptionListItem",
            "PopoverStyle",
            "ClosureButton",
        )
        offenders: list[str] = []
        for path in sorted(REPO_ROOT.rglob("*.swift")):
            if "build" in path.parts or ".workbuddy" in path.parts:
                continue
            source = path.read_text(encoding="utf-8")
            for symbol in retired_symbols:
                if symbol in source:
                    offenders.append(f"{path.relative_to(REPO_ROOT)}: {symbol}")
        self.assertEqual(offenders, [], "retired custom popover must stay removed")

    def test_content_filter_bar_stays_retired(self) -> None:
        """Filter chips live in the toolbar popover, not a content bar."""
        offenders: list[str] = []
        for path in sorted(REPO_ROOT.rglob("*.swift")):
            if "build" in path.parts or ".workbuddy" in path.parts:
                continue
            if "ActiveFiltersBar" in path.read_text(encoding="utf-8"):
                offenders.append(str(path.relative_to(REPO_ROOT)))
        self.assertEqual(offenders, [], "content filter bar must stay removed")

    def test_content_overview_header_stays_retired(self) -> None:
        """Albums and Tags own their search and actions in the toolbar."""
        offenders: list[str] = []
        for path in sorted(REPO_ROOT.rglob("*.swift")):
            if "build" in path.parts or ".workbuddy" in path.parts:
                continue
            if "CollectionOverviewHeader" in path.read_text(encoding="utf-8"):
                offenders.append(str(path.relative_to(REPO_ROOT)))
        self.assertEqual(offenders, [], "content overview header must stay removed")

    def test_settings_views_use_typography_tokens_only(self) -> None:
        """Settings text must follow Dynamic Type through Typography tokens."""
        direct_font = re.compile(r"\.font\(\.(?:system\(size:|caption|headline|subheadline|title2|body)")
        offenders: list[str] = []
        for path in sorted((self.production_root / "Scenes" / "Settings").rglob("*.swift")):
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if direct_font.search(line):
                    offenders.append(f"{path.relative_to(REPO_ROOT)}:{number}")
        self.assertEqual(offenders, [], "settings fonts must use Typography tokens")

    def test_settings_secondary_buttons_keep_system_label_color(self) -> None:
        """Gray-tinting a bordered control makes it read as disabled."""
        source = (self.production_root / "Scenes" / "Settings" / "Views" /
                  "SettingsView+Components+SettingRow.swift").read_text(encoding="utf-8")
        self.assertNotIn(".tint(.secondary)", source)

    def test_live_thumbnail_preview_stays_removed(self) -> None:
        """The settings page no longer renders an inline size swatch."""
        retired_symbols = (
            "ThumbnailLayoutPreview",
            "thumbnailPreviewIcon",
            "thumbnailPreviewHeight",
            "settingsThumbnailSizeHelpTooltip",
        )
        offenders: list[str] = []
        for path in sorted(REPO_ROOT.rglob("*.swift")):
            if "build" in path.parts or ".workbuddy" in path.parts:
                continue
            source = path.read_text(encoding="utf-8")
            for symbol in retired_symbols:
                if symbol in source:
                    offenders.append(f"{path.relative_to(REPO_ROOT)}: {symbol}")
        self.assertEqual(offenders, [], "live thumbnail preview must stay removed")

    def test_thumbnail_size_contract_bounds_every_preset(self) -> None:
        """Persisted, rendered, and preset sizes share one 110–240pt range."""
        policy = (self.production_root / "Core" / "Utilities" /
                  "ThumbnailSizingPolicy.swift").read_text(encoding="utf-8")
        self.assertIn("static let minimum: CGFloat = 110", policy)
        self.assertIn("static let maximum: CGFloat = 240", policy)
        density = (self.production_root / "Core" / "Utilities" /
                   "ThumbnailDensity.swift").read_text(encoding="utf-8")
        self.assertNotIn("case minimum", density)
        self.assertNotIn("case compact", density)


if __name__ == "__main__":
    unittest.main()
