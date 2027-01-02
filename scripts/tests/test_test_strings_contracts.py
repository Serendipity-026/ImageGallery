import importlib.util
import json
import re
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
EXPORT_SCRIPT = REPO_ROOT / "scripts" / "export-test-strings.py"
CATALOGUE = REPO_ROOT / "TestSupport" / "TestLocalizations.json"
TEST_SUPPORT = REPO_ROOT / "TestSupport"
PBXPROJ = REPO_ROOT / "ImageGallery.xcodeproj" / "project.pbxproj"
BASE_UI_TEST_CASE = REPO_ROOT / "ImageGalleryUITests" / "Support" / "BaseUITestCase.swift"
LANGUAGES = ("zh-Hans", "zh-Hant", "en")
TEST_COPY_CALL = re.compile(r'TestCopy\.(?:string|format)\(\s*"([^"]+)"')
TEST_SUPPORT_GROUP_ID = "7E57A0000000000000000001"
STRING_TOKEN = re.compile(r"//[^\n]*|\"(?:[^\"\\\n]|\\.)*\"")
# These tests intentionally assert several languages side by side. The disk
# browser UI test is still part of the in-progress disk-browser change.
UI_LITERAL_EXEMPTIONS = {
    "ImageGalleryUITests/Regression/Phase6VisualAndLocalizationTest.swift",
    "ImageGalleryUITests/Regression/DesignGalleryUITest.swift",
    "ImageGalleryUITests/Library/DiskBrowserUITests.swift",
}


def load_export_module():
    spec = importlib.util.spec_from_file_location("export_test_strings", EXPORT_SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


EXPORT = load_export_module()


def test_strings() -> dict:
    return json.loads(CATALOGUE.read_text(encoding="utf-8"))["strings"]


class TestStringCatalogueContractTests(unittest.TestCase):
    def test_generated_catalogue_matches_the_string_catalog(self) -> None:
        self.assertEqual(
            CATALOGUE.read_text(encoding="utf-8"),
            EXPORT.render(EXPORT.project()),
            "TestLocalizations.json is stale; run scripts/export-test-strings.py",
        )

    def test_test_copy_references_resolve_in_every_language(self) -> None:
        strings = test_strings()
        referenced: dict[str, str] = {}
        for folder in ("ImageGalleryTests", "ImageGalleryUITests"):
            for path in sorted((REPO_ROOT / folder).rglob("*.swift")):
                for key in TEST_COPY_CALL.findall(path.read_text(encoding="utf-8")):
                    referenced.setdefault(key, str(path.relative_to(REPO_ROOT)))
        self.assertGreater(len(referenced), 100)
        for key, source in sorted(referenced.items()):
            with self.subTest(key=key, source=source):
                self.assertIn(key, strings)
                for language in LANGUAGES:
                    self.assertTrue(strings[key][language].strip())

    def test_ui_tests_resolve_catalog_copy_instead_of_hardcoding_chinese(self) -> None:
        strings = test_strings()
        chinese_values = {values["zh-Hans"] for values in strings.values()}
        offenders: list[str] = []
        for path in sorted((REPO_ROOT / "ImageGalleryUITests").rglob("*.swift")):
            relative = str(path.relative_to(REPO_ROOT))
            if relative in UI_LITERAL_EXEMPTIONS:
                continue
            source = path.read_text(encoding="utf-8")
            for match in STRING_TOKEN.finditer(source):
                token = match.group(0)
                if not token.startswith('"'):
                    continue
                value = token[1:-1].replace("\\n", "\n").replace('\\"', '"')
                if value in chinese_values:
                    line = source.count("\n", 0, match.start()) + 1
                    offenders.append(f"{relative}:{line}: {value!r}")
        self.assertEqual(
            offenders,
            [],
            "Resolve expected UI copy through TestCopy.string/format instead of literal Chinese",
        )

    def test_both_test_targets_compile_the_shared_test_support_folder(self) -> None:
        pbxproj = PBXPROJ.read_text(encoding="utf-8")
        self.assertRegex(
            pbxproj,
            re.escape(TEST_SUPPORT_GROUP_ID)
            + r" /\* TestSupport \*/ = \{\s*isa = PBXFileSystemSynchronizedRootGroup;\s*path = TestSupport;",
        )
        for target in ("ImageGalleryTests", "ImageGalleryUITests"):
            block = re.search(
                rf"{target} \*/ = \{{\s*isa = PBXNativeTarget;(.*?)\n\t\t\}};",
                pbxproj,
                re.S,
            )
            self.assertIsNotNone(block, target)
            self.assertIn(TEST_SUPPORT_GROUP_ID, block.group(1), f"{target} must compile TestSupport")

    def test_test_system_copy_defines_every_case_in_every_language(self) -> None:
        source = (TEST_SUPPORT / "TestSystemCopy.swift").read_text(encoding="utf-8")
        cases = re.findall(r"^    case (\w+)$", source, re.M)
        self.assertEqual(len(cases), 6)
        for language in ("zhHans", "zhHant", "en"):
            self.assertEqual(source.count(f"case .{language}: return"), len(cases), language)

    def test_ui_test_case_launches_the_active_test_language(self) -> None:
        source = BASE_UI_TEST_CASE.read_text(encoding="utf-8")
        self.assertIn("TestLanguage.active", source)
        self.assertIn("language.appleLanguagesArgument", source)
        self.assertIn("language.appleLocale", source)
        self.assertNotIn('"-AppleLanguages", "(zh-Hans)"', source)


if __name__ == "__main__":
    unittest.main()
