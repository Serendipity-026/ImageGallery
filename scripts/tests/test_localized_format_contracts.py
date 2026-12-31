"""Contracts for `String(format: Copy.*, ...)` call sites.

Foundation's `String(format:)` takes `CVarArg`, so the compiler accepts any
argument for any placeholder. Handing an `Int` to `%@` makes CFStringAppendFormat
dereference the integer as an object pointer and the process dies with
EXC_BAD_ACCESS — which is how the install sheet took the app down on its first
render. Nothing about that mistake is visible at compile time, so it is checked
here instead: placeholder count must match argument count, and `%@` may only be
fed an expression that is unambiguously a string.
"""

from __future__ import annotations

import json
import re
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SOURCE_ROOT = REPO_ROOT / "ImageGallery"
CATALOG = SOURCE_ROOT / "Localizable.xcstrings"

# `String(format: Copy.SomeArea.someKey, first, second)` or the unqualified
# `Copy.someKey` form. The argument list is scanned by paren depth rather than
# by regex so a nested call cannot truncate it.
CALL_MARKER = "String(format: Copy."
PLACEHOLDER_PATTERN = re.compile(r"%(?:(\d+)\$)?([@dilsuxXfgeEGcCsp])")

STRING_SPECIFIERS = {"@"}
NUMERIC_SPECIFIERS = {"d", "i", "l", "u", "x", "X", "f", "g", "e", "E", "G"}

# Members that are unambiguously String or Int. Anything else is `unknown` and
# therefore cannot be fed to `%@` without a cast or a local of known type.
STRING_MEMBERS = {
    "path",
    "lastPathComponent",
    "displayName",
    "sourceHost",
    "localizedDescription",
    "absoluteString",
    "host",
    "name",
}
NUMERIC_MEMBERS = {"count", "length", "index", "size", "width", "height"}


def load_catalog() -> dict:
    return json.loads(CATALOG.read_text(encoding="utf-8"))["strings"]


def catalog_values(entry: dict) -> dict[str, str]:
    values = {}
    for locale, payload in entry.get("localizations", {}).items():
        unit = payload.get("stringUnit")
        if unit:
            values[locale] = unit["value"]
    return values


def iter_format_calls(source: str):
    """Yields (key, argument_text, line_number) for every String(format:) call."""
    index = 0
    while True:
        start = source.find(CALL_MARKER, index)
        if start < 0:
            return
        key_match = re.match(r"((?:\w+\.)*)(\w+)", source[start + len(CALL_MARKER):])
        if key_match is None:
            index = start + len(CALL_MARKER)
            continue
        key = key_match.group(2)
        after_key = start + len(CALL_MARKER) + key_match.end()
        separator = re.match(r"\s*,\s*", source[after_key:])
        if separator is None:
            index = after_key
            continue

        open_paren = start + len("String(") - 1
        depth, cursor = 0, open_paren
        while cursor < len(source):
            if source[cursor] == "(":
                depth += 1
            elif source[cursor] == ")":
                depth -= 1
                if depth == 0:
                    break
            cursor += 1
        if depth != 0:
            return

        arguments = source[after_key + separator.end():cursor]
        yield key, arguments, source.count("\n", 0, start) + 1
        index = cursor + 1



def split_arguments(fragment: str) -> list[str]:
    """Splits a call's argument list on top-level commas only."""
    parts, depth, current = [], 0, []
    for character in fragment:
        if character in "([{":
            depth += 1
        elif character in ")]}":
            depth -= 1
        if character == "," and depth == 0:
            parts.append("".join(current).strip())
            current = []
        else:
            current.append(character)
    tail = "".join(current).strip()
    if tail:
        parts.append(tail)
    return parts


def declared_type(source: str, name: str) -> str | None:
    patterns = (
        rf"(?:let|var)\s+{re.escape(name)}\s*:\s*(String|Int|Double)\b",
        rf"\(\s*{re.escape(name)}\s*:\s*(String|Int|Double)\b",
        rf",\s*{re.escape(name)}\s*:\s*(String|Int|Double)\b",
    )
    for pattern in patterns:
        match = re.search(pattern, source)
        if match:
            return match.group(1)
    return None


def argument_kind(argument: str, source: str) -> str:
    """`string`, `number`, or `unknown` — unknown arguments are not judged."""
    if re.fullmatch(r'"(?:[^"\\]|\\.)*"', argument):
        return "string"
    if re.fullmatch(r"-?\d+(?:\.\d+)?", argument):
        return "number"
    if re.fullmatch(r"[A-Za-z_]\w*", argument):
        declared = declared_type(source, argument)
        if declared == "String":
            return "string"
        if declared in ("Int", "Double"):
            return "number"
        # A bare identifier with no visible declaration is not provably a string,
        # so it falls under the `%@` ban below.
        return "unknown"
    member = re.fullmatch(r"(?:[A-Za-z_]\w*)(?:\??\.\w+)+", argument)
    if member is not None:
        name = argument.rsplit(".", 1)[1]
        if name in STRING_MEMBERS:
            return "string"
        if name in NUMERIC_MEMBERS:
            return "number"
    return "unknown"


def analyze(source: str, catalog: dict, path: str = "<memory>") -> list[str]:
    """Returns human-readable violations for one Swift source file."""
    issues: list[str] = []
    for key, argument_text, line in iter_format_calls(source):
        entry = catalog.get(key)
        if entry is None:
            issues.append(f"{path}:{line} {key}: 目录中不存在这个键")
            continue

        arguments = split_arguments(argument_text)
        for locale, value in catalog_values(entry).items():
            placeholders = PLACEHOLDER_PATTERN.findall(value)
            if len(placeholders) != len(arguments):
                issues.append(
                    f"{path}:{line} {key} ({locale}): {len(placeholders)} 个占位符对应 {len(arguments)} 个实参"
                )
                continue
            for (_, specifier), argument in zip(placeholders, arguments):
                if specifier in STRING_SPECIFIERS:
                    kind = argument_kind(argument, source)
                    if kind == "number":
                        issues.append(
                            f"{path}:{line} {key} ({locale}): %@ 收到数值实参 `{argument}`，运行时会崩溃"
                        )
                    elif kind == "unknown":
                        issues.append(
                            f"{path}:{line} {key} ({locale}): %@ 的实参 `{argument}` 不是可判定为字符串的表达式"
                        )
                elif specifier in NUMERIC_SPECIFIERS:
                    if argument_kind(argument, source) == "string":
                        issues.append(
                            f"{path}:{line} {key} ({locale}): 数值占位符收到字符串实参 `{argument}`"
                        )
    return issues


class LocalizedFormatContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.catalog = load_catalog()

    def test_every_call_site_formats_safely(self) -> None:
        issues: list[str] = []
        sources = sorted(SOURCE_ROOT.rglob("*.swift"))
        self.assertTrue(sources, "没有找到 Swift 源文件")
        for path in sources:
            issues.extend(analyze(path.read_text(encoding="utf-8"), self.catalog, str(path.relative_to(REPO_ROOT))))
        self.assertEqual(issues, [], msg="格式化调用不安全:\n" + "\n".join(issues))

    def test_detects_string_placeholder_for_a_bare_identifier(self) -> None:
        # The regression this file exists for: `%ld` was `%@` while the argument
        # was an Int, and the sheet crashed the moment it rendered.
        catalog = {
            "demoKey": {
                "localizations": {
                    "zh-Hans": {"stringUnit": {"state": "translated", "value": "还有 %@ 个步骤"}},
                    "en": {"stringUnit": {"state": "translated", "value": "%@ steps left"}},
                }
            }
        }
        source = 'func f(count: Int) { _ = String(format: Copy.demoKey, count) }'
        issues = analyze(source, catalog)
        self.assertEqual(len(issues), 2, msg=str(issues))
        self.assertIn("运行时会崩溃", issues[0])

    def test_accepts_numeric_placeholder_for_the_same_argument(self) -> None:
        catalog = {
            "demoKey": {"localizations": {"zh-Hans": {"stringUnit": {"state": "translated", "value": "还有 %ld 个步骤"}}}}
        }
        source = "func f(count: Int) { _ = String(format: Copy.demoKey, count) }"
        self.assertEqual(analyze(source, catalog), [])

    def test_accepts_string_arguments_for_a_percent_at(self) -> None:
        catalog = {
            "demoKey": {"localizations": {"en": {"stringUnit": {"state": "translated", "value": "Saved %@"}}}}
        }
        source = 'func f(batch: Batch) { _ = String(format: Copy.demoKey, batch.sourceHost) }'
        self.assertEqual(analyze(source, catalog), [])

    def test_flags_a_placeholder_count_mismatch(self) -> None:
        catalog = {
            "demoKey": {"localizations": {"en": {"stringUnit": {"state": "translated", "value": "%@ and %@"}}}}
        }
        source = 'func f(a: String) { _ = String(format: Copy.demoKey, a) }'
        issues = analyze(source, catalog)
        self.assertTrue(any("个占位符" in issue for issue in issues), msg=str(issues))

    def test_flags_a_key_missing_from_the_catalog(self) -> None:
        source = 'func f(a: String) { _ = String(format: Copy.notInCatalog, a) }'
        issues = analyze(source, {})
        self.assertTrue(any("目录中不存在" in issue for issue in issues), msg=str(issues))

    def test_parses_namespaced_member_paths(self) -> None:
        catalog = {
            "demoKey": {"localizations": {"en": {"stringUnit": {"state": "translated", "value": "Saved %@"}}}}
        }
        source = 'func f(batch: Batch) { _ = String(format: Copy.Action.demoKey, batch.sourceHost) }'
        self.assertEqual(analyze(source, catalog), [])

    def test_namespaced_call_sites_are_not_skipped(self) -> None:
        # The namespaced path must yield the same key, otherwise the scanner
        # would silently pass every call site after Copy gained nested types.
        catalog = {
            "movedToRecycleBin": {"localizations": {"en": {"stringUnit": {"state": "translated", "value": "Moved %@"}}}}
        }
        source = 'func f(days: Int) { _ = String(format: Copy.Action.movedToRecycleBin, days) }'
        issues = analyze(source, catalog)
        self.assertTrue(any("运行时会崩溃" in issue for issue in issues), msg=str(issues))


if __name__ == "__main__":
    unittest.main()
