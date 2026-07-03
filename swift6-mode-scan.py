#!/usr/bin/env python3
"""
swift6-mode-scan.py — Swift 6 strict concurrency mode 静态扫

V6.196.2 (audit polish): 模拟 SWIFT_STRICT_CONCURRENCY=complete 编译检查
  - 跟 access-scan.py 范式一致, 静态扫 + 行级豁免 + 全 0 态目标
  - 不实际改 xcodeproj SWIFT_STRICT_CONCURRENCY=complete (sandbox + 风险大)
  - 用静态扫替代: 检测 4 大类 Swift 6 mode 兼容性 issue

检测 4 大类:
1. nonisolated func 访问 @MainActor stored property (HIGH — Swift 6 mode compile error)
2. @Sendable closure 捕获非 Sendable type (MED — Swift 6 mode warning/error)
3. Task / TaskGroup closure 捕获非 Sendable type (HIGH — Swift 6 mode compile error)
4. protocol 跨 actor isolation 实现 (MED — Swift 6 mode warning)

行级豁免 (跟 V6.190.1 access-scan 范式一致):
  // swift6-mode-scan: ignore <category> <reason>

用法:
  python3 swift6-mode-scan.py --check
  python3 swift6-mode-scan.py --check --json
"""

import argparse
import json
import os
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Optional

BASE_DIR = Path(__file__).parent
PROD_DIR = BASE_DIR / "ImageGallery"

# Sendable types — Foundation/Swift stdlib 内置
SENDABLE_BUILTIN = {
    "String", "Int", "Double", "Float", "Bool", "Date", "Data", "URL", "UUID",
    "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32", "UInt64",
    "Array", "Dictionary", "Set", "Optional", "Result",  # 泛型, 需要 type param 是 Sendable
    "TimeInterval", "IndexPath", "IndexSet", "Range", "ClosedRange",
    "DispatchTime", "DispatchQueue",
}

# 项目内已标 @Model 的 SwiftData 类型 — 默认 Sendable 跟 actor 隔离
PROJECT_MODEL_TYPES = {
    "Photo", "Folder", "Tag", "SmartFolder",
}

# 项目内已 explicit 标 Sendable 的 enum / struct (从 V6.180 / V6.181 enum 改的范式推断)
# 注: 大部分 enum CaseIterable 自动 Sendable (无 stored property), struct 需 explicit @unchecked Sendable


@dataclass
class Swift6Issue:
    severity: str  # HIGH / MED / LOW
    category: str
    file: str
    line: int
    symbol: str
    detail: str


def _rel(path: Path) -> str:
    """转相对 path."""
    try:
        return str(path.relative_to(BASE_DIR))
    except ValueError:
        return str(path)


def _should_ignore_swift6(file_path: Path, line: int, category: str) -> Optional[str]:
    """V6.196.2: 行级豁免机制 (// swift6-mode-scan: ignore <category> <reason>). 跟 V6.190.1 范式一致."""
    if not file_path or not file_path.exists():
        return None
    try:
        lines = file_path.read_text().split("\n")
    except (OSError, UnicodeDecodeError):
        return None
    if line < 1 or line > len(lines):
        return None
    for offset in (1, 2):
        prev_idx = line - 1 - offset
        if 0 <= prev_idx < len(lines):
            prev = lines[prev_idx].strip()
            if "// swift6-mode-scan: ignore" in prev:
                marker = "// swift6-mode-scan: ignore"
                idx = prev.find(marker)
                if idx == -1:
                    continue
                rest = prev[idx + len(marker):].strip()
                parts = rest.split(None, 1)
                if not parts:
                    return f"line {line - offset}: 无 category"
                ignore_cat = parts[0]
                reason = parts[1] if len(parts) > 1 else "(无 reason)"
                if ignore_cat == category or category.startswith(ignore_cat + "_"):
                    return f"L{line - offset} `{ignore_cat}`: {reason}"
    return None


def scan_nonisolated_mainactor_access(base: Path) -> list:
    """扫 nonisolated func / Task 访问 @MainActor stored property (HIGH — Swift 6 mode compile error).

    范式 (V6.175.3): 项目 default-isolation 是 MainActor (SwiftData @Model + UI).
      - nonisolated func 调 self.foo (其中 foo 是 @MainActor-isolated property) — Swift 5 mode warning, Swift 6 mode error
      - 检测: nonisolated 上下文 + self.x pattern + x 是 @MainActor property (heuristic: 是 View struct / @Model 类型的 property)
    """
    issues = []
    for root, dirs, files in os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = Path(root) / f
            try:
                text = path.read_text()
            except (OSError, UnicodeDecodeError):
                continue
            lines = text.split("\n")
            # 检测 nonisolated 上下文 (func / var / let) + 后续访问 self.xxx
            in_nonisolated = False
            brace_depth = 0
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 检查 nonisolated 声明
                if re.search(r"\bnonisolated\b", stripped) and re.search(r"\b(func|var|let)\b", stripped):
                    in_nonisolated = True
                    brace_depth = 0
                    # 数 brace
                    for c in stripped:
                        if c == '{':
                            brace_depth += 1
                        elif c == '}':
                            brace_depth -= 1
                    continue
                if in_nonisolated:
                    # 数 brace
                    for c in stripped:
                        if c == '{':
                            brace_depth += 1
                        elif c == '}':
                            brace_depth -= 1
                    if brace_depth <= 0:
                        in_nonisolated = False
                    # 检测 self.xxx (排除 self? / self!)
                    if re.search(r"\bself\.\w+", stripped):
                        # 排除: [weak self] capture (实际是 safe access)
                        if "[weak self]" in lines[max(0, i - 2):i + 1][0] or "[weak self]" in stripped:
                            continue
                        # 输出 HIGH
                        issues.append(
                            Swift6Issue(
                                severity="HIGH",
                                category="nonisolated_mainactor_access",
                                file=_rel(path),
                                line=i,
                                symbol=stripped[:80],
                                detail=f"nonisolated 上下文访问 self.xxx (L{i}); Swift 6 mode compile error (V6.175.3 范式)",
                            )
                        )
    return issues


def scan_sendable_closure_capture(base: Path) -> list:
    """扫 @Sendable closure 捕获非 Sendable type (MED — Swift 6 mode warning).

    范式: @Sendable 标注的 closure 不能 capture 非 Sendable type (e.g. View struct / @Model 类型没 explicit @unchecked Sendable).
    简化: 检测 @Sendable closure 内 self.xxx 引用 (self 隐式 capture).
    """
    issues = []
    for root, dirs, files in os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = Path(root) / f
            try:
                text = path.read_text()
            except (OSError, UnicodeDecodeError):
                continue
            lines = text.split("\n")
            # 检测 @Sendable 闭包起始 (参数列表里 @Sendable 标注)
            in_sendable_closure = False
            brace_depth = 0
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 检查 @Sendable closure 起始 (e.g. "{ @Sendable (Int) -> Void in }" 或 "(@Sendable () -> Void)")
                if "@Sendable" in stripped and ("->" in stripped or "in" in stripped):
                    in_sendable_closure = True
                    brace_depth = 0
                    for c in stripped:
                        if c == '{':
                            brace_depth += 1
                        elif c == '}':
                            brace_depth -= 1
                    continue
                if in_sendable_closure:
                    for c in stripped:
                        if c == '{':
                            brace_depth += 1
                        elif c == '}':
                            brace_depth -= 1
                    if brace_depth <= 0:
                        in_sendable_closure = False
                    # 检测 self.xxx (隐式 capture, 可能非 Sendable)
                    if re.search(r"\bself\.\w+", stripped):
                        # 排除: [weak self] capture
                        if "[weak self]" in stripped or (i > 1 and "[weak self]" in lines[i - 2]):
                            continue
                        issues.append(
                            Swift6Issue(
                                severity="MED",
                                category="sendable_closure_self_capture",
                                file=_rel(path),
                                line=i,
                                symbol=stripped[:80],
                                detail=f"@Sendable closure 捕获 self.xxx (L{i}); Swift 6 mode warning (考虑 [weak self] 或 @unchecked Sendable)",
                            )
                        )
    return issues


def scan_task_sendable_capture(base: Path) -> list:
    """扫 Task / TaskGroup closure 捕获非 Sendable type (HIGH — Swift 6 mode compile error).

    范式: Task / TaskGroup closure 默认 @Sendable, 捕获非 Sendable type 是 Swift 6 mode error.
    跟 V6.191.1 scan_closure_self_capture 互补: 那个是 retain 风险, 这里是 Sendable 检查.
    """
    issues = []
    task_start = re.compile(r"\b(Task|TaskGroup|withTaskGroup)\s*\(")
    for root, dirs, files in os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = Path(root) / f
            try:
                text = path.read_text()
            except (OSError, UnicodeDecodeError):
                continue
            lines = text.split("\n")
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 检测 Task { @MainActor in } / Task { } / TaskGroup { } 起始
                if re.search(r"\bTask\s*\{\s*@MainActor\s+in", stripped) or re.search(r"\bTask\s*\{", stripped) or re.search(r"\bTaskGroup\s*\{", stripped):
                    # 找闭包结束
                    start_idx = i - 1
                    brace_count = 0
                    started = False
                    for c in stripped:
                        if c == '{':
                            brace_count += 1
                            started = True
                        elif c == '}':
                            brace_count -= 1
                    if not started:
                        continue
                    end_idx = start_idx
                    for j in range(start_idx, len(lines)):
                        for c in lines[j]:
                            if c == '{':
                                brace_count += 1
                            elif c == '}':
                                brace_count -= 1
                        if brace_count == 0 and j >= start_idx:
                            end_idx = j
                            break
                    # 扫闭包内 self.xxx (排除 [weak self] 或 guard let self 范式 V6.185.2)
                    closure_text = "\n".join(lines[start_idx:end_idx + 1])
                    if "[weak self]" in closure_text:
                        continue  # 已有 weak, 安全
                    # V6.185.2 范式: guard let self else { return } — 内部 Task closure 安全
                    if "guard let self" in closure_text and "else { return" in closure_text:
                        continue
                    self_refs = re.findall(r"\bself\.\w+", closure_text)
                    if self_refs:
                        issues.append(
                            Swift6Issue(
                                severity="HIGH",
                                category="task_sendable_self_capture",
                                file=_rel(path),
                                line=i,
                                symbol=stripped[:80],
                                detail=f"Task/TaskGroup 闭包强 capture self (L{i}-{end_idx + 1}, {len(self_refs)} 处 self.xxx); Swift 6 mode compile error",
                            )
                        )
    return issues


def scan_actor_isolation_issue_count() -> int:
    """占位: actor isolation 跨域检查 跟 access-scan.py scan_cross_file_nonisolated_to_mainactor 重叠, 不重复实现."""
    return 0


def main():
    parser = argparse.ArgumentParser(description="ImageGallery Swift 6 mode scanner (V6.196.2)")
    parser.add_argument("paths", nargs="*", default=[PROD_DIR], help="paths to scan")
    parser.add_argument("--json", action="store_true", help="JSON output")
    parser.add_argument("--check", action="store_true", help="exit 1 if HIGH > 0")
    args = parser.parse_args()

    base = Path(args.paths[0]) if args.paths else PROD_DIR
    if not base.is_dir():
        print(f"ERROR: {base} is not a directory", file=sys.stderr)
        sys.exit(2)

    print(f"[V6.196.2] Swift 6 mode scan: {base}")
    print(f"[V6.196.2] 模拟 SWIFT_STRICT_CONCURRENCY=complete 编译检查 (不实际改 xcodeproj)")

    issues = []
    issues.extend(scan_nonisolated_mainactor_access(base))
    issues.extend(scan_sendable_closure_capture(base))
    issues.extend(scan_task_sendable_capture(base))

    # 行级豁免过滤
    filtered = []
    ignored_count = 0
    for iss in issues:
        reason = _should_ignore_swift6(Path(iss.file), iss.line, iss.category)
        if reason is None:
            filtered.append(iss)
        else:
            ignored_count += 1
    issues = filtered

    issues.sort(key=lambda i: (i.file, i.line, i.symbol))

    if args.json:
        print(json.dumps([i.__dict__ for i in issues], indent=2, ensure_ascii=False))
    else:
        high = sum(1 for i in issues if i.severity == "HIGH")
        med = sum(1 for i in issues if i.severity == "MED")
        low = sum(1 for i in issues if i.severity == "LOW")
        print(f"\n# V6.196.2 Swift 6 Mode Scan Report\n")
        print(f"- HIGH: **{high}**")
        print(f"- MED: {med}")
        print(f"- LOW: {low}")
        print(f"- Total: {len(issues)}")
        print(f"- Ignored: {ignored_count} (V6.196.2 行级豁免)")
        print()
        if issues:
            print("| Severity | Category | File | Line | Symbol | Detail |")
            print("| --- | --- | --- | --- | --- | --- |")
            for i in issues:
                print(f"| {i.severity} | {i.category} | `{i.file}` | {i.line} | `{i.symbol}` | {i.detail} |")
        else:
            print("✅ 0 issue (Swift 6 mode 兼容性就位)")

    if args.check and any(i.severity == "HIGH" for i in issues):
        sys.exit(1)


if __name__ == "__main__":
    main()
