#!/usr/bin/env python3
"""把 xcresult 测试结果包翻译成一行人能读的结论，并给出可判定的退出码。

用法:
    python3 scripts/summarize-xcresult.py <path.xcresult> [--label 单元测试]

退出码:
    0  测试全部通过（允许存在 skipped）
    1  有失败用例
    2  结果包不可读 / 没有测试记录（通常是 runner 没起来）
"""

from __future__ import annotations

import json
import subprocess
import sys


def xcresulttool(*args: str) -> dict:
    out = subprocess.run(
        ["xcrun", "xcresulttool", *args],
        capture_output=True,
        text=True,
    )
    if out.returncode != 0:
        raise RuntimeError(out.stderr.strip() or out.stdout.strip() or "xcresulttool failed")
    return json.loads(out.stdout)


def summary(path: str) -> dict:
    return xcresulttool("get", "test-results", "summary", "--path", path, "--compact")


def collect_failures(node: dict, found: list[tuple[str, str]]) -> None:
    """递归收集失败的用例，路径形如 Suite > Case。"""
    node_type = node.get("nodeType", "")
    name = node.get("name", "")
    result = node.get("result", "")
    if node_type in {"Test Case", "Test Case Run", "TestCase", "Repetition"} and result == "Failed":
        parent = node.get("parentName") or ""
        found.append((parent, name))
    for child in node.get("children") or []:
        collect_failures(child, found)


def failing_tests(path: str) -> list[tuple[str, str]]:
    try:
        report = xcresulttool("get", "test-results", "tests", "--path", path, "--compact")
    except RuntimeError:
        return []
    found: list[tuple[str, str]] = []
    for node in report.get("testNodes") or []:
        collect_failures(node, found)
    return found


def human_duration(seconds: float | None) -> str:
    if not seconds or seconds <= 0:
        return ""
    minutes, secs = divmod(int(round(seconds)), 60)
    if minutes >= 60:
        hours, minutes = divmod(minutes, 60)
        return f"{hours}h{minutes:02d}m{secs:02d}s"
    return f"{minutes}m{secs:02d}s"


def main(argv: list[str]) -> int:
    args = [a for a in argv[1:] if not a.startswith("--")]
    label = "测试"
    for index, arg in enumerate(argv[1:]):
        if arg == "--label" and index + 2 <= len(argv) - 1:
            label = argv[index + 2]
    if not args:
        print("用法: summarize-xcresult.py <path.xcresult> [--label 名称]", file=sys.stderr)
        return 2

    path = args[0]
    try:
        data = summary(path)
    except Exception as error:  # noqa: BLE001 - 结果包损坏时只报结论
        print(f"{label}: UNREADABLE  ({error})")
        return 2

    total = data.get("totalTestCount") or 0
    passed = data.get("passedTests") or 0
    failed = data.get("failedTests") or 0
    skipped = data.get("skippedTests") or 0
    expected = data.get("expectedFailures") or 0
    result = data.get("result") or "Unknown"
    duration = human_duration((data.get("finishTime") or 0) - (data.get("startTime") or 0))

    if total == 0:
        print(f"{label}: EMPTY  (结果包里没有测试记录，runner 可能未启动)")
        return 2

    verdict = "PASS" if result == "Passed" and failed == 0 else "FAIL"
    bits = [f"total={total}", f"passed={passed}", f"failed={failed}", f"skipped={skipped}"]
    if expected:
        bits.append(f"expectedFailures={expected}")
    if duration:
        bits.append(duration)
    print(f"{label}: {verdict}  " + " ".join(bits))
    print(f"  result bundle: {path}")

    if verdict == "FAIL":
        failures = failing_tests(path)
        if failures:
            print(f"  失败用例 {len(failures)} 个:")
            for suite, name in failures[:40]:
                print(f"    - {suite}.{name}" if suite else f"    - {name}")
            if len(failures) > 40:
                print(f"    … 另有 {len(failures) - 40} 个未列出")
        else:
            print("  （未取到失败用例明细，请直接打开结果包查看）")
        return 1

    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
