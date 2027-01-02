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
        # Gate scanners live at the repo root; one-off audit scanners live in
        # scripts/scans/. Resolve either location so a scanner can move between
        # the two without rewriting every contract.
        path = REPO_ROOT / script
        if not path.exists():
            path = REPO_ROOT / "scripts" / "scans" / script
        return subprocess.run(
            [sys.executable, str(path), *arguments],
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

    def test_i18n_check_rejects_inline_strings(self) -> None:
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

    def test_full_catalog_checks_positions_types_and_translation_state(self) -> None:
        temporary, root = self.make_source_root({})
        self.addCleanup(temporary.cleanup)
        catalog = root / "Localizable.xcstrings"

        def check(english: str, state: str = "translated") -> subprocess.CompletedProcess[str]:
            translations = {
                lang: {"stringUnit": {"state": state if lang == "en" else "translated",
                                      "value": english if lang == "en" else "%@ %lld%%"}}
                for lang in ("zh-Hans", "zh-Hant", "en")
            }
            catalog.write_text(json.dumps({"strings": {"unused": {"localizations": translations}}}))
            return self.run_script("scripts/localization-catalog-audit.py", "--check", "--all-keys",
                                   "--source-root", str(root), "--catalog", str(catalog))

        self.assertEqual(check("%2$lld%% %1$@").returncode, 0)
        self.assertIn("unconfirmed", check("%@ %lld%%", "new").stdout)
        for invalid in ("%lld%% %@", "%@ %ld%%", "%@ %lld", "%1$@ %1$lld%%", "%1$@ %lld%%", "%@ %"):
            with self.subTest(invalid=invalid):
                self.assertEqual(check(invalid).returncode, 1)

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

        # Every target that compiles the shared host policy must be scanned by
        # default, otherwise a rule violation in that process goes unnoticed.
        self.assertEqual(
            module.DEFAULT_EXTRA_ROOTS,
            [Path("ImageGallerySafariExtension"), Path("Shared"), Path("NativeHost")],
        )
        self.assertTrue((REPO_ROOT / "Shared" / "RemoteImageHostPolicy.swift").is_file())
        self.assertTrue((REPO_ROOT / "NativeHost" / "ChromeNativeHost").is_dir())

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

    def test_production_text_uses_typography_tokens(self) -> None:
        """View fonts must resolve through Typography, not raw system fonts.

        Only the two token definition files may declare fixed-size fonts;
        every call site uses a semantic token so Dynamic Type stays intact.
        Remaining fixed-size call sites are decorative icons (button glyph,
        dynamic geometry) or the hidden 1pt UI-test accessibility anchor.
        """
        token_files = {"Typography.swift", "Typography+ChromeOverlay.swift"}
        allowed_decoration = re.compile(
            r"PhotoNavigationOverlayMetrics\.iconSize|min\(34, size"
            r"|system\(size: 13, weight: \.medium\)|system\(size: 1\)"
        )
        raw_font = re.compile(r"\.font\(\.(?:system\(size:|caption2|caption|headline|subheadline|title3|body)")
        offenders: list[str] = []
        for path in sorted((REPO_ROOT / "ImageGallery").rglob("*.swift")):
            if path.name in token_files:
                continue
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if raw_font.search(line) and not allowed_decoration.search(line):
                    offenders.append(f"{path.relative_to(REPO_ROOT)}:{number}")
        self.assertEqual(offenders, [], "view fonts must use Typography tokens")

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

    def test_shape_style_status_colors_come_from_surface_tokens(self) -> None:
        """ShapeStyle shorthand must not bypass the Surface color contract.

        `.foregroundStyle(.orange)` ignores Increase Contrast just like
        `Color.orange`; status tints have to resolve through Surface tokens.
        """
        fixed_style = re.compile(r"\.foregroundStyle\(\.(?:green|red|orange)\)")
        offenders = [
            f"{path.relative_to(REPO_ROOT)}:{number}"
            for path in self.production_sources()
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1)
            if fixed_style.search(line)
        ]
        self.assertEqual(offenders, [], "status ShapeStyle tints must use Surface tokens")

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

    def test_shared_view_styles_across_scenes_and_features(self) -> None:
        """Report local overrides of shared controls, spacing and motion."""
        rules = {
            "action": r"\.buttonStyle\(\s*\.bordered(?:Prominent)?\s*\)",
            "ink": r"\.foregroundStyle\(\s*\.(?:primary|secondary|tertiary)\s*\)",
            "motion": r"(?:\.animation|withAnimation)\(\s*\.(?:ease|spring|linear|default|smooth)",
            "spacing": r"(?:spacing:\s*|\.padding\((?:\.\w+,\s*)?)(?:2|4|6|8|12|16|20|24)\s*\)",
        }
        offenders = []
        for folder in ("Scenes", "Features", "UI/Components"):
            for path in sorted((self.production_root / folder).rglob("*.swift")):
                for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                    if line.lstrip().startswith("//"):
                        continue
                    for role, pattern in rules.items():
                        if re.search(pattern, line):
                            offenders.append(f"{path.relative_to(REPO_ROOT)}:{number} {role}")
        self.assertEqual(offenders, [], "use shared semantic styles and timing")

    def test_settings_spacing_uses_design_tokens(self) -> None:
        """Settings layout must share the Spacing scale with the rest of the app."""
        exact_token_values = ("2", "4", "6", "8", "12", "16", "20", "24")
        raw_spacing = re.compile(
            r"spacing:\s*(?:" + "|".join(exact_token_values) + r")\s*\)"
        )
        raw_padding = re.compile(
            r"\.padding\((?:" + "|".join(exact_token_values) + r")\)"
        )
        offenders: list[str] = []
        for path in sorted((self.production_root / "Scenes" / "Settings").rglob("*.swift")):
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if raw_spacing.search(line) or raw_padding.search(line):
                    offenders.append(f"{path.relative_to(REPO_ROOT)}:{number}")
        self.assertEqual(offenders, [], "settings spacing must use Spacing tokens")

    def test_settings_secondary_buttons_keep_system_label_color(self) -> None:
        """Gray-tinting a bordered control makes it read as disabled."""
        source = (self.production_root / "Scenes" / "Settings" / "Views" /
                  "SettingsView+Components+SettingRow.swift").read_text(encoding="utf-8")
        self.assertNotIn(".tint(.secondary)", source)

    def test_shadow_colors_come_from_elevation_tokens(self) -> None:
        """Hardcoded black shadows ignore dark mode; use Elevation tokens."""
        fixed_shadow = re.compile(r"\.shadow\(\s*color:\s*\.black")
        offenders = [
            f"{path.relative_to(REPO_ROOT)}:{number}"
            for path in self.production_sources()
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1)
            if fixed_shadow.search(line)
        ]
        self.assertEqual(offenders, [], "shadow colors must use Elevation tokens")

    def test_empty_state_reveal_has_no_decorative_scale(self) -> None:
        """Empty states fade in quietly; decorative scale bounces are not native."""
        source = (self.production_root / "UI" / "Components" /
                  "EmptyState" / "EmptyStateView+Body.swift").read_text(encoding="utf-8")
        self.assertNotIn(".scaleEffect(", source)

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


class NativeGridKeyboardNavigationContractTests(unittest.TestCase):
    """Lock the Finder-style directional navigation in the native grid."""

    production_root = REPO_ROOT / "ImageGallery"
    grid_root = production_root / "Scenes" / "MainWindow" / "Workspace" / "Grid"
    policies_path = grid_root / "NativePhotoGridInteractionPolicies.swift"

    def test_directional_policy_replaces_range_edge_fallback(self) -> None:
        policies = self.policies_path.read_text(encoding="utf-8")
        self.assertIn("NativePhotoGridKeyboardNavigationPolicy", policies)
        self.assertIn("func targetIndex(", policies)
        self.assertIn("columnCount:", policies)
        collection = (self.grid_root /
                      "NativePhotoCollectionView.swift").read_text(encoding="utf-8")
        # The view stays a responder-chain boundary: no inline focus fallback.
        self.assertNotIn("NativePhotoGridKeyboardFocusPolicy", collection)
        self.assertNotIn("nonisolated enum NativePhotoGridKeyboardNavigationPolicy",
                         collection)

    def test_key_events_are_delegated_to_the_coordinator(self) -> None:
        collection = (self.grid_root /
                      "NativePhotoCollectionView.swift").read_text(encoding="utf-8")
        self.assertIn("onNavigateKey", collection)
        # The keyboard bridge is installed by the grid's core file while the
        # navigation commit lives in the coordinator's selection extension.
        grid = "".join(
            (self.grid_root / name).read_text(encoding="utf-8")
            for name in (
                "NativePhotosCollectionGrid.swift",
                "NativePhotosCollectionGrid+CoordinatorSelection.swift",
            )
        )
        self.assertIn("collectionView.onNavigateKey", grid)
        self.assertIn("navigateWithArrowKey", grid)
        self.assertIn("layout?.resolvedColumnCount", grid)

    def test_space_no_longer_raises_quick_look(self) -> None:
        """Space was unbound from Quick Look at the user's request. The grid
        still claims the key so AppKit does not ring its unhandled-key alert,
        but nothing in the app may construct a preview panel again."""
        collection = (self.grid_root /
                      "NativePhotoCollectionView.swift").read_text(encoding="utf-8")
        self.assertIn("shouldSwallow", collection)
        self.assertNotIn("onQuickLook", collection)
        policies = self.policies_path.read_text(encoding="utf-8")
        self.assertIn("static func shouldSwallow", policies)
        self.assertNotIn("shouldQuickLook", policies)
        # The whole bridge stays deleted: a re-added controller would be the
        # only thing able to bring the panel back, and no caller would be left.
        bridge = self.production_root / "Scenes" / "MainWindow" / "Workspace" / "QuickLook"
        self.assertFalse(bridge.exists(), "Quick Look bridge must stay removed")
        for source in self.production_root.rglob("*.swift"):
            text = source.read_text(encoding="utf-8")
            self.assertNotIn(
                "QLPreviewPanel", text,
                f"{source} must not construct a Quick Look panel",
            )

    def test_repo_root_keeps_only_the_gate_scanner(self) -> None:
        """The repository root is an entry surface, not a script dump. Only the
        gate scanner that CI invokes by name stays here; one-off audit scanners
        live under scripts/scans/ so the root stays readable."""
        root_scripts = sorted(p.name for p in REPO_ROOT.glob("*.py"))
        self.assertEqual(root_scripts, ["bug-scan.py"])
        self.assertTrue((REPO_ROOT / "scripts" / "scans").is_dir())
        for scanner in ("private-accessor-scan.py", "toolbar-i18n-scan.py",
                        "swift6-mode-scan.py", "magic-number-scan.py"):
            self.assertTrue(
                (REPO_ROOT / "scripts" / "scans" / scanner).is_file(),
                f"{scanner} should live in scripts/scans/",
            )
        # Docs belong in the documentation tree, not inside the source folder.
        self.assertFalse((REPO_ROOT / "ImageGallery" / "Docs").exists())

    def test_swift6_mode_scanner_defaults_to_the_app_source_directory(self) -> None:
        scanner = REPO_ROOT / "scripts" / "scans" / "swift6-mode-scan.py"
        spec = spec_from_file_location("swift6_mode_scan_contract", scanner)
        self.assertIsNotNone(spec)
        module = module_from_spec(spec)
        spec.loader.exec_module(module)
        self.assertEqual(module.PROD_DIR, REPO_ROOT / "ImageGallery")
        self.assertTrue(module.PROD_DIR.is_dir())

    def test_dead_design_token_files_stay_deleted(self) -> None:
        """Elevation, WindowModeMetrics, and WindowChrome were removed once their
        last call sites moved to native SwiftUI chrome. Re-adding a token family
        with no call sites is what this contract prevents."""
        tokens = REPO_ROOT / "ImageGallery" / "UI" / "DesignTokens"
        for removed in ("Layout+WindowModeMetrics.swift", "Visual+WindowChrome.swift"):
            self.assertFalse((tokens / removed).exists())

    def test_marquee_is_neutral_not_accent(self) -> None:
        """The rubber-band rectangle reads as a highlight over photos. Borrowing
        the accent blue made a live drag look like a committed selection, so the
        overlay resolves a neutral colour per appearance instead."""
        collection = (self.grid_root /
                      "NativePhotoCollectionView.swift").read_text(encoding="utf-8")
        marquee = collection.split("NativePhotoMarqueeOverlayView")[1]
        marquee = marquee.split("final class NativePhotoCollectionView")[0]
        self.assertNotIn("controlAccentColor", marquee)
        self.assertIn("NativePhotoGridMarqueeStyle", marquee)
        # A white rectangle is invisible on a light canvas.
        self.assertIn("bestMatch(from: [.aqua, .darkAqua])", marquee)
        policies = self.policies_path.read_text(encoding="utf-8")
        self.assertIn("static func color(isDarkAppearance: Bool) -> NSColor", policies)
        self.assertIn("isDarkAppearance ? .white : .black", policies)

    def test_selection_ring_shares_the_neutral_highlight(self) -> None:
        """A marquee-selected photo and a clicked photo must look identical:
        one neutral ring, resolved by the same policy as the live marquee."""
        item = "".join(
            (self.grid_root / name).read_text(encoding="utf-8")
            for name in ("Cell/NativePhotoCollectionItem.swift",
                         "Cell/NativePhotoCollectionItem+Layout.swift")
        )
        self.assertNotIn("controlAccentColor", item)
        self.assertIn("NativePhotoGridHighlightStyle.color(", item)
        self.assertIn("bestMatch(from: [.aqua, .darkAqua])", item)
        # Focus on a selected cell must contrast with the ring, not repeat it.
        self.assertNotIn("selectedControlTextColor", item)
        self.assertIn("focusContrastColor(", item)
        policies = self.policies_path.read_text(encoding="utf-8")
        self.assertIn("nonisolated enum NativePhotoGridHighlightStyle", policies)
        self.assertIn("static func focusContrastColor(", policies)
        support = (self.grid_root /
                   "Cell" / "NativePhotoCollectionItemSupport.swift").read_text(encoding="utf-8")
        self.assertIn("viewDidChangeEffectiveAppearance", support)

    def test_end_key_uses_the_real_end_keycode(self) -> None:
        """116 is PageUp; End must stay 119 so paging keeps AppKit's handling."""
        policies = self.policies_path.read_text(encoding="utf-8")
        self.assertIn("static let keyEnd: UInt16 = 119", policies)
        self.assertNotIn("static let keyEnd: UInt16 = 116", policies)

    def test_modified_arrows_are_left_to_appkit(self) -> None:
        """Shift extends the native selection; Command/Option keep their meaning."""
        policies = self.policies_path.read_text(encoding="utf-8")
        self.assertIn("func shouldNavigate(", policies)
        self.assertIn("[.shift, .control, .option, .command]", policies)
        collection = (self.grid_root /
                      "NativePhotoCollectionView.swift").read_text(encoding="utf-8")
        self.assertIn(
            "keyCode: event.keyCode,\n            modifiers: event.modifierFlags",
            collection,
        )
        self.assertNotIn(
            "if NativePhotoGridKeyboardNavigationPolicy.isDirectional(event.keyCode),",
            collection,
        )

    def test_window_level_arrows_reuse_the_grid_movement_rules(self) -> None:
        """The window fallback must not swallow arrows without moving."""
        modifiers = (REPO_ROOT / "ImageGallery" / "Scenes" / "MainWindow" / "Root" /
                     "Input" / "MainWindowGridInputModifiers.swift").read_text(encoding="utf-8")
        for key in (".leftArrow", ".rightArrow", ".upArrow", ".downArrow"):
            self.assertIn(f".onKeyPress({key})", modifiers)
        self.assertIn("MainWindowGridKeyDispatch.move", modifiers)
        # The old linear fallback returned .handled even when it could not move,
        # which silently ate the key press.
        self.assertNotIn("if actions.canPrev { actions.prev() }", modifiers)
        self.assertNotIn("if actions.canNext { actions.next() }", modifiers)
        # One movement entry point shared by both surfaces.
        operations = (REPO_ROOT / "ImageGallery" / "Presentation" / "ViewModels" /
                      "Grid" / "GridViewModel+Operations.swift").read_text(encoding="utf-8")
        self.assertIn("func moveSelection(", operations)
        self.assertIn("gridColumnCount", operations)
        view_model = (REPO_ROOT / "ImageGallery" / "Presentation" / "ViewModels" /
                      "Grid" / "GridViewModel.swift").read_text(encoding="utf-8")
        self.assertIn("var gridColumnCount", view_model)
        self.assertIn("nativeGridLayoutState.columnCount", view_model)


class NativeWindowChromeContractTests(unittest.TestCase):
    """The title area stays a single status line and the toolbars share one
    grammar. Both regress easily — a page-specific sentence in the subtitle
    reads as a second information bar, and a page-local picker/button style
    makes one sidebar item look like a different app."""

    production_root = REPO_ROOT / "ImageGallery"
    workspace_root = production_root / "Scenes" / "MainWindow" / "Workspace"

    def test_window_subtitle_is_count_only(self) -> None:
        body = (self.production_root / "Scenes" / "MainWindow" / "Root" /
                "ContentView+BodyContent.swift").read_text(encoding="utf-8")
        self.assertIn("WorkspaceSubtitlePolicy.subtitle", body)
        # A descriptive line in the title area turns into an information bar
        # below the toolbar; no page may add one.
        self.assertNotIn("tagOverviewSubtitle", body)
        policy = (self.production_root / "Scenes" / "MainWindow" / "Root" /
                  "Presentation" / "WorkspaceSubtitlePolicy.swift").read_text(encoding="utf-8")
        self.assertIn("Copy.Panel.selectedCount(", policy)
        self.assertIn("Copy.Navigation.workspacePhotoCount(", policy)

    def test_overview_pages_contribute_no_subtitle(self) -> None:
        """Albums and Tags list collections, not photos. A photo tally there
        described a scope that was not on screen and rendered as an information
        bar under the toolbar, which the window chrome must never carry."""
        body = (self.production_root / "Scenes" / "MainWindow" / "Root" /
                "ContentView+BodyContent.swift").read_text(encoding="utf-8")
        self.assertIn("for: model.sidebarSelection", body)
        policy = (self.production_root / "Scenes" / "MainWindow" / "Root" /
                  "Presentation" / "WorkspaceSubtitlePolicy.swift").read_text(encoding="utf-8")
        self.assertIn("static func isCollectionOverview(", policy)
        # Disk folders, Albums and Tags all list containers the library does not
        # tally as photos, so none of them contributes a subtitle.
        self.assertIn("case .diskFolder?, .albums?, .tags?:", policy)
        # An overview page returns an empty subtitle instead of a count.
        self.assertIn("guard !isCollectionOverview(selection) else { return \"\" }", policy)

    def test_legacy_swiftui_thumbnail_cell_stays_deleted(self) -> None:
        """The AppKit `NativePhotoCollectionItem` is the only grid cell. The
        old SwiftUI cell still painted an accent-blue selection ring and was
        unreferenced, so it was removed instead of being left as a trap."""
        grid = self.workspace_root / "Grid"
        self.assertFalse((grid / "PhotosThumbnailCell.swift").exists())
        self.assertFalse((grid / "PhotosThumbnailContextMenu.swift").exists())
        for path in self.production_root.rglob("*.swift"):
            source = path.read_text(encoding="utf-8")
            self.assertNotIn("PhotosThumbnailCell(", source, str(path))

    def window_toolbar_source(self) -> str:
        """The window body and the toolbar items it mounts live in separate
        files so neither grows into a god view; contracts read them as one
        surface."""
        shell = self.workspace_root / "Shell"
        toolbar = self.workspace_root / "Toolbar"
        paths = (shell / "PhotosMainWindowView.swift",
                 shell / "PhotosMainWindowView+Toolbar.swift",
                 toolbar / "PhotosMainWindowToolbar.swift",
                 toolbar / "PhotosContextWorkspaceToolbar.swift",
                 shell / "PhotosMainWindowFeedback.swift")
        return "".join(path.read_text(encoding="utf-8") for path in paths)

    def test_library_toolbar_exposes_document_actions(self) -> None:
        """Import and Export stay individually addressable while sharing the
        primary-actions slot. Each separate ToolbarItem reserves a 36pt system
        slot even when its control is narrower, so only merging the controls
        into one cluster actually narrows the bar."""
        window = self.window_toolbar_source()
        self.assertIn('id: "library.primaryActions"', window)
        # The old standalone items would add the empty chrome this design
        # removed; regressing to them would undo the toolbar compaction.
        self.assertNotIn('id: "library.import"', window)
        self.assertNotIn('id: "library.export"', window)
        self.assertIn("IconNames.squareAndArrowDown", window)
        self.assertIn("IconNames.squareAndArrowUp", window)
        # Import never depends on the selection; Export describes it.
        self.assertIn(".disabled(model.grid.selectedPhotosInVisible.isEmpty)", window)
        self.assertIn('accessibilityIdentifier("libraryToolbarImport")', window)
        self.assertIn('accessibilityIdentifier("libraryToolbarExport")', window)
        # Both controls live inside the shared primary-actions group so the
        # narrow toolbar still exposes each action.
        start = window.index('id: "library.primaryActions"')
        end = window.index("NativePhotosToolbar(", start)
        group = window[start:end]
        self.assertIn('accessibilityIdentifier("libraryToolbarImport")', group)
        self.assertIn('accessibilityIdentifier("libraryToolbarExport")', group)

    def test_library_delete_keeps_its_own_hit_cell(self) -> None:
        """A destructive action must not read as a third import/export step.

        The primary actions share one system toolbar slot to keep the bar
        narrow, so Delete no longer owns a top-level item. It still owns a
        nested single-control cluster: that preserves its standalone hit cell,
        hover shape, and destructive semantics inside the shared slot.
        """
        window = self.window_toolbar_source()
        self.assertIn('id: "library.primaryActions"', window)
        self.assertIn("PhotosToolbarDeleteAction(", window)
        delete = (self.workspace_root / "Toolbar" /
                  "PhotosToolbarDeleteAction.swift").read_text(encoding="utf-8")
        self.assertIn("IconNames.trash", delete)
        self.assertIn("role: .destructive", delete)
        self.assertIn("disabled(!hasSelection)", delete)
        # A bare toolbar button joins the shared background run of its
        # neighbour, which merged Delete into the search field's pill. The
        # button keeps its own single-control cluster instead.
        self.assertIn("PhotosToolbarCluster {", delete)
        self.assertIn("photosToolbarButtonControl()", delete)
        self.assertNotIn("photosToolbarClusterControl()", delete)
        style = (self.production_root / "UI/Components/Navigation/ToolbarIconStyle.swift").read_text(encoding="utf-8")
        self.assertIn(".buttonStyle(PhotosToolbarButtonStyle())", style)
        self.assertIn("PhotosToolbarInteraction(pressed: configuration.isPressed)", style)
        # Delete sits between Export and Messages inside the shared cluster, so
        # the order still reads as the destructive extension of the pair.
        start = window.index('id: "library.primaryActions"')
        end = window.index("NativePhotosToolbar(", start)
        group = window[start:end]
        self.assertLess(group.index('accessibilityIdentifier("libraryToolbarExport")'),
                        group.index("PhotosToolbarDeleteAction("))
        self.assertLess(group.index("PhotosToolbarDeleteAction("),
                        group.index("messagesToolbarButton"))

    def test_library_selection_cluster_is_always_mounted(self) -> None:
        """The selection buttons keep their positions instead of appearing only
        after the first click, mirroring how native toolbars disable actions.

        Info and More share one system toolbar slot for width, but both
        controls are mounted unconditionally inside it.
        """
        window = self.window_toolbar_source()
        self.assertIn('id: "library.selectionActions"', window)
        self.assertEqual(window.count("NativePhotosToolbarSelectionControls("), 1)
        self.assertNotIn("if selectedCount > 0", window)
        controls = (self.workspace_root / "Toolbar" /
                    "NativePhotosToolbarSelectionControls.swift").read_text(encoding="utf-8")
        body = controls.split("var body: some View {", 1)[1].split("@ViewBuilder", 1)[0]
        self.assertIn("PhotosToolbarCluster", body)
        self.assertIn('accessibilityIdentifier("libraryToolbarSelectionInfo")', body)
        self.assertIn('accessibilityIdentifier("libraryToolbarSelectionActions")', body)
        self.assertNotIn("if ", body)
        self.assertIn("disabled(!isBatchInfoEnabled)", body)
        # Disable, never unmount, while the selection is empty.
        self.assertIn("disabled(!isEnabled)", controls)
        self.assertNotIn("Text(Copy.Accessibility.toolbarSelectionRequired)", controls)

    def test_overview_toolbars_use_the_native_cluster_language(self) -> None:
        """Album and Tag actions ride the window toolbar, not page-local chrome.

        On 2026-12-01 the overview pages stopped mounting their own toolbars:
        the window routes one shared cluster per destination into its
        customizable toolbar, so the cluster grammar lives in the toolbar
        extension while the overview views only render content.
        """
        window = self.window_toolbar_source()
        names = ("tagOverviewToolbar", "albumOverviewToolbar",
                 "duplicateReviewToolbar")
        starts = sorted((window.index(f"private var {name}"), name)
                        for name in names)
        sections = {}
        for index, (position, name) in enumerate(starts):
            end = starts[index + 1][0] if index + 1 < len(starts) else len(window)
            sections[name] = window[position:end]

        for name in ("tagOverviewToolbar", "albumOverviewToolbar"):
            source = sections[name]
            self.assertIn("PhotosToolbarGroupItem", source, name)
            self.assertIn("PhotosToolbarCluster", source, name)
            self.assertIn("photosToolbarButtonControl()", source, name)
            # Page-local control styling breaks the shared toolbar grammar.
            self.assertNotIn(".borderedProminent", source, name)
            self.assertNotIn(".menuStyle(.borderedButton)", source, name)

        album_path = (self.workspace_root / "Shell" / "AlbumOverview" /
                      "AlbumOverviewView.swift")
        album = album_path.read_text(encoding="utf-8")
        # The view keeps no page-local toolbar, sort picker, or reflow helper.
        for retired in ("sortPicker", "headerActions", "compactHeaderActions"):
            self.assertNotIn(f"private var {retired}", album, retired)
        self.assertNotIn("ViewThatFits", album)
        self.assertNotIn("private var overviewToolbar", album)


class SchemaSnapshotContractTests(unittest.TestCase):
    """Keep the shipped schema honest about its single supported version.

    On 2026-11-30 the project retired store compatibility (development-stage
    decision, docs/design/SCHEMA-COMPATIBILITY-DECISION-2026-11-30.md). The
    versioned-schema history V1-V7 and their snapshots were deleted instead of
    being kept as unreachable code; this contract keeps them from creeping back.
    """

    schema_root = REPO_ROOT / "ImageGallery" / "Data" / "Persistence"
    domain_root = REPO_ROOT / "ImageGallery" / "Domain" / "Models"

    def read_schema(self, filename: str) -> str:
        return (self.schema_root / filename).read_text(encoding="utf-8")

    def test_current_schema_is_the_live_model_owner(self) -> None:
        schema = self.read_schema("ImageGallerySchema.swift")
        self.assertIn("enum ImageGallerySchemaV8: VersionedSchema", schema)
        block = self.version_block(schema, "V8")
        self.assertIn("Photo.self", block)
        self.assertIn("typealias ImageGalleryCurrentSchema = ImageGallerySchemaV8", schema)
        self.assertIn("static let latestVersion = Schema.Version(8, 0, 0)", schema)

    def test_retired_schema_snapshots_are_gone(self) -> None:
        schema = self.read_schema("ImageGallerySchema.swift")
        for version in ("V1", "V2", "V3", "V4", "V5", "V6", "V7"):
            with self.subTest(version=version):
                self.assertNotIn(f"enum ImageGallerySchema{version}: VersionedSchema", schema)
                self.assertFalse(
                    (self.schema_root / f"ImageGallerySchema{version}.swift").exists(),
                    f"retired snapshot file for {version} must not come back",
                )

    def test_migration_plan_ships_only_the_current_schema(self) -> None:
        plan = self.read_schema("ImageGalleryMigrationPlan.swift")
        self.assertIn("ImageGallerySchemaV8.self", plan)
        self.assertNotIn("toVersion:", plan)
        for version in ("V1", "V2", "V3", "V4", "V5", "V6", "V7"):
            with self.subTest(version=version):
                self.assertNotIn(f"ImageGallerySchema{version}.self", plan)

    def test_schema_contract_lists_the_current_entities(self) -> None:
        schema = self.read_schema("ImageGallerySchema.swift")
        for entity in ("Photo", "Folder", "Tag", "SmartFolder", "PhotoMetadata",
                       "PhotoAlbumMembership"):
            with self.subTest(entity=entity):
                self.assertIn(f'name: "{entity}"', schema)
        for field in ("rawFileURL", "colorLabel", "sourcePageURL", "sourceImageURL", "parentID"):
            with self.subTest(field=field):
                self.assertIn(field, schema)

    def test_raw_pairing_column_is_persisted_not_transient(self) -> None:
        photo = (self.domain_root / "Photo.swift").read_text(encoding="utf-8")
        declaration = re.search(
            r"((?:@\w+[^\n]*\n\s*)*)var rawFileURL: URL\?", photo
        )
        self.assertIsNotNone(declaration, "Photo.rawFileURL must stay declared")
        self.assertNotIn("@Transient", declaration.group(1))

    def test_domain_models_keep_spotlight_attributes_out(self) -> None:
        # 2026-12-01: @Attribute(.spotlight) made Core Data's Spotlight
        # reindexing race temporary ModelContainers and crash the CI unit-test
        # host (EXC_BAD_ACCESS in NSCoreDataCoreSpotlightDelegate). The query
        # indexes moved to SwiftData's #Index macro, which is plain SQLite
        # metadata and does not change entity checksums.
        domain_sources = {
            path.name: path.read_text(encoding="utf-8")
            for path in self.domain_root.glob("*.swift")
        }
        for name, source in domain_sources.items():
            with self.subTest(file=name):
                self.assertNotIn("@Attribute(.spotlight)", source)
        self.assertIn("#Index<Photo>(", domain_sources["Photo.swift"])
        self.assertIn("#Index<PhotoMetadata>(", domain_sources["PhotoMetadata.swift"])

    def version_block(self, schema: str, version: str) -> str:
        match = re.search(
            rf"enum ImageGallerySchema{version}: VersionedSchema \{{(.*?)\n\}}",
            schema,
            re.DOTALL,
        )
        self.assertIsNotNone(match, f"ImageGallerySchema{version} declaration missing")
        return match.group(1)


class BlockingWorkIsolationContractTests(unittest.TestCase):
    def test_backup_snapshot_blocking_retry_stays_off_main_actor(self) -> None:
        repo = REPO_ROOT
        package_io = (
            repo / "ImageGallery/Services/Library/Backup/LibraryBackupService+PackageIO.swift"
        ).read_text(encoding="utf-8")
        self.assertNotIn("@MainActor", package_io)
        self.assertIn("Thread.sleep", package_io)
        self.assertIn("off the main actor", package_io)

        coordinator = (
            repo / "ImageGallery/Scenes/Settings/LibraryMaintenanceCoordinator.swift"
        ).read_text(encoding="utf-8")
        detached = coordinator.index("Task.detached")
        call = coordinator.index("LibraryBackupService.createBackup")
        self.assertLess(detached, call)


if __name__ == "__main__":
    unittest.main()