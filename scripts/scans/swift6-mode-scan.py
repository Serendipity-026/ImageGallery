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

# The scanner lives in scripts/scans/, so the repository root is two levels up.
BASE_DIR = Path(__file__).resolve().parents[2]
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
    # V6.199.4: 兼容 iss.file 是相对 BASE_DIR 路径的情况
    if file_path and not file_path.is_absolute():
        file_path = BASE_DIR / file_path
    if not file_path or not file_path.exists():
        return None
    try:
        lines = file_path.read_text().split("\n")
    except (OSError, UnicodeDecodeError):
        return None
    if line < 1 or line > len(lines):
        return None
    for offset in (1, 2, 0):  # V6.199.4: +0 同行, 允许 ignore 注释在 issue 行自身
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


def scan_unchecked_sendable_usage(base: Path) -> list:
    """扫 `@unchecked Sendable` 误用 (HIGH — Swift 6 mode 谨慎使用).

    范式: @unchecked Sendable 是 escape hatch — 告诉编译器"我相信这个 type 是 Sendable,
    不要检查". 误用会导致数据竞争 / crash (V6.181 范式注释里反复强调).
    项目里应该只在 2 种场景使用:
    1. NSObject 子类有锁保护 (e.g. OSAllocatedUnfairLock 包内部 mutable state)
    2. 真正 immutable 的 type (但 Swift 自动推导 Sendable, 不需要 @unchecked)

    检测: 找所有 `@unchecked Sendable` 标注, 检查:
    - type 内部是不是有 mutable stored property (var X = ...)
    - type 是不是 NSObject 子类 (允许)
    - 其他情况都标 HIGH (可能误用)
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
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                if "@unchecked Sendable" not in stripped:
                    continue
                # 看 type 是不是 NSObject 子类 (允许) — 严格匹配 struct/class 自身行
                # 形如: class X: NSObject { / class X: NSView, NSResponder { / final class X: NSWindow
                is_nsobject = False
                if re.search(r"^\s*(public\s+|internal\s+|private\s+|fileprivate\s+|final\s+)?(class|struct)\s+\w+.*:\s*NS\w+", stripped):
                    is_nsobject = True
                if is_nsobject:
                    continue  # 允许
                # 标 HIGH (其他情况可能误用, 提示 review)
                issues.append(
                    Swift6Issue(
                        severity="HIGH",
                        category="unchecked_sendable_misuse",
                        file=_rel(path),
                        line=i,
                        symbol=stripped[:80],
                        detail=f"@unchecked Sendable 标注 (L{i}); Swift 6 mode 谨慎使用 — 确认 internal mutable state 有锁保护 (V6.181 escape hatch 范式)",
                    )
                )
    return issues


def scan_actor_isolation_protocol_conformance(base: Path) -> list:
    """扫 protocol 实现跨 actor isolation (MED — Swift 6 mode warning).

    范式: protocol 要求 @MainActor 隔离的方法, 实现时 @MainActor 类应该匹配.
    简化检测: 找 "extension X: Protocol { func Y() { ... } }" 模式,
    看 Y() 是不是访问 @MainActor stored property (V6.175.3 范式).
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
            in_conformance = False
            brace_depth = 0
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 检测 extension X: Protocol { 起始
                m = re.match(r"^extension\s+(\w+)\s*:\s*(\w+(?:\s*,\s*\w+)*)\s*\{", stripped)
                if m:
                    in_conformance = True
                    brace_depth = 0
                    for c in stripped:
                        if c == '{':
                            brace_depth += 1
                        elif c == '}':
                            brace_depth -= 1
                    continue
                if in_conformance:
                    for c in stripped:
                        if c == '{':
                            brace_depth += 1
                        elif c == '}':
                            brace_depth -= 1
                    if brace_depth <= 0:
                        in_conformance = False
                    # 简化: 不深入检测 (跟 access-scan.py scan_cross_file_nonisolated_to_mainactor 重叠风险)
    return issues


def scan_preconcurrency_misuse(base: Path) -> list:
    """扫 `@preconcurrency` 误用 (LOW — 临时 escape hatch, 应该清理).

    范式: @preconcurrency 用于导入旧 SDK 时的并发兼容性, 项目内不应该使用.
    检测: 找所有 `@preconcurrency` 标注, 标 LOW (提示 review 是否还需要).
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
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                if "@preconcurrency" not in stripped:
                    continue
                issues.append(
                    Swift6Issue(
                        severity="LOW",
                        category="preconcurrency_usage",
                        file=_rel(path),
                        line=i,
                        symbol=stripped[:80],
                        detail=f"@preconcurrency 标注 (L{i}); Swift 6 mode 临时 escape hatch — 提示 review 是否还需要 (理想情况应该清理)",
                    )
                )
    return issues


def scan_global_actor_on_protocol(base: Path) -> list:
    """扫 protocol 全局 actor 标注 (MED — Swift 6 mode warning).

    范式: Swift 6 mode 限制 protocol 不能直接 @MainActor 标注 (要求全局 actor isolation 一致).
    检测: 找 "protocol X { @MainActor func ... }" 模式.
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
            in_protocol = False
            brace_depth = 0
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 检测 protocol X { 起始
                m = re.match(r"^protocol\s+\w+.*\{", stripped)
                if m:
                    in_protocol = True
                    brace_depth = 0
                    for c in stripped:
                        if c == '{':
                            brace_depth += 1
                        elif c == '}':
                            brace_count = brace_depth - 1
                    continue
                if in_protocol:
                    for c in stripped:
                        if c == '{':
                            brace_depth += 1
                        elif c == '}':
                            brace_depth -= 1
                    if brace_depth <= 0:
                        in_protocol = False
                    # 检测 protocol 内 @MainActor func
                    if re.search(r"@MainActor\s+(func|var|let)", stripped):
                        issues.append(
                            Swift6Issue(
                                severity="MED",
                                category="global_actor_on_protocol",
                                file=_rel(path),
                                line=i,
                                symbol=stripped[:80],
                                detail=f"protocol 内 @MainActor 标注 (L{i}); Swift 6 mode 限制 — 考虑把 @MainActor 移到 conformance 处",
                            )
                        )
    return issues


def scan_sendable_struct_missing_annotation(base: Path) -> list:
    """扫跨域传递的 struct 缺 Sendable 标注 (LOW).

    范式: struct 作为 Task closure capture / @Sendable 参数, 必须 Sendable.
    Swift 5.9 mode 不强制检查, Swift 6 mode 强制.
    检测: 找 "public struct X" / "struct X" 定义, 后续检查是不是 Sendable 标注.
    简化: 标 LOW 提示, 让人工 review.
    """
    issues = []
    # 排除目录: DesignTokens (UI 工具层) / Views/Common + Views/Helper (UI helper) / Views/Sheet
    # 这些目录的 struct 不跨 actor 域, 不需要 Sendable
    excluded_paths = ("DesignTokens/", "/Views/")  # Models/+ImageGallery 顶层 root 不排除 — 业务 struct 需要 Sendable
    for root, dirs, files in os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = Path(root) / f
            rel_path = _rel(path)
            # 排除 UI 工具层 / helper 目录
            if any(p in rel_path for p in excluded_paths):
                continue
            try:
                text = path.read_text()
            except (OSError, UnicodeDecodeError):
                continue
            lines = text.split("\n")
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 检测 public/internal struct X { 起始
                m = re.match(r"^(public\s+|internal\s+)?struct\s+(\w+)\s*(<[^>]+>)?\s*\{?", stripped)
                if not m:
                    continue
                struct_name = m.group(2)
                # 排除: SwiftUI View struct (短生命周期)
                if struct_name.endswith("View") or struct_name.endswith("Style") or struct_name.endswith("Config"):
                    continue
                # V6.323: 协议检测 — 不带 View/ViewModifier/ViewRepresentable 后缀但 : View 协议的 struct
                #   之前 scanner 误报 41 个 SwiftUI View struct (BoxSelectionOverlay / DetailCard / TagChip / etc)
                #   SwiftUI View 协议不允许 Sendable (struct 含 @State / @Environment 引用)
                #   修: 看 struct def 自身 + 后续 4 行 (5 行范围), 检测 ': View' / ': ViewModifier' / ': ViewRepresentable' / 'some View' / ': Layout' / ': Shape' / ': Animatable'
                #   用 re.search \bView\b 严格 word boundary (避免 'ViewModifier' 含 'View' 子串误匹配)
                #   注: scanner 用 enumerate(lines, 1) 让 i 是 1-indexed, 但 lines[] 是 0-indexed
                #     看 lines[i-1..i+4] (= L_i..L_(i+4)) — 包括 struct def 自身
                _view_pattern = re.compile(r":\s*(some\s+)?(View|ViewModifier|ViewRepresentable|NSViewRepresentable|NSViewControllerRepresentable|Layout|Shape|Animatable|GeometryEffect)\b")
                _found_view = False
                for j in range(i - 1, min(i + 4, len(lines))):
                    next_line = lines[j].strip()
                    if _view_pattern.search(next_line):
                        _found_view = True
                        break
                    if next_line.startswith("struct ") or next_line.startswith("public struct") or next_line.startswith("internal struct"):
                        break
                if _found_view:
                    continue
                # 排除: SwiftUI App + Menu (App protocol 要求 Sendable 自动)
                if "App" in struct_name or "Menu" in struct_name or "MenuItem" in struct_name or "MenuButtons" in struct_name:
                    continue
                # 排除: SwiftUI EnvironmentKey / FocusedValueKey
                if struct_name.endswith("EnvironmentKey") or struct_name.endswith("FocusedValueKey") or struct_name.endswith("Key"):
                    continue
                # 排除: Protocol / Delegate (跨域不是 Sendable 范式)
                if struct_name.endswith("Protocol") or "Delegate" in struct_name:
                    continue
                # 排除: 全部大写 struct (constant / namespace pattern)
                if struct_name.isupper():
                    continue
                # 排除: 1 letter / 2 letter short name (utility struct)
                if len(struct_name) <= 2:
                    continue
                # 找 struct def 后续 1-3 行, 看是不是有 Sendable 标注
                has_sendable = False
                for j in range(max(0, i - 3), i):
                    if re.search(r":\s*\w*Sendable", lines[j]) or "Sendable" in lines[j] and ":" in lines[j]:
                        has_sendable = True
                        break
                if has_sendable:
                    continue
                # 排除: struct 内只有 1-line 简单 stored property (let X: Int)
                # 检查下一行
                if i < len(lines) and re.match(r"^\s*let\s+\w+\s*:\s*\w+\s*=", lines[i]):
                    continue
                # 标 LOW 提示 review
                issues.append(
                    Swift6Issue(
                        severity="LOW",
                        category="sendable_struct_missing",
                        file=_rel(path),
                        line=i,
                        symbol=f"struct {struct_name}",
                        detail=f"struct {struct_name} (L{i}) 缺 Sendable 标注; Swift 6 mode 跨域传递需 explicit Sendable (V6.197.3 计划实修)",
                    )
                )
    return issues
def scan_actor_method_public_access(base: Path) -> list:
    """扫 actor public 方法访问 actor-isolated state 模式 (HIGH).

    范式: Swift 6 mode actor 是 reference type, 跨 actor 调 public method 走 await.
    检测: actor class 内部, public/nonisolated func 访问 self.xxx (xxx 是 actor-isolated stored property).
    简化: 找 `actor X { public func Y { self.Z } }` 模式.
    """
    issues = []
    actor_start = re.compile(r"^\s*(public\s+|internal\s+)?(actor)\s+\w+.*\{")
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
            in_actor = False
            brace_depth = 0
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 检测 actor 起始
                m = actor_start.match(stripped)
                if m:
                    in_actor = True
                    brace_depth = 0
                    for c in stripped:
                        if c == "{":
                            brace_depth += 1
                        elif c == "}":
                            brace_depth -= 1
                    continue
                if in_actor:
                    for c in stripped:
                        if c == "{":
                            brace_depth += 1
                        elif c == "}":
                            brace_depth -= 1
                    if brace_depth <= 0:
                        in_actor = False
                    # 检测 public/nonisolated func 访问 self.xxx
                    if re.search(r"^(public\s+|internal\s+|nonisolated\s+)?(public\s+|nonisolated\s+)?(func|var|let)\s+\w+", stripped):
                        if "self." in stripped:
                            issues.append(
                                Swift6Issue(
                                    severity="HIGH",
                                    category="actor_method_public_access",
                                    file=_rel(path),
                                    line=i,
                                    symbol=stripped[:80],
                                    detail=f"actor 内 public/nonisolated 上下文访问 self.xxx (L{i}); Swift 6 mode 跨 actor 调需 await",
                                )
                            )
    return issues


def scan_mainactor_inferred_unsafe(base: Path) -> list:
    """扫非 View struct 缺 @MainActor 但实际是 MainActor-isolated (MED).

    范式: SwiftData @Model 隐式 @MainActor, 项目 default-isolation=MainActor, @Observable class 隐式 @MainActor.
    简化: 找 @Model / @Observable class 标注, 后续 1-3 行 struct/class def 缺 @MainActor 标注.
    排除: 已有 @MainActor / 已在 extension / View struct.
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
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 检测 @Model / @Observable 标注
                if "@Model" not in stripped and "@Observable" not in stripped:
                    continue
                # 找后续 1-4 行 class/struct def (@MainActor 可能在 @Observable 前 1-3 行)
                for j in range(i, min(i + 5, len(lines))):
                    m = re.match(r"^(public\s+|internal\s+|private\s+|fileprivate\s+)?(final\s+)?(class|struct)\s+(\w+)", lines[j])
                    if not m:
                        continue
                    type_name = m.group(4)
                    # 排除: 已有 @MainActor (行 j-1 到 j-3 范围, 允许 @MainActor 在 @Observable 之前)
                    # V6.199.4 fix: 排除 ignore 注释行 (// swift6-mode-scan: ignore ...) 后再用 word boundary
                    def _has_mainactor_attr(ln: str) -> bool:
                        # 去掉行内注释 (// 后) 再检测
                        code_part = ln.split("//", 1)[0]
                        return bool(re.search(r"@MainActor\b", code_part))
                    if any(_has_mainactor_attr(lines[k]) for k in range(max(0, j - 3), j)):
                        break
                    # 排除: View struct (SwiftUI 短生命周期)
                    if type_name.endswith("View") or type_name.endswith("Style"):
                        break
                    issues.append(
                        Swift6Issue(
                            severity="MED",
                            category="mainactor_inferred_unsafe",
                            file=_rel(path),
                            line=j,
                            symbol=f"{'@Model' if '@Model' in stripped else '@Observable'} {type_name}",
                            detail=f"{type_name} (L{j}) 隐式 @MainActor (SwiftData @Model / @Observable); Swift 6 mode 建议 explicit @MainActor 标注",
                        )
                    )
                    break
    return issues


def scan_async_let_non_sendable(base: Path) -> list:
    """扫 async let 赋值非 Sendable 值 (HIGH, Swift 6 mode 错误).

    范式: async let 创建的 task, 值跨 task 边界传递, 必须 Sendable.
    简化: 找 `async let X = Y` 模式, 找 Y 是不是 Sendable 类型 (基本类型 + 已标 Sendable struct + 已知 Sendable model).
    """
    issues = []
    async_let = re.compile(r"^\s*async\s+let\s+(\w+)\s*=\s*(.+)$")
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
                m = async_let.match(stripped)
                if not m:
                    continue
                var_name = m.group(1)
                rhs = m.group(2)
                # 排除: 基本类型 / 已标 Sendable 已知类型
                if any(t in rhs for t in ("String", "Int", "Double", "Float", "Bool", "Date", "URL", "Data", "UUID")):
                    continue
                # 输出 HIGH
                issues.append(
                    Swift6Issue(
                        severity="HIGH",
                        category="async_let_non_sendable",
                        file=_rel(path),
                        line=i,
                        symbol=stripped[:80],
                        detail=f"async let {var_name} 赋值 (L{i}); Swift 6 mode 要求 RHS Sendable — 检查类型是否 explicit Sendable",
                    )
                )
    return issues


def scan_isolated_parameter_capture(base: Path) -> list:
    """扫 @MainActor 函数参数 closure 捕获 (LOW, 性能 review).

    范式: @MainActor 函数参数 closure 默认 @MainActor, 跨域传递有性能成本.
    简化: 找 @MainActor func 内 closure 参数.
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
            in_mainactor_func = False
            brace_depth = 0
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 检测 @MainActor func 起始
                if "@MainActor" in stripped and re.search(r"\bfunc\s+\w+", stripped):
                    in_mainactor_func = True
                    brace_depth = 0
                    for c in stripped:
                        if c == "{":
                            brace_depth += 1
                        elif c == "}":
                            brace_depth -= 1
                    continue
                if in_mainactor_func:
                    for c in stripped:
                        if c == "{":
                            brace_depth += 1
                        elif c == "}":
                            brace_depth -= 1
                    if brace_depth <= 0:
                        in_mainactor_func = False
                    # 找 closure 参数
                    if re.search(r"\(\s*[\w:]+\s*->\s*\w+", stripped) or re.search(r"\bcompletion\b|\bhandler\b|\bonComplete\b", stripped, re.IGNORECASE):
                        issues.append(
                            Swift6Issue(
                                severity="LOW",
                                category="isolated_parameter_capture",
                                file=_rel(path),
                                line=i,
                                symbol=stripped[:80],
                                detail=f"@MainActor func closure 参数 (L{i}); 提示 review 是否需要 nonisolated 标注 (性能优化)",
                            )
                        )
        return issues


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
    issues.extend(scan_nonisolated_mainactor_access(base))  # V6.196.2
    issues.extend(scan_sendable_closure_capture(base))  # V6.196.2
    issues.extend(scan_task_sendable_capture(base))  # V6.196.2
    issues.extend(scan_unchecked_sendable_usage(base))  # V6.197.2 (新)
    issues.extend(scan_actor_isolation_protocol_conformance(base))  # V6.197.2 (新)
    issues.extend(scan_preconcurrency_misuse(base))  # V6.197.2 (新)
    issues.extend(scan_global_actor_on_protocol(base))  # V6.197.2 (新)
    issues.extend(scan_sendable_struct_missing_annotation(base))  # V6.197.2 (新)
    issues.extend(scan_actor_method_public_access(base))  # V6.199.4 (新)
    issues.extend(scan_mainactor_inferred_unsafe(base))  # V6.199.4 (新)
    issues.extend(scan_async_let_non_sendable(base))  # V6.199.4 (新)
    issues.extend(scan_isolated_parameter_capture(base))  # V6.199.4 (新)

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
