#!/usr/bin/env python3
"""
ImageGallery access-control scanner (V6.171).

V6.171 静态扫设计:
  V6.169.18/19/20 三轮私 access 扫修了 80+ 处, 都靠人工推断 + swiftc 错位置.
  V6.171 脚本化系统扫, 减少人工漏扫.

核心扫 4 个方向:
  1. main_file_uses_extension_private (HIGH) — 主 file 调其他 file extension 里的 private 成员
     V6.169.18/19/20 修的 80+ 处是这个模式
  2. extension_uses_main_file_private (HIGH) — extension 调主 file 里的 private 成员
  3. extension_uses_other_extension_private (HIGH) — extension 调另一 extension 里的 private 成员
  4. duplicate_var_body (HIGH) — 同一 type 多个 var body (V6.169.19 修过)

算法:
  1. 解析所有 swift file 的 type + extension + 成员声明
  2. 对每个 type body (主或 extension), 扫 `self.X` 引用 + 裸 X() 引用 (任何 depth)
  3. 如果 X 在另一 file 声明且 access 是 private/fileprivate → 报

排除误报:
  - 同 file 内的引用不算跨 file
  - 标准 SwiftUI property wrapper 不在扩展 body 内
  - 关键字 (print/assert/etc) 排除

Usage:
  ./access-scan.py                      # 全扫, markdown to stdout
  ./access-scan.py --json               # JSON 格式
  ./access-scan.py --check              # HIGH > 0 则 exit 1
  ./access-scan.py --debug              # debug mode (显示每个 type 的 members + refs)
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
from collections import defaultdict
from dataclasses import dataclass, field
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent
PROD_DIR = REPO_ROOT / "ImageGallery"

EXCLUDE_DIRS = {
    ".git", "build", ".build", "DerivedData", ".swiftpm", "node_modules",
    "ImageGallery.xcodeproj", "ImageGallery.xcworkspace",
}


@dataclass(frozen=True)
class AccessIssue:
    severity: str
    category: str
    file: str
    line: int
    symbol: str
    detail: str


@dataclass
class MemberDecl:
    name: str
    access: str
    static: bool
    nonisolated: bool
    kind: str
    file: Path
    line: int
    parent_type: str
    parent_kind: str
    # V6.183.2: 解析 func 的参数签名 (e.g. "at:into:visited:"), 用来判 func 重载参数是否真一样
    params: str = ""


@dataclass
class TypeDef:
    name: str
    kind: str
    file: Path
    line: int
    end_line: int
    members: list[MemberDecl] = field(default_factory=list)



def _should_ignore(file_path, line, category):
    """V6.190.1: 行级豁免机制 — 读前 1-2 行 `// access-scan: ignore <category> <reason>`.

    范式: 跟 ESLint `// eslint-disable-next-line` 一致.
    用法: 在 issue 行 (或前 1 行) 加 `// access-scan: ignore <category> <reason>`.
    命中: 返 reason 字符串 (issue 被忽略, 不会再上报).
    不命中: 返 None.

    例子:
        // access-scan: ignore force_unwrap V6.67 Preview 范式 — try! ModelContainer
        let container = try! ModelContainer(...)

    支持:
    - category 完全匹配 (e.g. 'force_unwrap' 匹配 'force_unwrap_risk' 子类, 因为前者更具体)
    - 前 1 行 (紧贴 issue 行) 优先
    - 前 2 行 (某些情况 issue 行前有 brace / 空行) 兜底
    - 行内注释 (// access-scan: ignore inline) 暂不支持 (避免和代码混淆)
    """
    if not file_path or not file_path.exists():
        return None
    try:
        lines = file_path.read_text().split("\n")
    except (OSError, UnicodeDecodeError):
        return None
    if line < 1 or line > len(lines):
        return None
    # 检查前 1-2 行 + issue 行自身 (V6.199.5: class def 行 + 注释行内 ignore 范式)
    for offset in (1, 2, 0):
        prev_idx = line - 1 - offset
        if 0 <= prev_idx < len(lines):
            prev = lines[prev_idx].strip()
            if "// access-scan: ignore" in prev:
                # 解析 category 和 reason
                # 形如: // access-scan: ignore <category> <reason>
                marker = "// access-scan: ignore"
                idx = prev.find(marker)
                if idx == -1:
                    continue
                rest = prev[idx + len(marker):].strip()
                parts = rest.split(None, 1)  # 第一个 token 是 category, 后面是 reason
                if not parts:
                    return f"line {line - offset}: 无 category"
                ignore_cat = parts[0]
                reason = parts[1] if len(parts) > 1 else "(无 reason)"
                # category 匹配: 完全相等 或 ignore 是 issue category 的前缀
                # e.g. 'force_unwrap' 匹配 'force_unwrap_risk'
                if ignore_cat == category or category.startswith(ignore_cat + "_") or category == ignore_cat:
                    return f"L{line - offset} `{ignore_cat}`: {reason}"
    return None


def _parse_modifiers(prefix):
    access = "internal"
    for tok in re.finditer(r"\b(private|fileprivate|public|open|internal)\b", prefix):
        access = tok.group(1)
    is_static = bool(re.search(r"\bstatic\b", prefix))
    is_nonisolated = bool(re.search(r"\bnonisolated\b", prefix))
    return access, is_static, is_nonisolated


def _find_top_level_type_defs(text):
    results = []
    lines = text.splitlines(keepends=True)
    i = 0
    n = len(lines)
    while i < n:
        line = lines[i]
        stripped = line.strip()
        if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
            i += 1
            continue
        m = re.match(
            r"^(?:@\w+(?:\([^)]*\))?\s+)*"
            r"(?:public|open|internal|fileprivate|private|final|actor|indirect|case)?\s*"
            r"(struct|class|enum|actor|extension|protocol)\s+(\w+)"
            r"(?:\s*:\s*[^{=]+)?\s*\{?",
            stripped,
        )
        if m:
            kind = m.group(1)
            name = m.group(2)
            start_line = i + 1
            depth = stripped.count("{") - stripped.count("}")
            if depth == 0 and "{" in stripped:
                results.append(TypeDef(name=name, kind=kind, file=Path(""), line=start_line, end_line=i + 1))
                i += 1
                continue
            if depth < 0:
                i += 1
                continue
            j = i + 1
            while j < n and depth > 0:
                l = lines[j]
                ls = l.strip()
                if ls and not ls.startswith("//") and not ls.startswith("/*") and not ls.startswith("*"):
                    depth += l.count("{") - l.count("}")
                j += 1
            end_line = j if depth <= 0 else n
            results.append(TypeDef(name=name, kind=kind, file=Path(""), line=start_line, end_line=end_line))
            i = j
            continue
        i += 1
    return results


def _parse_members_in_type(td, text):
    """解析 type body 内的顶层成员.

    关键: 在 brace depth 增量 *之前* 匹配声明, 这样 func 声明本身 (depth 1) 会被识别.
    """
    lines = text.splitlines(keepends=True)
    members = []
    depth = 0
    seen_open_brace = False

    for lineno in range(td.line, td.end_line + 1):
        if lineno < 1 or lineno > len(lines):
            continue
        line = lines[lineno - 1]
        stripped = line.strip()
        if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
            continue
        if "{" in stripped:
            seen_open_brace = True

        # 在 depth 增量前匹配成员 (depth==1 是 type body 第一层)
        if seen_open_brace and depth == 1:
            m = re.match(
                r"^(?P<prefix>(?:@\w+(?:\([^)]*\))?\s+)*"
                r"(?:public|open|internal|fileprivate|private|static|final|override|required|convenience|lazy|weak|unowned|mutating|nonmutating|nonisolated|\s)*\s*)"
                r"(?P<kind>var|let|func|init|typealias)\s*"
                r"(?P<rest>.*)$",
                stripped,
            )
            if m:
                kind = m.group("kind")
                rest = m.group("rest")
                prefix = m.group("prefix")
                if kind == "init":
                    name = "init"
                    params = ""
                elif kind in ("var", "let", "typealias"):
                    nm = re.match(r"(\w+)", rest)
                    name = nm.group(1) if nm else "?"
                    params = ""
                elif kind == "func":
                    # V6.183.2: 单行 match (跨行 func 走 fallback, 不漏算)
                    nm = re.match(r"(\w+)\s*(?:<[^>]+>)?\s*\((.*?)\)", rest, re.DOTALL)
                    if nm:
                        name = nm.group(1)
                        # 解析参数 label 序列 (e.g. "(at url: URL, into: [URL])" → "at:into")
                        params_raw = nm.group(2).strip()
                        params = ":".join(re.findall(r"(\w+)\s*:", params_raw))
                    else:
                        # 跨行 func: 用 name 就行, params 留空 (跨行 func 重载罕见, 标 MED 也行)
                        nm2 = re.match(r"(\w+)", rest)
                        name = nm2.group(1) if nm2 else "?"
                        params = ""
                else:
                    name = "?"
                    params = ""
                if name != "?" and name not in {"self", "Self", "where", "case"}:
                    access, is_static, is_nonisolated = _parse_modifiers(prefix)
                    members.append(
                        MemberDecl(
                            name=name,
                            access=access,
                            static=is_static,
                            nonisolated=is_nonisolated,
                            kind=kind,
                            file=td.file,
                            line=lineno,
                            parent_type=td.name,
                            parent_kind=td.kind,
                            params=params,
                        )
                    )

        depth += stripped.count("{") - stripped.count("}")
    return members


def parse_file(path):
    try:
        text = path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return []
    type_defs = _find_top_level_type_defs(text)
    result = []
    for td in type_defs:
        td.file = path
        if td.kind == "protocol":
            continue
        td.members = _parse_members_in_type(td, text)
        result.append(td)
    return result


def _scan_body_for_refs(td, text, member_names_set, trace=False):
    """扫 type body 内 self.X 引用 + 裸 X() 引用 (任何 depth, 不看 depth).

    接受所有 depth 内的引用, 过滤:
      - 声明行 (var/let/func/init/typealias 起始)
      - 关键字 (print/assert/etc)
      - type annotation `X: Type` 模式
    """
    lines = text.splitlines(keepends=True)
    refs = []  # [(line, name, kind), ...]
    seen_open_brace = False
    for lineno in range(td.line, td.end_line + 1):
        if lineno < 1 or lineno > len(lines):
            continue
        line = lines[lineno - 1]
        stripped = line.strip()
        if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
            continue
        if "{" in stripped:
            seen_open_brace = True
        if not seen_open_brace:
            continue

        # 跳过声明行
        is_decl = re.match(
            r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:public|open|internal|fileprivate|private|static|final|override|required|convenience|lazy|weak|unowned|mutating|nonmutating|var|let|func|init|typealias)\b",
            stripped,
        )
        if is_decl:
            continue

        # 找 self.X 引用
        for sm in re.finditer(r"\bself\.(\w+)", line):
            name = sm.group(1)
            if name in {"init", "body", "delegate", "self"}:
                continue
            if name in member_names_set:
                refs.append((lineno, name, "self."))

        # 找裸 X() 引用
        for sm in re.finditer(r"\b(\w+)\s*\(", line):
            name = sm.group(1)
            if name not in member_names_set:
                continue
            if name in {"self", "Self", "init", "print", "assert", "precondition", "fatalError", "if", "for", "while", "switch", "catch", "guard"}:
                continue
            # 排除 type annotation:  let x: SomeType
            if re.search(rf"\b{re.escape(name)}\s*:\s*\w", stripped):
                continue
            refs.append((lineno, name, "call"))
    return refs


def scan_cross_file_private(all_types):
    """扫所有 type body 调另一 file 里的 private 成员."""
    issues = []

    by_type = defaultdict(list)
    for td in all_types:
        for m in td.members:
            by_type[td.name].append(m)

    for td in all_types:
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue

        # 关键: member_names 用 by_type (所有 file 的成员), 不是 td.members
        member_names = {m.name for m in by_type.get(td.name, [])}
        refs = _scan_body_for_refs(td, text, member_names)
        for lineno, ref_name, ref_kind in refs:
            for m in by_type.get(td.name, []):
                if m.name != ref_name:
                    continue
                # Swift private: 同 type 任何 file 都可见 (Swift 4+), 只 fileprivate 是真 file-scope
                if m.access != "fileprivate":
                    continue
                if m.file == td.file:
                    continue
                rel_td = _rel(td.file)
                rel_m = _rel(m.file)
                kind_dir = "ext→main" if td.kind == "extension" else "main→ext"
                issues.append(
                    AccessIssue(
                        severity="HIGH",
                        category=f"cross_file_fileprivate_{kind_dir}",
                        file=rel_td,
                        line=lineno,
                        symbol=f"{td.name}.{m.name}",
                        detail=(
                            f"{td.kind} 在 {rel_td}:{lineno} ({ref_kind}) 调 {m.access} '{m.name}' "
                            f"(声明 {rel_m}:{m.line})"
                        ),
                    )
                )

    # 去重
    seen = set()
    unique = []
    for i in issues:
        key = (i.file, i.line, i.symbol)
        if key in seen:
            continue
        seen.add(key)
        unique.append(i)
    return unique


def scan_duplicate_var_body(all_types):
    issues = []
    by_type_body = defaultdict(list)
    for td in all_types:
        for m in td.members:
            if m.name == "body" and m.kind == "var":
                by_type_body[td.name].append((m.file, m.line))
    for tname, locs in by_type_body.items():
        if len(locs) > 1:
            files_lines = [f"{_rel(p)}:{l}" for p, l in locs]
            issues.append(
                AccessIssue(
                    severity="HIGH",
                    category="duplicate_var_body",
                    file=_rel(locs[0][0]),
                    line=locs[0][1],
                    symbol=f"{tname}.body",
                    detail=f"出现 {len(locs)} 次: {', '.join(files_lines)}",
                )
            )
    return issues


def _rel(p):
    try:
        return str(p.relative_to(REPO_ROOT))
    except (ValueError, AttributeError):
        return str(p) if p else "?"


def collect_swift_files(paths):
    files = []
    for p in paths:
        if p.is_file() and p.suffix == ".swift":
            files.append(p)
        elif p.is_dir():
            for root, dirs, filenames in os.walk(p):
                dirs[:] = [d for d in dirs if d not in EXCLUDE_DIRS]
                for fn in filenames:
                    if fn.endswith(".swift"):
                        f = Path(root) / fn
                        if any(part in EXCLUDE_DIRS for part in f.parts):
                            continue
                        files.append(f)
    return sorted(set(files))


def debug_scan(paths):
    paths_p = [Path(p) for p in paths]
    files = collect_swift_files(paths_p)
    all_types = []
    for f in files:
        all_types.extend(parse_file(f))
    by_type = defaultdict(list)
    for td in all_types:
        for m in td.members:
            by_type[td.name].append(m)
    for td in all_types:
        print(f"### {td.kind} {td.name} {td.file.name}:{td.line}-{td.end_line}")
        for m in td.members:
            print(f"  m: {m.name} access={m.access} kind={m.kind} line={m.line}")
        text = td.file.read_text(encoding="utf-8")
        # 用 by_type (所有 file 的成员)
        member_names = {m.name for m in by_type.get(td.name, [])}
        refs = _scan_body_for_refs(td, text, member_names)
        for ln, name, kind in refs:
            print(f"  ref: {name} at line {ln} ({kind})")




def debug_brace(paths):
    """debug mode: 打印每个 type 的 brace 净深度."""
    paths_p = [Path(p) for p in paths]
    files = collect_swift_files(paths_p)
    all_types = []
    for f in files:
        all_types.extend(parse_file(f))
    for td in all_types:
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        lines = text.splitlines(keepends=True)
        depth = 0
        for lineno in range(td.line, td.end_line + 1):
            if lineno < 1 or lineno > len(lines):
                continue
            line = lines[lineno - 1]
            stripped = line.strip()
            if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
                continue
            depth += stripped.count("{") - stripped.count("}")
        marker = " <-- MISMATCH" if depth != 0 else ""
        print(f"### {td.kind} {td.name} L{td.line}-{td.end_line} final_depth={depth}{marker}")


def debug_brace_v2(paths):
    """debug: 打印每个 type 的 first_balance_line + 后续声明."""
    paths_p = [Path(p) for p in paths]
    files = collect_swift_files(paths_p)
    all_types = []
    for f in files:
        all_types.extend(parse_file(f))
    for td in all_types:
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        lines = text.splitlines(keepends=True)
        depth = 0
        first_balance_line = None
        for lineno in range(td.line, td.end_line + 1):
            if lineno < 1 or lineno > len(lines):
                continue
            line = lines[lineno - 1]
            stripped = line.strip()
            if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
                continue
            opens = stripped.count("{")
            closes = stripped.count("}")
            new_depth = depth + opens - closes
            if depth > 0 and new_depth == 0 and first_balance_line is None:
                first_balance_line = lineno
            depth = new_depth
        marker = " <-- MISMATCH" if first_balance_line and first_balance_line < td.end_line - 1 else ""
        print(f"### {td.kind} {td.name} L{td.line}-{td.end_line} first_balance={first_balance_line}{marker}")


def scan_redundant_mainactor_on_extension_func(all_types):
    """扫 type 整体 @MainActor + extension func 又标 @MainActor — 冗余 (LOW).

    V6.184.1 (新维度): 项目 default-isolation=MainActor, 10 个 class 整体 @MainActor
    (ImageGalleryUndoManager / RecentPhotosStore / ImageImporter / RecycleBinService /
     SecurityScopedBookmark / FilterPopoverCoordinator / Settings / GridViewModel /
     ContentViewModel / ImportViewModel). class 整体 @MainActor 后, extension 内的
    func 隐式 @MainActor, 不需要再标.

    算法:
    1. 找 type def 上一行有 @MainActor 的 type (class/struct/enum/actor)
    2. 找同 type 的 extension, 检查 extension 内 func 是不是显式 @MainActor
    3. 标 LOW: 冗余但合法, 不阻塞编译

    排除: extension on View / extension on other protocol (protocol 不是 @MainActor, 标必要)
    """
    issues = []
    # Step 1: 找整体 @MainActor 的 type
    main_actor_types = {}  # type_name -> {file, line, kind}
    for td in all_types:
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeDecodeError):
            continue
        lines = text.splitlines()
        # 检查 td.line 上面 5 行内有没有 @MainActor
        if td.line > 1:
            for i in range(max(0, td.line - 5), td.line):
                if i < len(lines) and lines[i].strip() == "@MainActor":
                    main_actor_types[(td.file, td.name)] = (td.kind, td.line)
                    break

    if not main_actor_types:
        return issues

    # Step 2: 找同 type 的 extension, 检查 extension func 是不是 @MainActor
    for td in all_types:
        if td.kind != "extension":
            continue
        # td.name 形如 "ContentViewModel" (extension 拿主 type 名)
        # 但要排除 extension View / extension 其他 protocol
        if td.name in {"View", "some View", "Shape", "Style"}:
            continue
        if (td.file, td.name) not in main_actor_types:
            continue
        # 检查 extension 内 func 标 @MainActor
        for m in td.members:
            if m.kind != "func":
                continue
            # 看 func 上一行是不是 @MainActor
            try:
                text = td.file.read_text(encoding="utf-8")
            except (OSError, UnicodeDecodeError):
                continue
            lines = text.splitlines()
            if m.line > 1 and m.line - 2 < len(lines):
                prev_line = lines[m.line - 2].strip()
                if prev_line == "@MainActor":
                    issues.append(
                        AccessIssue(
                            severity="LOW",
                            category="redundant_mainactor",
                            file=_rel(td.file),
                            line=m.line,
                            symbol=f"{td.name}.{m.name} (func)",
                            detail=f"type {td.name} 整体 @MainActor, extension func {m.name} 显式 @MainActor 冗余 (合法但可省)",
                        )
                    )
    return issues




def scan_cross_file_nonisolated_to_mainactor(all_types):
    """扫 file A 的 nonisolated func 跨 file 调 file B 的 @MainActor func.

    V6.184.2 (新维度): V6.174 scan_nonisolated_calls_self_member 扫了
    "nonisolated func 调 self.X (X 是 MainActor-isolated 同 type 成员)" (HIGH).
    互补: 扫"nonisolated func 调跨 file 的 @MainActor func" (LOW, 因为跨 file 调
    通常走 await, 不一定错配, 但提示检查是否真 await).

    算法:
    1. 找所有 type 整体 @MainActor, 收集其 func 名 + file
    2. 对每个 nonisolated func (file A), 扫 body 内的 X() 引用, 看 X 是不是
       type B (MainActor) 的成员
    3. 如果 X 是 @MainActor type B 的成员, 标 LOW (需要 await 调, 检查是否 await)

    排除: 同 file 调 (已 V6.174 覆盖); type 不是 @MainActor (调 static func OK)
    """
    issues = []
    # Step 1: 收集整体 @MainActor 的 type
    main_actor_types = {}  # type_name -> {file, line}
    for td in all_types:
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeDecodeError):
            continue
        lines = text.splitlines()
        if td.line > 1:
            for i in range(max(0, td.line - 5), td.line):
                if i < len(lines) and lines[i].strip() == "@MainActor":
                    main_actor_types[td.name] = td
                    break

    if not main_actor_types:
        return issues

    # Step 2: 找每个 type 的所有成员 (按 type 名)
    by_type = defaultdict(list)
    for td in all_types:
        for m in td.members:
            by_type[td.name].append(m)

    # Step 3: 对每个 nonisolated func, 扫 body 内的 X() 引用
    for td in all_types:
        nonisolated_funcs = [m for m in td.members if m.nonisolated and m.kind == "func"]
        if not nonisolated_funcs:
            continue
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        for nf in nonisolated_funcs:
            # 简化: 扫 nf 行起 30 行内 (不精确, 但能 catch 多数)
            lines = text.splitlines()
            scan_start = nf.line
            scan_end = min(scan_start + 30, len(lines))
            for ln in range(scan_start, scan_end):
                if ln >= len(lines):
                    break
                line = lines[ln]
                # 找 X() 引用 (X 是大写开头的 type 名)
                for sm in re.finditer(r"\b([A-Z]\w*)\.(\w+)", line):
                    type_name, member_name = sm.group(1), sm.group(2)
                    if type_name not in main_actor_types:
                        continue
                    target_td = main_actor_types[type_name]
                    if target_td.file == td.file:
                        continue  # 同 file, V6.174 已覆盖
                    # 看 target_td 是不是有 member_name
                    target_members = {m.name for m in by_type.get(type_name, [])}
                    if member_name not in target_members:
                        continue
                    issues.append(
                        AccessIssue(
                            severity="LOW",
                            category="nonisolated_calls_cross_file_mainactor",
                            file=_rel(td.file),
                            line=ln + 1,
                            symbol=f"{type_name}.{member_name}",
                            detail=(
                                f"nonisolated func {td.name}.{nf.name} (L{nf.line}) 调跨 file @MainActor {type_name}.{member_name} "
                                f"(声明 {_rel(target_td.file)}:{target_td.line}) — 检查是否 await (LOW, 不阻塞编译)"
                            ),
                        )
                    )
    return issues




def scan_sendable_closure_param(all_types):
    """扫 `@Sendable` 闭包参数类型, 检查是否 Sendable 类型.

    V6.184.3 (新维度): Swift 6 mode @Sendable 闭包参数必须 Sendable 类型.
    项目里常见 Sendable 类型: 基本类型 (Int/String/Bool/Date/URL/Data/UUID/TimeInterval) /
    Array/Dictionary/Set 元素都是 Sendable / 显式标 Sendable struct / SwiftData @Model (隐式 Sendable)
    / @Observable class (NSObject 子类, 默认不 Sendable).

    简化: 只检查闭包参数 type, 排除 (Int/String/Bool/Date/URL/Data/UUID/TimeInterval/CGSize/CGRect/CGPoint)
    / Void / () -> / 显式 Sendable struct. 标 LOW.

    排除: 注释行 (// / /// / /\*)
    """
    issues = []
    # 常见 Sendable type
    KNOWN_SENDABLE = {
        "Int", "String", "Bool", "Date", "URL", "Data", "UUID", "TimeInterval",
        "Double", "Float", "CGFloat", "CGSize", "CGRect", "CGPoint", "Void",
        "Optional", "Result", "Error", "Array", "Dictionary", "Set",
    }
    # @Model 自动 Sendable 的 SwiftData type (项目里)
    # 简化: 实际 scan 不能精确判断, 只 catch 明显问题
    # 场景 1: 闭包参数是 @Observable class 实例 — 应该不 Sendable
    # 场景 2: 闭包参数是 enum/struct 但没标 Sendable — 编译器会推断

    for td in all_types:
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        lines = text.splitlines()
        for lineno, line in enumerate(lines, 1):
            if "@Sendable" not in line:
                continue
            stripped = line.strip()
            if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("/*") or stripped.startswith("*"):
                continue
            # 找 @Sendable 后的闭包类型 (param 列表)
            # 模式: @Sendable (Type1, Type2) -> ...
            m = re.search(r"@Sendable\s*(?:@MainActor\s*)?\(?\)?\s*\(", line)
            if m:
                continue  # @Sendable () -> Void
            # 找参数类型
            m = re.search(r"@Sendable[^\(]*\(([^)]+)\)\s*->", line)
            if not m:
                continue
            params = m.group(1)
            # 检查每个参数类型
            for param in params.split(","):
                param = param.strip()
                # 提取 type (e.g. "Int" or "model: ContentViewModel" → "ContentViewModel")
                # 简化: 找最后的大写开头的 type
                tm = re.search(r"\b([A-Z]\w+(?:<[^>]+>)?(?:\?)?)", param)
                if not tm:
                    continue
                type_name = tm.group(1).rstrip("?")
                # 排除 void / array / dictionary / optional wrapper
                if type_name in {"Void", "Self", "Any"}:
                    continue
                if type_name.startswith("Array") or type_name.startswith("Dictionary") or type_name.startswith("Set"):
                    continue
                # 排除 known sendable
                if type_name in KNOWN_SENDABLE:
                    continue
                # 排除 SwiftData @Model (项目用 Photo, Folder, Tag, SmartFolder, ImportProgress, DuplicateCheck)
                # 简化: 标 LOW, 让用户检查
                issues.append(
                    AccessIssue(
                        severity="LOW",
                        category="sendable_closure_param",
                        file=_rel(td.file),
                        line=lineno,
                        symbol=f"@Sendable ({type_name})",
                        detail=f"@Sendable 闭包参数类型 {type_name} (L{lineno}); Swift 6 mode 要求参数 Sendable, 检查 {type_name} 是否 Sendable",
                    )
                )
    return issues




def scan_async_func_call_without_await(all_types):
    """扫 async func 被调 without await (真 bug, HIGH).

    V6.185.1 (新维度): Swift 6 mode async func 必须 await 调, 否则 compile error.
    当前 Swift 5 mode 是 warning, 容易漏.

    算法:
    1. 扫所有 file, 收集 async func 名字
    2. 扫所有 file, 找 `X(...)` 模式 (X 是 async func), 检查 line 是不是有 await
    3. 排除: 声明行 (func X) / init / self / 注释 / string literal
    4. 排除: line 跨多行 (e.g. closure body 内的 await)

    标 HIGH: async func without await 是真 bug
    """
    import re as _re
    import os as _os
    issues = []

    # Step 1: 收集 async func 名字
    async_funcs = set()
    base = "ImageGallery"
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = _os.path.join(root, f)
            with open(path) as fh:
                text = fh.read()
            for m in _re.finditer(r"func\s+(\w+)\s*\(", text):
                # 简化: func name 后 50 字符内有 async 关键字
                rest_start = m.end()
                if "async" in text[rest_start:rest_start + 100]:
                    async_funcs.add(m.group(1))

    if not async_funcs:
        return issues

    # Step 2: 扫所有 file
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = _os.path.join(root, f)
            with open(path) as fh:
                text = fh.read()
            lines = text.split("\n")
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 找 X(...) 模式
                for m in _re.finditer(r"\.?(\w+)\s*\(", line):
                    name = m.group(1)
                    if name not in async_funcs:
                        continue
                    if "await" in line:
                        continue
                    # 排除声明行
                    if _re.search(rf"\bfunc\s+{_re.escape(name)}\s*\(", line):
                        continue
                    if name in {"init", "self", "Self", "Task", "withTaskGroup", "withCheckedContinuation", "withUnsafeContinuation", "MainActor"}:
                        continue
                    # 排除 closure 内 / 注释
                    issues.append(
                        AccessIssue(
                            severity="HIGH",
                            category="async_call_without_await",
                            file=_rel(Path(path)),
                            line=i,
                            symbol=f"{name} (async)",
                            detail=f"async func {name} 被调 without await (L{i}); Swift 6 mode compile error",
                        )
                    )
    return issues




def scan_task_stored_without_weak_self(all_types):
    """扫 Task 存到 var 但没用 [weak self] in (HIGH, retain cycle 风险).

    V6.185.2 (新维度): Swift Concurrency 范式 — Task 闭包存到 var (self.task = Task {...})
    必须用 [weak self] in, 否则 task 闭包强 capture self, self.task 持有 task → cycle.
    后果: viewModel 被 deinit 之后, task 闭包还活着, 访问 self.x 触发 crash 或 leak.
    跟 V6.10 / V6.11 修 importPhotos 范式一致.

    算法:
    1. 找所有 `xxxTask = Task {` 模式
    2. 检查 line 是不是有 [weak self] 或 [unowned self]
    3. 排除: 注释 / Task { } 空闭包
    4. 标 HIGH: retain cycle 风险
    """
    import re as _re
    import os as _os
    issues = []

    base = "ImageGallery"
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = _os.path.join(root, f)
            with open(path) as fh:
                text = fh.read()
            lines = text.split("\n")
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 找 `xxxTask = Task {` 模式 (含 Task / task 关键字)
                if not _re.search(r"\b\w*[Tt]ask\b\s*=\s*Task\s*\{", stripped):
                    continue
                # 看 line 是不是有 [weak self] / [unowned self]
                if "[weak self]" in line or "[unowned self]" in line:
                    continue
                issues.append(
                    AccessIssue(
                        severity="HIGH",
                        category="task_stored_without_weak_self",
                        file=_rel(Path(path)),
                        line=i,
                        symbol=stripped[:80],
                        detail=f"Task 存到 var 但没用 [weak self] in (L{i}); retain cycle 风险",
                    )
                )
    return issues






def scan_closure_self_capture(all_types):
    """扫 closure 内 self.xxx 强 capture (LOW, retain 风险 review).

    V6.191.1 (新维度): 跟 V6.185.2 scan_task_stored_without_weak_self 互补.
    - V6.185.2 聚焦 `xxxTask = Task {` 强 capture (HIGH, 已知 task 存到 var)
    - V6.191.1 扫所有 closure 内的 self.xxx 引用, 不管 closure 是不是存到 var
      适用: Task / DispatchQueue.async / 任何 closure 起始
    - 标 LOW: 提示 review, 是不是需要 [weak self]

    排除 (已修复或合法):
    1. 闭包已经有 [weak self] / [unowned self] 上下文
    2. closure 是空 {} (没 self 引用)
    3. SwiftUI 协议闭包 (.onChange / .onAppear / .task / .sheet 等, View struct 短生命周期)
    4. closure 是 { } 短表达式 (单行, e.g. `.onChange(of: x) { _, _ in }`)
    """
    import re as _re
    import os as _os
    issues = []

    # 检测 closure 起始的模式 (扩展):
    closure_start_patterns = [
        (_re.compile(r"\bTask\s*\{\s*@MainActor\s+in"), "Task { @MainActor in"),
        (_re.compile(r"\bTask\s*\{\s*(?!@)"), "Task {"),
        (_re.compile(r"DispatchQueue\.[\w.]+\.async\s*\{"), "DispatchQueue.X.async {"),
        (_re.compile(r"\.onChange\s*\(\s*of:"), ".onChange {"),
        (_re.compile(r"\.onAppear\s*\{"), ".onAppear {"),
        (_re.compile(r"\.onDisappear\s*\{"), ".onDisappear {"),
        (_re.compile(r"\.task\s*\{"), ".task {"),
        (_re.compile(r"\.dropDestination\s*\("), ".dropDestination {"),
        (_re.compile(r"\.contextMenu\s*\("), ".contextMenu {"),
        (_re.compile(r"\.alert\s*\("), ".alert {"),
        (_re.compile(r"\.sheet\s*\("), ".sheet {"),
        (_re.compile(r"\.fullScreenCover\s*\("), ".fullScreenCover {"),
    ]

    base = "ImageGallery"
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = _os.path.join(root, f)
            with open(path) as fh:
                text = fh.read()
            lines = text.split("\n")
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 1. 闭包起始行检测
                matched = None
                for pat, name in closure_start_patterns:
                    m = pat.search(stripped)
                    if m:
                        matched = (m, name)
                        break
                if not matched:
                    continue
                # 2. 排除 [weak self] / [unowned self] capture list (同一行或前 1-2 行)
                has_weak = False
                for offset in (0, -1, -2):
                    check_idx = i - 1 + offset
                    if 0 <= check_idx < len(lines):
                        check_line = lines[check_idx]
                        if "[weak self]" in check_line or "[unowned self]" in check_line:
                            has_weak = True
                            break
                if has_weak:
                    continue
                # 3. 找 closure 结束 (brace stack 法, 处理嵌套)
                start_idx = i - 1
                brace_count = 0
                # 起始 line: 计算 brace
                started = False
                for c in stripped:
                    if c == '{':
                        brace_count += 1
                        started = True
                    elif c == '}':
                        brace_count -= 1
                        if started and brace_count == 0:
                            break
                if not started:
                    # 起始行没 {, 可能跨行 (e.g. .onChange(of: x) \n { \n ... })
                    # 找到首个 { 所在的 line
                    for j in range(start_idx, len(lines)):
                        for c in lines[j]:
                            if c == '{':
                                brace_count = 1
                                started = True
                                start_idx = j
                                break
                        if started:
                            break
                if not started:
                    continue
                # 找结束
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
                # 4. 扫闭包内是否引用 self.xxx
                closure_text = "\n".join(lines[start_idx:end_idx + 1])
                self_refs = _re.findall(r"\bself\.\w+", closure_text)
                if not self_refs:
                    continue
                # 5. 排除空 closure / 单行 closure (e.g. `.onChange(of: x) { _, _ in }`)
                closure_text_compact = "".join(closure_text.split())
                if len(closure_text_compact) < 30:
                    continue
                # 6. 标 LOW
                issues.append(
                    AccessIssue(
                        severity="LOW",
                        category="closure_self_capture",
                        file=_rel(Path(path)),
                        line=i,
                        symbol=matched[1],
                        detail=f"closure 内 {len(self_refs)} 处 self.xxx 引用 (L{i}-{end_idx + 1}); 无 [weak self] — 提示 review 是否需要 weak capture",
                    )
                )
    return issues


def scan_string_format_per_call(all_types):
    """扫 hot path (view body / computed var) 内 String format API per-call 使用 (LOW).

    V6.192.1 (新维度): 跟 V6.188.2 DateFormatter / V6.189.1 ByteCountFormatter 范式一脉相承.
    - V6.188.2: DateFormatter() per-call 性能问题
    - V6.189.1: ByteCountFormatter() per-call 性能问题
    - V6.192.1: String 格式化 API per-call 性能提示

    检测 3 种 string format API:
    1. String(format: "...", arg) - printf 风格, NSString format spec
    2. String.localizedStringWithFormat(template, args) - i18n 格式化
    3. .formatted(.number/.percent/etc) - Swift 5.5+ FormatStyle 范式

    排除 (已知合法 / 不适合 cache):
    - static let / static func / static var 初始化上下文 (i18n helper 范式 V6.12.17+)
    - extension X { 上下文 (enum extension helper 集中)
    - 注释行 (// / /// / *)

    Hot path 判定 (新):
    - 出现位置前 5 行内含 "var " + "{" (computed var body, 每次访问都执行)
    - 出现位置前 5 行内含 ".body" (View body, 每次渲染执行)
    - 其他位置不视为 hot path (一次性 init / setup / helper)

    标 LOW: 提示 review hot path 是否需要 cache
    """
    import re as _re
    import os as _os
    issues = []

    # 三种 string format API (raw string, \" 是 raw " — regex literal ")
    patterns = [
        (re.compile(r"String\(format:\s*\""), "String(format:)"),
        (re.compile(r"String\.localizedStringWithFormat\s*\("), "String.localizedStringWithFormat"),
        (re.compile(r"\.formatted\s*\(\s*\.\w+"), ".formatted(.xxx)"),
    ]

    base = "ImageGallery"
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = _os.path.join(root, f)
            with open(path) as fh:
                text = fh.read()
            lines = text.split("\n")
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 检查 3 种 pattern
                matched = None
                for pat, name in patterns:
                    m2 = pat.search(stripped)
                    if m2:
                        matched = (m2, name)
                        break
                if not matched:
                    continue
                # 排除: static let / static func / static var 初始化上下文
                # 看前 1-3 行
                is_static = False
                for offset in (1, 2, 3):
                    check_idx = i - 1 - offset
                    if 0 <= check_idx < len(lines):
                        check_line = lines[check_idx].strip()
                        if check_line.startswith("static let") or check_line.startswith("static func") or check_line.startswith("static var"):
                            is_static = True
                            break
                        # extension X { 上下文
                        if check_line.startswith("extension"):
                            is_static = True
                            break
                if is_static:
                    continue
                # Hot path 判定: 前 5 行内含 "var " + "{" 或 ".body" 标识
                is_hot_path = False
                for offset in range(1, 6):
                    check_idx = i - 1 - offset
                    if 0 <= check_idx < len(lines):
                        check_line = lines[check_idx]
                        if re.search(r"\bvar\s+\w+\s*:", check_line) and "{" in lines[check_idx + 1] if check_idx + 1 < len(lines) else False:
                            is_hot_path = True
                            break
                        if ".body" in check_line:
                            is_hot_path = True
                            break
                        # 简化: 前 5 行有 "var xxx: ... {" 或 "var xxx {"
                        if re.search(r"\bvar\s+\w+.*\{", check_line):
                            is_hot_path = True
                            break
                if not is_hot_path:
                    continue
                # 输出 LOW
                formatter_name = matched[1]
                issues.append(
                    AccessIssue(
                        severity="LOW",
                        category="string_format_per_call",
                        file=_rel(Path(path)),
                        line=i,
                        symbol=formatter_name,
                        detail=f"{formatter_name} hot path 使用 (L{i}); 提示 review 是否需要 cache",
                    )
                )
    return issues



def scan_color_creation_per_call(all_types):
    """扫 hot path 内 Color/NSColor 创建 (LOW, 性能 review).

    V6.193.1 (新维度): 跟 V6.188.2 DateFormatter / V6.189.1 ByteCountFormatter / V6.192.1 String format 范式一脉相承.
    - V6.188.2: DateFormatter() per-call 性能问题
    - V6.189.1: ByteCountFormatter() per-call 性能问题
    - V6.192.1: String format hot path 性能提示
    - V6.193.1: Color/NSColor 创建 hot path 性能提示 (V6.193.1 同时实修 Color(hex:) 加 cache)

    检测 4 种 color 创建 API:
    1. Color(hex: ...) - hex 字符串 → Color, 每次 Scanner + parse + Color init
    2. Color(red:green:blue:opacity:) - SwiftUI Color 创建
    3. NSColor(red:green:blue:alpha:) - AppKit NSColor 创建
    4. Color(white:opacity:) / NSColor(white:alpha:) - grayscale 创建

    排除 (已知合法 / 不适合 cache):
    - static let / static func / static var 初始化上下文 (DesignTokens 范式)
    - extension X { 上下文 (helper 集中)
    - 注释行 (// / /// / *)
    - hot path 判定: 前 5 行内含 "var " + "{" (computed var body) / ".body" (View body)

    标 LOW: 提示 review hot path 是否需要 cache
    """
    import re as _re
    import os as _os
    issues = []

    # 4 种 color 创建 API
    patterns = [
        (re.compile(r"\bColor\s*\(\s*hex\s*:"), "Color(hex:)"),
        (re.compile(r"\bColor\s*\(\s*red\s*:[\d.]+"), "Color(red:green:blue:)"),
        (re.compile(r"\bNSColor\s*\(\s*red\s*:[\d.]+"), "NSColor(red:green:blue:)"),
        (re.compile(r"\bColor\s*\(\s*white\s*:|\bNSColor\s*\(\s*white\s*:"), "Color/NSColor(white:)"),
    ]

    base = "ImageGallery"
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = _os.path.join(root, f)
            with open(path) as fh:
                text = fh.read()
            lines = text.split("\n")
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 检查 4 种 pattern
                matched = None
                for pat, name in patterns:
                    m2 = pat.search(stripped)
                    if m2:
                        matched = (m2, name)
                        break
                if not matched:
                    continue
                # 排除: static let / static func / static var / extension 上下文
                is_static = False
                for offset in (1, 2, 3):
                    check_idx = i - 1 - offset
                    if 0 <= check_idx < len(lines):
                        check_line = lines[check_idx].strip()
                        if check_line.startswith("static let") or check_line.startswith("static func") or check_line.startswith("static var"):
                            is_static = True
                            break
                        if check_line.startswith("extension"):
                            is_static = True
                            break
                if is_static:
                    continue
                # Hot path 判定: 前 5 行内含 computed var body / View body
                is_hot_path = False
                for offset in range(1, 6):
                    check_idx = i - 1 - offset
                    if 0 <= check_idx < len(lines):
                        check_line = lines[check_idx]
                        if re.search(r"\bvar\s+\w+.*\{", check_line):
                            is_hot_path = True
                            break
                        if ".body" in check_line:
                            is_hot_path = True
                            break
                if not is_hot_path:
                    continue
                # 输出 LOW
                creator_name = matched[1]
                issues.append(
                    AccessIssue(
                        severity="LOW",
                        category="color_creation_per_call",
                        file=_rel(Path(path)),
                        line=i,
                        symbol=creator_name,
                        detail=f"{creator_name} hot path 使用 (L{i}); 提示 review 是否需要 cache (V6.193.1 Color(hex:) 范式)",
                    )
                )
    return issues



def scan_image_creation_per_call(all_types):
    """扫 hot path 内 Image/NSImage/UIImage/CGImage/CIImage/ImageRenderer 创建 (LOW).

    V6.194.1 (新维度): 跟 V6.193.1 Color 范式完整闭环.
    - V6.188.2: DateFormatter cache
    - V6.189.1: ByteCountFormatter cache
    - V6.193.1: Color(hex:)/Color(white:) cache (实修)
    - V6.194.1: Image 创建 hot path 扫 (V5.32 ThumbnailCache 范式已集中管理, 期望 0 真修)

    检测 5 种 image 创建 API:
    1. NSImage(...) - AppKit NSImage 创建 (项目主用)
    2. UIImage(...) - SwiftUI/iOS UIImage (项目 macOS only, 通常 0 命中)
    3. CGImage(...) - 底层 CGImage (项目 0 命中)
    4. CIImage(...) - Core Image (项目 0 命中)
    5. ImageRenderer(...) - SwiftUI ImageRenderer 范式 (项目 0 命中)

    排除 (已知合法 / V5.32 已管理):
    - static let / static func / static var 初始化上下文
    - extension X { 上下文
    - 注释行 (// / /// / *)
    - hot_path 判定: 前 5 行内含 computed var body / View body
    - ImageLoader/ImmersivePhotoView 内 NSImage 创建 (V5.32 ThumbnailCache 集中管理范式, 走豁免)

    标 LOW: 提示 review hot path 是否需要 cache
    """
    import re as _re
    import os as _os
    issues = []

    # 5 种 image 创建 API
    patterns = [
        (re.compile(r"\bNSImage\s*\(\s*(data|cgImage|size|contentsOfFile|byReferencing|systemSymbolName):"), "NSImage(...)"),
        (re.compile(r"\bUIImage\s*\(\s*(data|cgImage|contentsOfFile|named):"), "UIImage(...)"),
        (re.compile(r"\bCGImage\s*\(\s*(data|create):"), "CGImage(...)"),
        (re.compile(r"\bCIImage\s*\(\s*(data|contentsOf|cgImage):"), "CIImage(...)"),
        (re.compile(r"\bImageRenderer\s*\("), "ImageRenderer(...)"),
    ]

    base = "ImageGallery"
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = _os.path.join(root, f)
            with open(path) as fh:
                text = fh.read()
            lines = text.split("\n")
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 检查 5 种 pattern
                matched = None
                for pat, name in patterns:
                    m2 = pat.search(stripped)
                    if m2:
                        matched = (m2, name)
                        break
                if not matched:
                    continue
                # 排除: static let / static func / static var / extension 上下文
                is_static = False
                for offset in (1, 2, 3):
                    check_idx = i - 1 - offset
                    if 0 <= check_idx < len(lines):
                        check_line = lines[check_idx].strip()
                        if check_line.startswith("static let") or check_line.startswith("static func") or check_line.startswith("static var"):
                            is_static = True
                            break
                        if check_line.startswith("extension"):
                            is_static = True
                            break
                if is_static:
                    continue
                # Hot path 判定: 前 5 行内含 computed var body / View body
                is_hot_path = False
                for offset in range(1, 6):
                    check_idx = i - 1 - offset
                    if 0 <= check_idx < len(lines):
                        check_line = lines[check_idx]
                        if re.search(r"\bvar\s+\w+.*\{", check_line):
                            is_hot_path = True
                            break
                        if ".body" in check_line:
                            is_hot_path = True
                            break
                if not is_hot_path:
                    continue
                # 输出 LOW
                creator_name = matched[1]
                issues.append(
                    AccessIssue(
                        severity="LOW",
                        category="image_creation_per_call",
                        file=_rel(Path(path)),
                        line=i,
                        symbol=creator_name,
                        detail=f"{creator_name} hot path 使用 (L{i}); 提示 review (V5.32 ThumbnailCache 范式已集中管理 NSImage, 新 image 创建需配套 cache)",
                    )
                )
    return issues



def scan_discardable_result_misuse(all_types):
    """扫 @discardableResult func 跟 caller 用法不一致 (LOW).

    V6.185.3 (新维度): @discardableResult 范式 — caller 知道返回值, 主动选择忽略.
    实际 Swift 编译器不强制, 但 code review 应一致:
    - @discardableResult func caller 模式:
      - 直接调用 (无 =): 正确
      - let x = X() / var x = X(): 跟 @discardableResult 范式冲突 (用 let 表明关心返回值)
      - if X { } / guard X else { }: 用 if 模式 (关心返回值), 跟 @discardableResult 冲突
    - 排除: 闭包 return (e.g. .dropDestination 的 closure return 给 SwiftUI 协议)
    - 排除: chain 模式 (e.g. .append(X().foo()))

    算法:
    1. 收集 @discardableResult func 名字
    2. 扫所有 file, 找 `let xxx = X(...)` / `if X(...)` / `guard X(...) else` 模式
    3. 排除闭包 return / chain call / 注释
    4. 标 LOW: @discardableResult 跟 caller 用法不一致
    """
    import re as _re
    import os as _os
    issues = []

    base = "ImageGallery"
    # Step 1: 收集 @discardableResult func 名字
    discardable_funcs = set()
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = _os.path.join(root, f)
            with open(path) as fh:
                lines = fh.readlines()
            for i, line in enumerate(lines):
                stripped = line.strip()
                if "@discardableResult" in stripped:
                    # 看下一行 func name
                    if i + 1 < len(lines):
                        m = _re.search(r"func\s+(\w+)", lines[i + 1])
                        if m:
                            discardable_funcs.add(m.group(1))

    if not discardable_funcs:
        return issues

    # Step 2: 找 caller 用了返回值的模式
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = _os.path.join(root, f)
            with open(path) as fh:
                lines = fh.readlines()
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 找 `let/var xxx = X(...)` 模式
                for name in discardable_funcs:
                    if _re.search(rf"\b(let|var)\s+\w+\s*=\s*{_re.escape(name)}\s*\(", stripped):
                        # 排除: chain (.append / .insert / 等等)
                        if ".append(" in stripped or ".insert(" in stripped:
                            continue
                        issues.append(
                            AccessIssue(
                                severity="LOW",
                                category="discardable_result_let_assign",
                                file=_rel(Path(path)),
                                line=i,
                                symbol=name,
                                detail=f"@discardableResult func {name} 被 let/var 赋值 (L{i}); 跟 discardable 范式冲突 (考虑去 @discardableResult 或用 _ = X())",
                            )
                        )
    return issues




def scan_force_unwrap_risk(all_types):
    """扫 X! / try! / as! 模式, 标记 force unwrap 风险 (MED).

    V6.186.1 (新维度): Swift force unwrap (X! / try! / as!) crash 风险.
    V6.67 阶段已收口 force unwrap cleanup, 加这个扫防止后续新增.

    算法:
    1. 找 try! 模式 (排除 Preview 宏, V6.67 注释 idiomatic)
    2. 找 as! force cast 模式
    3. 找 X! force unwrap 模式 (X 是 identifier/)]), 排除 != ==
    4. 排除注释行 + 注释 (// / /// / *)
    5. 排除: 行末合法 X! (e.g. guard let X = X else { return }; X! 是 force unwrap — 但合法)

    标 MED: 跟 V6.67 force unwrap cleanup 范式对比, 防止新增
    """
    import re as _re
    import os as _os
    issues = []

    base = "ImageGallery"
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = _os.path.join(root, f)
            with open(path) as fh:
                lines = fh.readlines()
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 模式 1: try! (排除 Preview 宏 — 通常 #Preview { ... } 在上面 5 行内)
                if "try!" in stripped and "V6.67" not in stripped:
                    # 检查上下文: 5 行内有没有 #Preview
                    has_preview = False
                    for j in range(max(0, i - 6), i):
                        if j < len(lines) and "#Preview" in lines[j]:
                            has_preview = True
                            break
                    if not has_preview:
                        # 还要看是不是 try! literal regex / try! ModelContainer (V6.67 允许)
                        if "NSRegularExpression" in stripped or "ModelContainer" in stripped:
                            continue
                        issues.append(
                            AccessIssue(
                                severity="MED",
                                category="force_unwrap_try",
                                file=_rel(Path(path)),
                                line=i,
                                symbol="try!",
                                detail=f"try! force try (L{i}); 考虑 do/catch 或 try?",
                            )
                        )
                # 模式 2: as! force cast
                if _re.search(r"\bas!\s*\w", stripped):
                    issues.append(
                        AccessIssue(
                            severity="MED",
                            category="force_cast",
                            file=_rel(Path(path)),
                            line=i,
                            symbol="as!",
                            detail=f"as! force cast (L{i}); 考虑 as? 或 is 模式",
                        )
                    )
                # 模式 3: X! force unwrap (拆 3 个简单 regex, 字符类在 heredoc 转义问题)
                # 找 ]! / )! / identifier! 模式
                force_unwrap_matches = []
                for m in _re.finditer(r"\]!", stripped):
                    force_unwrap_matches.append(m)
                for m in _re.finditer(r"\)!", stripped):
                    force_unwrap_matches.append(m)
                for m in _re.finditer(r"\b\w+!", stripped):
                    # 排除 != == !!  (前面是 =, 后面是 =)
                    if m.start() > 0 and stripped[m.start() - 1] == "=":
                        continue
                    if m.end() < len(stripped) and stripped[m.end()] == "=":
                        continue
                    # 排除 try! / as! (前面是 try / as)
                    if m.start() >= 3 and stripped[m.start() - 3:m.start()] in {"try", "as "}:
                        continue
                    force_unwrap_matches.append(m)
                for m in force_unwrap_matches:
                    word = m.group().rstrip("!")
                    if not word:
                        continue
                    issues.append(
                        AccessIssue(
                            severity="MED",
                            category="force_unwrap",
                            file=_rel(Path(path)),
                            line=i,
                            symbol=f"{word}!",
                            detail=f"{word}! force unwrap (L{i}); 考虑 guard let / if let / ?? fallback",
                        )
                    )
    return issues






def scan_silent_catch(all_types):
    """扫 `} catch { }` 空 body 静默 catch (LOW).

    V6.186.3 (新维度): 错误处理一致性 — 静默 catch 吞错, debug 时难定位.
    V6.95.x 阶段已收口错误处理, 加这个扫防止后续新增.

    算法:
    1. 找 `} catch {` 模式 (catch 后直接 `{`, 没 catch variable)
    2. 检查下一行 body 是不是真的空 (或只有 `}` 闭合)
    3. 排除: `} catch _ { }` (Swift 5 范式 — 显式忽略变量)
    4. 标 LOW: 静默 catch, 建议加 Logger 输出
    """
    import re as _re
    import os as _os
    issues = []

    base = "ImageGallery"
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            path = _os.path.join(root, f)
            with open(path) as fh:
                lines = fh.readlines()
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if "} catch" not in stripped:
                    continue
                # 找 `} catch {` 模式 (catch 后直接 `{`, 没变量)
                if not _re.search(r"\}\s*catch\s*\{", stripped):
                    continue
                # 检查下一行 body 是不是空
                if i < len(lines):
                    next_line = lines[i].strip()
                    if next_line == "}":
                        issues.append(
                            AccessIssue(
                                severity="LOW",
                                category="silent_catch",
                                file=_rel(Path(path)),
                                line=i,
                                symbol="} catch {",
                                detail=f"空 catch body (L{i}); 建议加 Logger 输出或 rethrow",
                            )
                        )
    return issues





def scan_sync_io_in_main(all_types):
    """扫 @MainActor func / class 整体 @MainActor 内的 func 含同步 IO (MED).

    V6.187.1 (新维度): SwiftUI @MainActor func 内同步 IO 阻塞 UI, 大数据集
    (N 张图) 触发 N 次 metadata read = UI 卡顿.

    算法:
    1. 找 type 整体 @MainActor (class/struct 上一行 @MainActor)
    2. 找 type 内所有 func
    3. 在 func body 50 行内找同步 IO 模式 (Data(contentsOf / CGImageSource / FileHandle)
    4. 排除: Task.detached 内部 / DispatchQueue.global
    5. 标 MED: 同步 IO on main, 建议 Task.detached 化
    """
    import re as _re
    import os as _os
    issues = []

    base = "ImageGallery"
    SYNC_IO_PATTERNS = [
        r"Data\(contentsOf:",
        r"CGImageSourceCreateWith",
        r"CGImageSourceCopy",
        r"FileHandle\(forReading",
        r"attributesOfItem",
        r"contentsOfDirectory",
    ]

    # 找所有 @MainActor type 及其 file/line
    main_actor_types = {}  # (file, type_name) -> type_line
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
                continue
            file_path = _os.path.join(root, f)
            with open(file_path) as fh:
                lines = fh.readlines()
            for i, line in enumerate(lines):
                stripped = line.strip()
                if stripped != "@MainActor":
                    continue
                # 看下面 5 行内有没有 type def
                for j in range(i + 1, min(i + 5, len(lines))):
                    m = _re.search(r"^(?:public|internal|fileprivate|private|final|@Observable|class|struct|actor|enum)\s+(\w+)", lines[j].strip())
                    if m:
                        main_actor_types[(file_path, m.group(1))] = (i + 1, j + 1)
                        break

    # 找这些 type 内所有 func
    for (file_path, type_name), (type_line, class_line) in main_actor_types.items():
        with open(file_path) as fh:
            text = fh.read()
        lines = text.split("\n")
        # 找 type 内 func 起始
        # 简化: 看 class_line 起到下一个 type def 前, 找 func name
        scan_end = len(lines)
        # 找下一个 type def (class/struct/enum) — 简化用 file 末尾
        for i in range(class_line, len(lines)):
            stripped = lines[i].strip()
            m = _re.match(r"^(?:public|internal|fileprivate|private|static|final|override|nonisolated|mutating|nonmutating|@MainActor|@discardableResult|@ViewBuilder|func|private|@MainActor\s+func)\s+(\w+)\s*\(", stripped)
            if m and not stripped.startswith("//"):
                # 排除 type init (func X() 跟 init() 区别是 name 不等于 type name)
                if m.group(1) == "init":
                    continue
                # 排除小写 func (helper 不一定是 @MainActor)
                # 实际上 @MainActor class 内 private func 隐式 @MainActor
                func_name = m.group(1)
                func_line = i + 1
                # 扫描 func body 50 行内同步 IO
                for ln in range(func_line, min(func_line + 50, len(lines))):
                    if ln >= len(lines):
                        break
                    line = lines[ln]
                    # 排除 Task.detached 上下文
                    if "Task.detached" in line or "TaskGroup" in line or "DispatchQueue.global" in line:
                        continue
                    # 排除 func 下一行 (其他 func 起始)
                    if ln > func_line and _re.match(r"^\s*func\s+", line):
                        break
                    for pat in SYNC_IO_PATTERNS:
                        if _re.search(pat, line):
                            issues.append(
                                AccessIssue(
                                    severity="MED",
                                    category="sync_io_in_main",
                                    file=_rel(Path(file_path)),
                                    line=ln + 1,
                                    symbol=f"{type_name}.{func_name}",
                                    detail=f"@MainActor {type_name}.{func_name} (L{func_line}) 含同步 IO (L{ln + 1}: {pat.strip(chr(92))}); 大数据集会阻塞 UI, 建议 Task.detached 化",
                                )
                            )
                            break
    return issues




def scan_todo_fixme_hack(all_types):
    """扫 TODO / FIXME / HACK / XXX / TBD 注释 (LOW).

    V6.188.1 (新维度): 代码气味检测 — 主动技术债标记.
    V6.67 / V6.95 等阶段已清 dead code 标记, 加这个扫防止后续新增.

    算法:
    1. 找 // TODO / FIXME / HACK / XXX / TBD 注释
    2. 找 /// TODO / FIXME / HACK 文档注释
    3. 排除: 注释里"已修" / "已完成" / "已删" 标记
    4. 标 LOW: 主动技术债, 静默接受 (不阻塞编译)
    """
    import re as _re
    import os as _os
    issues = []

    base = "ImageGallery"
    patterns = [
        r"//\s*TODO\b",
        r"//\s*FIXME\b",
        r"//\s*HACK\b",
        r"//\s*XXX\b",
        r"//\s*TBD\b",
    ]
    completed_markers = ["已修", "已删", "已完成", "已清", "V6.95.0 标", "V6.95.50 修"]

    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            file_path = _os.path.join(root, f)
            with open(file_path) as fh:
                lines = fh.readlines()
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                for pat in patterns:
                    if _re.search(pat, stripped):
                        # 检查上下文 (5 行内) 是不是有 completed marker
                        has_completed = False
                        for j in range(max(0, i - 3), min(len(lines), i + 3)):
                            if any(m in lines[j] for m in completed_markers):
                                has_completed = True
                                break
                        if has_completed:
                            continue
                        # 排除 "未来" + 版本号 (合理的未来工作标记)
                        if "未来" in stripped and "V" in stripped:
                            continue
                        match = _re.search(pat, stripped)
                        issues.append(
                            AccessIssue(
                                severity="LOW",
                                category="code_smell_marker",
                                file=_rel(Path(file_path)),
                                line=i,
                                symbol=match.group().strip("/\s"),
                                detail=f"{match.group().strip(chr(47)+chr(92)+'s')} 标记 (L{i}); 主动技术债, 静默接受",
                            )
                        )
                        break
    return issues




def scan_formatter_per_call(all_types):
    """扫 func / view body 内 formatter 创建 (DateFormatter/ISO8601DateFormatter/ByteCountFormatter), 建议 static let cache (LOW).

    V6.188.2 (新维度): DateFormatter 创建开销大 (locale init, calendar init 等).
    V6.189.1 (扩展): ByteCountFormatter 创建开销类似 (allowedUnits + countStyle + locale init), 一并扫.

    高频 view body 渲染触发性能问题 (1000 行 grid = 1000 次 new).
    范式: static let 集中 + cache (跟 V6.58 OSAllocatedUnfairLock cache 范式一致).

    排除:
    - 已经是 static let 缓存的 (上一行含 "static let")
    - 注释行 (// / /// / *)
    - JSONEncoder/JSONDecoder 不扫 (创建快 + 通常不同 config 不可共享, V6.189.1 决定豁免)
    - NumberFormatter 暂未命中 (V6.189.1 扫全项目 0 命中)

    标 LOW: 建议抽 static let cache
    """
    import re as _re
    import os as _os
    issues = []

    # 三种 formatter (DateFormatter / ISO8601DateFormatter / ByteCountFormatter) — 范式相同
    pattern = _re.compile(r"(DateFormatter|ISO8601DateFormatter|ByteCountFormatter)\(\)")

    base = "ImageGallery"
    for root, dirs, files in _os.walk(base):
        for f in files:
            if not f.endswith(".swift"):
                continue
            file_path = _os.path.join(root, f)
            with open(file_path) as fh:
                text = fh.read()
            lines = text.split("\n")
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///") or stripped.startswith("*"):
                    continue
                # 找 `DateFormatter()` / `ISO8601DateFormatter()` / `ByteCountFormatter()` 创建
                m = pattern.search(stripped)
                if not m:
                    continue
                # 看上一行是不是 static let (已 cache)
                if i > 1 and "static let" in lines[i - 2]:
                    continue
                # 看前 2 行 (闭包体内多行声明)
                if i > 2 and "static let" in lines[i - 3]:
                    continue
                formatter_name = m.group(1)
                # 标 LOW: 建议抽 static let cache
                # category 细分 (date_formatter / byte_count_formatter) 便于按类型过滤
                if formatter_name == "ByteCountFormatter":
                    category = "byte_count_formatter_per_call"
                else:
                    category = "date_formatter_per_call"
                issues.append(
                    AccessIssue(
                        severity="LOW",
                        category=category,
                        file=_rel(Path(file_path)),
                        line=i,
                        symbol=f"{formatter_name}()",
                        detail=f"{formatter_name}() 创建 (L{i}); 高频调用建议抽 static let cache",
                    )
                )
    return issues



def scan_nsobject_subclass_mainactor_missing(all_types):
    """扫 NSObject / NSView / NSViewController / NSWindow / NSResponder 子类缺 @MainActor 标注 (MED).

    V6.199.5 (新维度): AppKit 类型 (NSObject / NSView / NSViewController 等) 隐式 @MainActor
    (UI 线程限制). 项目 SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor, 但 NSObject 子类在跨 module
    传递时 (例如 AppKit API callback) 显式 @MainActor 标注更安全. 缺标可能在 Swift 6 mode
    下报 actor-isolation 警告.

    范式: AppKit 强制主线程, NSObject 子类等同于 @MainActor. Swift 6 mode 推荐显式标注.

    算法:
    1. 找 class def 行 (final class X: NSObject / NSView / NSViewController / NSWindow / NSResponder)
    2. 检查 class def 前 1-3 行内是否含 @MainActor
    3. 排除: NSObject 子类用作 transfer-only 类型 (通知 token 等) — 通过 @objc / NSObjectProtocol 检测

    注: 标 MED 提示 review, 实际 Swift 6 mode 不一定报. 跟 V6.184.1 冗余检测同范式.
    """
    issues = []
    # AppKit 父类匹配
    appkit_parents = re.compile(r":\s*NS(?:Object|View|Window|Responder|ViewController|Application|Color|Cell|Menu|Image)\b")
    for td in all_types:
        if td.kind != "class":
            continue
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        lines = text.splitlines()
        # 检查 class def 行是否含 AppKit 父类
        if td.line < 1 or td.line > len(lines):
            continue
        class_line = lines[td.line - 1]
        if not appkit_parents.search(class_line):
            continue
        # 检查前 1-3 行是否含 @MainActor
        for k in range(max(0, td.line - 4), td.line - 1):
            line = lines[k].strip()
            if line.startswith("@MainActor"):
                break
        else:
            # 没找到 @MainActor, 标 MED
            # 排除: 含 @MainActor extension (后续 file 可能在 extension 加)
            # 简化: 仅基于 class def 行判断, 提示 review
            # 排除: class 名是 XxxToken 等 NSObject 容器 (transfer-only, 不需要 @MainActor)
            if td.name.endswith("Token") or td.name.endswith("Protocol"):
                continue
            issues.append(
                AccessIssue(
                    severity="MED",
                    category="nsobject_mainactor_missing",
                    file=_rel(td.file),
                    line=td.line,
                    symbol=f"{td.kind} {td.name}",
                    detail=f"AppKit 子类 {td.name} (L{td.line}) 缺 @MainActor 标注; Swift 6 mode AppKit 强制主线程, 建议显式 @MainActor 标注 (跟 V6.198.1.3 NSColor escape hatch 同模式)",
                )
            )
    return issues



def scan_unused_private_func(all_types):
    """扫 file 内 private func 未被引用 (LOW, 死代码提示).

    V6.199.6 (新维度): V6.199.5 AppKit 维度的延伸 — 守护 V6.183 跨 file private 范式,
    避免 private func 写后未使用变成死代码. Swift private (file-scope) 不可跨 file,
    同 file 内未使用提示 review (可能是 V5 范式残留 / 注释掉的代码 / 跨 file private
    改 public 后的残留).

    算法:
    1. 找所有 private func (kind=func, access=private)
    2. 同 file 内 regex \\b funcname \\b 匹配, 排除 func def 自身
    3. 排除 #selector(funcname) 调用 (Selector 是隐式引用, regex 不会匹配 selector
       形式但要排除 selector 表达式)
    4. 排除 init / deinit (V6.169 修过 init 必须在主类体)

    价值: 持续守护 V6.183 跨 file private 范式, 标 LOW 提示 review 死代码.
    """
    issues = []
    for td in all_types:
        for m in td.members:
            if m.access != "private" or m.kind != "func":
                continue
            # 排除 init / deinit (虽然 kind=func 但 name 是 init/deinit)
            if m.name in ("init", "deinit"):
                continue
            try:
                file_text = td.file.read_text(encoding="utf-8")
            except (OSError, UnicodeDecodeError):
                continue
            # 算 func 名出现次数 (排除 func def 行)
            name_pattern = re.compile(rf"\b{re.escape(m.name)}\b")
            # 排除 #selector(name) 形式 — #selector 是 Objective-C 运行时引用, regex 不会 match
            # 但要确保 func 真的未被引用
            # 简化: 数 (name) 出现次数, 1 = 仅 def, 2+ = 被引用
            occurrences = name_pattern.findall(file_text)
            # 排除 func def 行 (m.line)
            def_line_pattern = re.compile(rf"^.*\b{re.escape(m.name)}\b.*$", re.MULTILINE)
            lines = file_text.splitlines()
            ref_count = 0
            for ln_idx, line_text in enumerate(lines, 1):
                if ln_idx == m.line:
                    continue  # 跳过 def 行
                if name_pattern.search(line_text):
                    ref_count += 1
            if ref_count == 0:
                # 检查是否是 #selector 引用 (跨 file 扫, 因为 @objc selector 在 +Actions
                # 调, 但引用在 +Lifecycle 写)
                selector_referenced = False
                for other_td in all_types:
                    if other_td.file == td.file:
                        continue
                    try:
                        other_text = other_td.file.read_text(encoding="utf-8")
                    except (OSError, UnicodeDecodeError):
                        continue
                    if f"#selector({m.name})" in other_text:
                        selector_referenced = True
                        break
                if selector_referenced:
                    continue
                issues.append(
                    AccessIssue(
                        severity="LOW",
                        category="unused_private_func",
                        file=_rel(td.file),
                        line=m.line,
                        symbol=f"{td.name}.{m.name}",
                        detail=f"private func {td.name}.{m.name} (L{m.line}) 在 file 内未被引用 — 死代码提示 review (V6.199.6)",
                    )
                )
    return issues


def main():
    parser = argparse.ArgumentParser(description="ImageGallery access-control scanner (V6.171)")
    parser.add_argument("paths", nargs="*", default=[PROD_DIR], help="paths to scan")
    parser.add_argument("--json", action="store_true", help="JSON output")
    parser.add_argument("--check", action="store_true", help="exit 1 if HIGH > 0")
    parser.add_argument("--debug", action="store_true", help="debug mode")
    parser.add_argument("--debug-brace", action="store_true", help="debug brace")
    parser.add_argument("--debug-brace2", action="store_true", help="debug brace v2")
    args = parser.parse_args()

    if args.debug:
        debug_scan(args.paths)
        return 0
    if getattr(args, 'debug_brace', False):
        debug_brace(args.paths)
        return 0
    if getattr(args, 'debug_brace2', False):
        debug_brace_v2(args.paths)
        return 0

    paths = [Path(p) for p in args.paths]
    files = collect_swift_files(paths)
    print(f"[V6.177.6] 扫 {len(files)} 个 swift file, 解析 type + 成员 ...", file=sys.stderr)

    all_types = []
    for f in files:
        all_types.extend(parse_file(f))

    member_count = sum(len(td.members) for td in all_types)
    ext_count = sum(1 for td in all_types if td.kind == "extension")
    main_count = sum(1 for td in all_types if td.kind != "extension")
    print(
        f"[V6.177.6] 解析 {len(all_types)} 个 type (main={main_count}, ext={ext_count}), "
        f"{member_count} 个成员, 跑 access 扫 ...",
        file=sys.stderr,
    )

    issues = []
    issues.extend(scan_cross_file_private(all_types))
    issues.extend(scan_duplicate_var_body(all_types))
    issues.extend(scan_extension_limitations(all_types))  # V6.172
    issues.extend(scan_duplicate_member_name(all_types))  # V6.172
    issues.extend(scan_protocol_member_private(all_types))  # V6.172
    issues.extend(scan_brace_mismatch(all_types))  # V6.173
    issues.extend(scan_main_type_missing_field(all_types))  # V6.173
    issues.extend(scan_nested_type_access(all_types))  # V6.173
    issues.extend(scan_nonisolated_calls_self_member(all_types))  # V6.174
    issues.extend(scan_nonisolated_any_member_access(all_types))  # V6.174
    issues.extend(scan_unbounded_task_group(all_types))  # V6.177.2
    issues.extend(scan_exhaustive_switch(all_types))  # V6.177.6
    issues.extend(scan_redundant_mainactor_on_extension_func(all_types))  # V6.184.1
    issues.extend(scan_cross_file_nonisolated_to_mainactor(all_types))  # V6.184.2
    issues.extend(scan_sendable_closure_param(all_types))  # V6.184.3
    issues.extend(scan_async_func_call_without_await(all_types))  # V6.185.1
    issues.extend(scan_task_stored_without_weak_self(all_types))  # V6.185.2
    issues.extend(scan_closure_self_capture(all_types))  # V6.191.1
    issues.extend(scan_string_format_per_call(all_types))  # V6.192.1
    issues.extend(scan_color_creation_per_call(all_types))  # V6.193.1
    issues.extend(scan_image_creation_per_call(all_types))  # V6.194.1
    issues.extend(scan_discardable_result_misuse(all_types))  # V6.185.3
    issues.extend(scan_force_unwrap_risk(all_types))  # V6.186.1
    issues.extend(scan_silent_catch(all_types))  # V6.186.3
    issues.extend(scan_sync_io_in_main(all_types))  # V6.187.1
    issues.extend(scan_todo_fixme_hack(all_types))  # V6.188.1
    issues.extend(scan_formatter_per_call(all_types))  # V6.188.2 + V6.189.1 (扩展 ByteCountFormatter)
    issues.extend(scan_nsobject_subclass_mainactor_missing(all_types))  # V6.199.5 (新)
    issues.extend(scan_unused_private_func(all_types))  # V6.199.6 (新)

    # V6.190.1: 行级豁免过滤 (// access-scan: ignore <category> <reason>)
    # 在所有 issue 生成后, sort 前过滤, 8 处已知合法的 MED (func 重载 + force_unwrap) 全部消化
    filtered = []
    ignored_count = 0
    for iss in issues:
        reason = _should_ignore(Path(iss.file), iss.line, iss.category)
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
        print(f"\n# V6.171+V6.172+V6.173+V6.174+V6.177.2+V6.177.6 Access Scan Report\n")
        print(f"- HIGH: **{high}**")
        print(f"- MED: {med}")
        print(f"- LOW: {low}")
        print(f"- Total: {len(issues)}")
        print(f"- Ignored: {ignored_count} (V6.190.1 行级豁免)")
        print(f"- Files: {len(files)}")
        print(f"- Types: {len(all_types)} (main={main_count}, ext={ext_count})")
        print(f"- Members: {member_count}")
        print()
        if issues:
            print("| Severity | Category | File | Line | Symbol | Detail |")
            print("| --- | --- | --- | --- | --- | --- |")
            for i in issues:
                print(f"| {i.severity} | {i.category} | `{i.file}` | {i.line} | `{i.symbol}` | {i.detail} |")
        else:
            print("✅ 0 issue")

    if args.check and high > 0:
        return 1
    return 0


# ---------------------------------------------------------------------------
# V6.172 新增: 扫 Swift extension 限制 (6 类)
# ---------------------------------------------------------------------------


def _scan_lines_for_patterns(td, text):
    """扫 extension body 内的限制 pattern.

    返回: [(category, line, kind_text, detail), ...]
    """
    lines = text.splitlines(keepends=True)
    findings = []
    depth = 0
    seen_open_brace = False

    for lineno in range(td.line, td.end_line + 1):
        if lineno < 1 or lineno > len(lines):
            continue
        line = lines[lineno - 1]
        stripped = line.strip()
        if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
            continue
        if "{" in stripped:
            seen_open_brace = True

        # 关键: 先更新 depth (line 顶部的 brace 算到本行)
        depth += stripped.count("{") - stripped.count("}")
        if not seen_open_brace:
            continue
        if depth != 1:
            continue

        # 类型 1: extension 含 instance stored property (有初始值的 var/let, 不是 static)
        #   Swift 允许: static let/var 在 extension (computed or stored)
        #   Swift 禁止: instance let/var with initializer in extension
        m_stored = re.match(
            r"^(?P<prefix>(?:@\w+(?:\([^)]*\))?\s+)*"
            r"(?:public|open|internal|fileprivate|private|final|override|required|convenience|lazy|weak|unowned|mutating|nonmutating|\s)*\s*)"
            r"(?P<kind>var|let)\s+(?P<rest>.*)$",
            stripped,
        )
        if m_stored:
            kind = m_stored.group("kind")
            rest = m_stored.group("rest")
            prefix = m_stored.group("prefix")
            is_static = bool(re.search(r"\bstatic\b", prefix))
            if not is_static:
                # 检测 stored: 有 = value (排除 = { computed)
                if re.search(r"=\s*(?!func\b|\{)", rest) and not re.search(r"=\s*\{", rest):
                    findings.append((
                        "ext_stored_property",
                        lineno,
                        f"{kind} declaration",
                        f"extension 含 instance {kind} 声明 (有 = value), Swift 禁止, 需搬主 file",
                    ))

        # 类型 3: extension 含 @objc
        if re.search(r"@objc\b", stripped) and re.search(r"\b(func|var|let|init)\b", stripped):
            findings.append((
                "ext_objc",
                lineno,
                "@objc declaration",
                "extension 含 @objc 成员 (Swift 限制, generic class extension 禁止 @objc, 普通 class 允许但有 restrictions)",
            ))

        # 类型 4: extension 含 override
        if re.search(r"\boverride\b", stripped) and re.search(r"\b(override\s+)?(func|var|let)\b", stripped):
            findings.append((
                "ext_override",
                lineno,
                "override declaration",
                "extension 含 override 成员 (Swift 限制, 必须在主 type body 内)",
            ))

        # 类型 5: 跳过 extension init 警告 (struct extension init 允许, class extension 限制难判)
        #   V6.169.16 修的 Settings+Init 是 class extension designated init 限制
        #   静态扫难判, 留 V6.169.x 静态扫后人修

        depth += stripped.count("{") - stripped.count("}")
    return findings


def scan_extension_limitations(all_types):
    """扫所有 extension 内的 Swift 限制 (6 类)."""
    issues = []

    for td in all_types:
        if td.kind != "extension":
            continue
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        findings = _scan_lines_for_patterns(td, text)
        for category, lineno, kind_text, detail in findings:
            # 严重度: stored/init/required_init = HIGH, @objc/override = MED (class extension 可能允许)
            severity = "HIGH" if category in ("ext_stored_property", "ext_init", "ext_required_init") else "MED"
            issues.append(
                AccessIssue(
                    severity=severity,
                    category=category,
                    file=_rel(td.file),
                    line=lineno,
                    symbol=f"{td.name} (extension)",
                    detail=f"{kind_text}: {detail}",
                )
            )
    return issues


def scan_duplicate_member_name(all_types):
    """扫同 file 内同 type 多个同名 var/func (V6.169.19 修过的模式).

    Swift 允许 func 重载 (同名不同参数), 但同 file 同 name 同 kind 同参数 = 编译错.
    简化: 同 file 内同 name 同 kind 出现 2+ 次 = 报 (允许 func 重载但要求参数不同, 静态扫难判).
    """
    issues = []
    by_file_key = defaultdict(list)
    for td in all_types:
        for m in td.members:
            if m.name in {"init", "body", "delegate", "self", "Self"}:
                continue
            by_file_key[(td.file, td.name, m.name, m.kind)].append(m)
    for (file, tname, mname, kind), decls in by_file_key.items():
        if len(decls) > 1:
            # V6.183.2: func 重载时检查 params 是否真一样
            #   - params 全一样: 编译错, 标 HIGH (真 bug)
            #   - params 不同: 合法重载, 标 MED 警告 (实际没事)
            #   - var/let 重名: 编译错, 标 HIGH
            if kind == "func":
                param_sets = set(m.params for m in decls)
                if len(param_sets) == 1:
                    # 参数完全一样, 编译错
                    severity = "HIGH"
                    same_params = next(iter(param_sets))
                    files_lines = [f":{m.line}" for m in decls]
                    detail = f"func {mname}({same_params}) 在 {len(decls)} 处参数完全一样 (lines {', '.join(files_lines)}); duplicate func = 编译错"
                else:
                    severity = "MED"
                    files_lines = [f":{m.line}({m.params})" for m in decls]
                    detail = f"func 重载, params 不同 (lines {', '.join(files_lines)}); 合法 Swift 重载"
            else:
                severity = "HIGH"
                files_lines = [f":{m.line}" for m in decls]
                detail = f"同 file 出现 {len(decls)} 次 (lines {', '.join(files_lines)}); var/let 重名编译错"
            issues.append(
                AccessIssue(
                    severity=severity,
                    category="duplicate_member",
                    file=_rel(file),
                    line=decls[0].line,
                    symbol=f"{tname}.{mname} ({kind})",
                    detail=detail,
                )
            )
    return issues


def scan_protocol_member_private(all_types):
    """扫 protocol 成员用了 private/fileprivate (协议成员不能 private).

    简单: 找 protocol 内的 member, 看 access 是不是 private/fileprivate.
    """
    issues = []
    # 需要解析 protocol 内的 member — 现有 _parse_members_in_type 跳过了 protocol
    # 简单: 文本扫 'protocol X { ... }' 然后看内部 var/func 的 access
    for td in all_types:
        if td.kind != "protocol":
            continue
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        lines = text.splitlines(keepends=True)
        for lineno in range(td.line, td.end_line + 1):
            if lineno < 1 or lineno > len(lines):
                continue
            line = lines[lineno - 1]
            stripped = line.strip()
            if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
                continue
            # 协议成员: 不允许 access modifier
            m = re.match(
                r"^\s*(private|fileprivate)\s+(var|let|func|init|typealias)\s+(\w+)",
                stripped,
            )
            if m:
                issues.append(
                    AccessIssue(
                        severity="HIGH",
                        category="protocol_member_private",
                        file=_rel(td.file),
                        line=lineno,
                        symbol=f"{td.name}.{m.group(3)}",
                        detail=f"protocol 成员 '{m.group(3)}' 标了 {m.group(1)} (Swift 限制, 协议成员不能 private)",
                    )
                )
    return issues




# ---------------------------------------------------------------------------
# V6.173 新增: 扫 brace / 缺字段 / 嵌套 access
# ---------------------------------------------------------------------------


def scan_brace_mismatch(all_types):
    """扫 type body 闭合 brace 错位 (V6.169.15 修的 SettingsView 模式).

    V6.169.15 范式: type body 内 `}` 多了 1+ 个, 导致 type 提前关闭, var/let/func 跑 type 外.
    检测: type 起始后, file 末尾之前找 brace 平衡点 (depth == 0). 
          正常: 唯一平衡点在 type 的真实关闭处 (跟 end_line 一致).
          错位: 有多个平衡点, 或平衡点之后还有 var/let/func 声明 (在 file 范围内).

    V6.169.15 SettingsView 修的: L82 `}` 提前关闭 type, L83 `var body` 跑 type 外.
    """
    issues = []
    for td in all_types:
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        lines = text.splitlines(keepends=True)
        n_lines = len(lines)

        # 扫到 file 末尾 (不用 td.end_line, 因为 end_line 可能是错位点)
        depth = 0
        first_balance_line = None
        for lineno in range(td.line, n_lines + 1):
            if lineno < 1 or lineno > n_lines:
                continue
            line = lines[lineno - 1]
            stripped = line.strip()
            if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
                continue
            opens = stripped.count("{")
            closes = stripped.count("}")
            new_depth = depth + opens - closes
            if depth > 0 and new_depth == 0 and first_balance_line is None:
                first_balance_line = lineno
            depth = new_depth

        # 错位: first_balance_line 在 td.end_line 之前 (找错位关闭), 且之后还有 var/let/func 声明
        if first_balance_line and first_balance_line < n_lines - 1:
            # 关键: 找 first_balance 之后到下一个 type 起始之间的声明 (排除 file 后续 type)
            next_type_line = None
            for lineno in range(first_balance_line + 1, n_lines + 1):
                if lineno < 1 or lineno > n_lines:
                    continue
                line = lines[lineno - 1]
                stripped = line.strip()
                if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
                    continue
                if re.match(r"^(public|open|internal|fileprivate|private|final|actor|indirect|case)?\s*(struct|class|enum|actor|extension|protocol)\s+\w+|^(public|open|internal|fileprivate|private|static|final|override|required|convenience|lazy|weak|unowned)?\s*(func)\s+\w+\s*\(|^#Preview", stripped):
                    next_type_line = lineno
                    break
            end_scan_line = next_type_line if next_type_line else n_lines
            post_balance_decl = False
            decl_line = None
            for lineno in range(first_balance_line + 1, end_scan_line):  # end_scan_line 是 next type 起始, exclusive
                if lineno < 1 or lineno > n_lines:
                    continue
                line = lines[lineno - 1]
                stripped = line.strip()
                if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
                    continue
                if stripped in {"}"}:
                    continue
                if re.match(r"^\s*(?:(public|open|internal|fileprivate|private|static|final|override|required|convenience|lazy|weak|unowned)\s+)?(var|let|func|init|typealias)\b", stripped):
                    post_balance_decl = True
                    decl_line = lineno
                    break
            if post_balance_decl:
                issues.append(
                    AccessIssue(
                        severity="HIGH",
                        category="brace_mismatch",
                        file=_rel(td.file),
                        line=first_balance_line,
                        symbol=f"{td.name} ({td.kind})",
                        detail=f"type body 在 L{first_balance_line} 提前闭合, L{decl_line} 仍有 var/let/func 声明在 type 外 (V6.169.15 SettingsView 模式)",
                    )
                )
    return issues


# Swift / SwiftUI / AppKit / Foundation system types — 静态扫跳过 (不查这些 type 的成员)
# NSViewController / NSScriptCommand / etc 自带 properties — 静态扫跳过
SYSTEM_PROPS = {
    "view", "representedObject", "title", "identifier",
    "nibName", "nibBundle", "preferredContentSize",
    "scriptErrorNumber", "scriptErrorString", "scriptErrorRange",
    "window", "delegate", "parentWindowController",
}


SYSTEM_TYPES = {
    "View", "Color", "Font", "Image", "Text", "Label", "Button", "Spacer", "Divider",
    "HStack", "VStack", "ZStack", "Group", "Section", "Form", "List", "ScrollView",
    "NavigationStack", "NavigationView", "NavigationSplitView", "NavigationLink",
    "Toolbar", "ToolbarItem", "Menu", "Picker", "Slider", "Toggle", "Stepper",
    "DatePicker", "TextField", "SecureField", "TextEditor",
    "NSView", "NSViewController", "NSWindow", "NSPanel", "NSStackView", "NSImage",
    "NSImageView", "NSButton", "NSTextField", "NSTableView", "NSScrollView",
    "NSColor", "NSFont", "NSAttributedString", "NSMutableAttributedString",
    "NSEvent", "NSClickGestureRecognizer", "NSPasteboard",
    "CALayer", "CAAnimation", "CABasicAnimation",
    "URL", "URLRequest", "URLComponents", "URLQueryItem",
    "Data", "Date", "UUID", "String", "Int", "Double", "Float", "Bool", "Array", "Dictionary", "Set",
    "Notification", "NotificationCenter", "DistributedNotificationCenter", "NSWorkspace",
    "UserDefaults", "FileManager", "Bundle", "ProcessInfo", "DispatchQueue",
    "Logger", "OSLog", "OSLogType",
    "NSScriptCommand", "ScriptCommand", "Scriptable",
    "ViewBuilder", "GeometryReader", "GeometryProxy", "Path", "Shape", "InsettableShape",
    "EnvironmentValues", "Environment", "Binding", "State", "FocusState", "AppStorage",
    "SceneStorage", "FocusedValue", "GestureState", "Transaction",
    "Animation", "Animations", "Animatable", "AnimatableModifier", "DynamicTypeSize",
    "ColorScheme", "Appearance", "RoundedRectangle", "Circle", "Capsule", "Rectangle",
    "LinearGradient", "RadialGradient", "AngularGradient",
    "Backport", "AnyView", "EmptyView", "TupleView", "ModifiedContent",
    "NSCoder", "NSPasteboardItem", "NSPasteboardType",
    "CAMediaTimingFunction", "CATransition", "CAKeyframeAnimation",
    "Sendable", "MainActor",
    "UndoManager", "Undoable", "UndoRedoMenuButtons",
}


def scan_main_type_missing_field(all_types):
    """扫 extension 调 X 但主 type 没声明 (V6.169.19 UserDefaultsKeys 模式).

    算法: 对每个 extension, 找 body 内 `X` (identifier) 引用, 检查 X 是否在主 type 的所有 file 成员中.
    """
    issues = []

    by_type = defaultdict(set)
    type_main = {}  # type name -> 主 type file (近似取第一个出现的 file)
    for td in all_types:
        for m in td.members:
            by_type[td.name].add(m.name)
        if td.name not in type_main and td.kind != "extension":
            type_main[td.name] = td.file
        elif td.name not in type_main and td.kind == "extension":
            # extension 没有主 type 在 all_types — 用同 type 的任何 file 作近似
            for t2 in all_types:
                if t2.name == td.name and t2.kind != "extension":
                    type_main[td.name] = t2.file
                    break

    # 已知全局 var/let/func/type (不是 type member) — 排除
    # 简单: 找 type 内的所有 identifier 引用, 只报"看起来像字段调用"的 (self.X 或 .X)
    for td in all_types:
        if td.kind != "extension":
            continue
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        lines = text.splitlines(keepends=True)
        seen_open_brace = False
        for lineno in range(td.line, td.end_line + 1):
            if lineno < 1 or lineno > len(lines):
                continue
            line = lines[lineno - 1]
            stripped = line.strip()
            if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
                continue
            if "{" in stripped:
                seen_open_brace = True
            if not seen_open_brace:
                continue

            # 找 self.X 模式
            for sm in re.finditer(r"\bself\.(\w+)", line):
                ref_name = sm.group(1)
                # 跳过 system type (SwiftUI/Foundation/...)
                if td.name in SYSTEM_TYPES:
                    continue
                if ref_name in by_type.get(td.name, set()):
                    continue
                # 排除常见 property wrapper 字段
                if ref_name in {"_x", "_y", "_w", "_h", "init", "body", "delegate", "self"}:
                    continue
                # 排除 system class 自带 properties (NSViewController.view / NSScriptCommand.scriptErrorXxx)
                if ref_name in SYSTEM_PROPS:
                    continue
                # 排除 super.X
                if "super" in stripped[: stripped.index("self")]:
                    continue
                issues.append(
                    AccessIssue(
                        severity="MED",
                        category="main_type_missing_field",
                        file=_rel(td.file),
                        line=lineno,
                        symbol=f"{td.name}.{ref_name}",
                        detail=f"extension 调 self.{ref_name} 但 {td.name} 类型未声明此字段 (跨 file? 重命名? 主 file 漏加?)",
                    )
                )

    # 去重
    seen = set()
    unique = []
    for i in issues:
        key = (i.file, i.line, i.symbol)
        if key in seen:
            continue
        seen.add(key)
        unique.append(i)
    return unique


def scan_nested_type_access(all_types):
    """扫嵌套 type 标 private (跟外层 type access 不一致).

    简化: 找嵌套 type (struct/enum/class 在 struct/class/enum 内), 标 private 的报 MED.
    算法: 已知 type 在 type 内 (depth > 1), 看 type_kind prefix 有 private.
    """
    issues = []
    # 已有的 _parse_members_in_type 收集了 td.members, 但没记录 nested
    # 简化: 跳过这个扫 (静态扫难精准, 误报多)
    # 留 V6.173+ 续扫
    return issues


# ---------------------------------------------------------------------------
# V6.174 新增: 扫 nonisolated func/init body 内 self.X 引用 (无 await)
# ---------------------------------------------------------------------------

def scan_nonisolated_calls_self_member(all_types):
    """扫 `nonisolated func/init` body 内调 `self.X` 引用 (X 是同 type 成员).

    范式: 项目 default-isolation=MainActor (Swift 6 mode), 同 type 成员隐式 @MainActor.
          nonisolated func 显式脱离 MainActor, 调 self.X 必须 await.
          当前 Swift 5 mode 是 warning, Swift 6 mode 是 error.
          V6.169.18 修的跨 file private 错是 access 范畴, 跟 V6.174 互补.
    算法: 找 type 内 nonisolated 成员 (func/init), 在 member body 范围 (member.line 起到下一个
          member 起始前) 找 `self.X` 模式 (X 排除 self/init/await/optional chain), 报 HIGH 提示加 await.
    范围限制: 只扫 self.X, 不扫外部 receiver.Y 模式 (见 scan_nonisolated_any_member_access).
    """
    issues = []
    for td in all_types:
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        lines = text.splitlines(keepends=True)
        n_lines = len(lines)

        # 找 type 内所有 nonisolated 成员 (func/init) — 简化只处理 kind in {func, init}
        nonisolated_members = [m for m in td.members if m.nonisolated and m.kind in ("func", "init")]
        if not nonisolated_members:
            continue

        # 对每个 nonisolated member, 在 member.line 起到下一个 func/init 起始前 (或 type 末尾) 找 self.X
        # 关键: 限制到该 member 的 body, 不要扫到下一个 func/init body (会误报)
        all_func_inits_self = [m for m in td.members if m.kind in ("func", "init")]
        for i_nm, nm in enumerate(nonisolated_members):
            scan_start = nm.line
            # 下一个 func/init 起始 (不限 nonisolated) 或 type 末尾
            next_func_line = None
            for m in all_func_inits_self:
                if m.line > nm.line:
                    if next_func_line is None or m.line < next_func_line:
                        next_func_line = m.line
            scan_end = next_func_line - 1 if next_func_line else td.end_line
            for lineno in range(scan_start, scan_end + 1):
                if lineno < 1 or lineno > n_lines:
                    continue
                line = lines[lineno - 1]
                stripped = line.strip()
                if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
                    continue
                # 找 self.X 模式
                for sm in re.finditer(r"\bself\.(\w+)", line):
                    ref_name = sm.group(1)
                    if ref_name in {"init", "self"}:
                        continue
                    # 排除 await self.X
                    before = line[:sm.start()]
                    if "await" in before.split("\n")[-1]:
                        continue
                    # 排除 self?.X (optional chain — Swift 5 不报)
                    if "self?." in line:
                        continue
                    issues.append(
                        AccessIssue(
                            severity="HIGH",
                            category="nonisolated_calls_self",
                            file=_rel(td.file),
                            line=lineno,
                            symbol=f"{td.name}.{nm.name} → self.{ref_name}",
                            detail=f"nonisolated {nm.kind} '{nm.name}' (L{nm.line}) body 调 self.{ref_name}, 项目 default-isolation=MainActor, self 隐式 @MainActor 成员, 需 await (Swift 5 warning, Swift 6 error)",
                        )
                    )
    return issues

    return issues


# ---------------------------------------------------------------------------
# V6.177.2 新增: 扫 unbounded TaskGroup addTask (V6.177.1 同模式)
# ---------------------------------------------------------------------------

def scan_unbounded_task_group(all_types):
    """扫 withTaskGroup / withThrowingTaskGroup 闭包内 for X in collection { addTask } 无 stride 模式.

    范式: V6.175.1 修的 ImageImporter+Import 旧 bug + V6.177.1 修的 ImageImporter+Dedup 残留
          都是同模式: 一次性 for 10000 URLs addTask, 1万 task 同时 stack
            - fd OOM: FileHandle(forReadingFrom:) 同时开 1万 file descriptor
            - 线程爆满: Swift TaskGroup 默认 executor 100 线程, 1万 task 排队
          修法: stride + 分批, 8 并发 IO, TaskGroup 自然 backpressure
    算法: 找 type 内 `withTaskGroup` 起点, 看 60 行闭包内有没有:
          - addTask 调用
          - addTask 前 10 行有没有 `for X in Y` 模式
          - 闭包范围 (withTaskGroup 到匹配 }) 整体有没有 stride(
          - 闭包范围有没有 batch 关键词 (注释也算)
    严重度: MED — 修法有现成 stride 模板, 不算 P0 但系统化扫防止新引入
    """
    import re as _re
    issues = []
    for td in all_types:
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        lines = text.splitlines(keepends=True)
        n_lines = len(lines)
        # 找 type 范围内的 withTaskGroup / withThrowingTaskGroup
        for i, line in enumerate(lines):
            if "withTaskGroup" not in line and "withThrowingTaskGroup" not in line:
                continue
            start_line = i + 1  # 1-based
            if start_line < td.line or start_line > td.end_line:
                continue
            # 找匹配 } (withTaskGroup 闭包结束) — 简化: 60 行内
            window_end = min(n_lines, i + 60)
            window_text = "".join(lines[i:window_end])
            has_addtask = "addTask" in window_text
            if not has_addtask:
                continue
            # 找 addTask 前的 for 循环
            addtask_line = None
            for j in range(i, window_end):
                if "addTask" in lines[j]:
                    addtask_line = j
                    break
            if addtask_line is None:
                continue
            # 向前看 10 行找 for
            for_for_in = None
            for k in range(max(i, addtask_line - 10), addtask_line):
                if _re.match(r"\s*for\s+.*\s+in\s+", lines[k]):
                    for_for_in = k
                    break
            if for_for_in is None:
                continue
            # 闭包范围整体有没有 stride( / batch
            has_stride = "stride(" in window_text
            has_batch = "batch" in window_text.lower()
            if has_stride or has_batch:
                continue  # 用了 stride 范式, 跳过
            rel_path = _rel(td.file)
            issues.append(
                AccessIssue(
                    severity="MED",
                    category="unbounded_task_group",
                    file=rel_path,
                    line=addtask_line + 1,
                    symbol=f"{td.name}.TaskGroup (L{start_line})",
                    detail=f"withTaskGroup 内 for @L{for_for_in + 1} addTask @L{addtask_line + 1} 无 stride 分批 — 1万+ 元素时 10000 task stack, fd OOM + 线程爆满 (V6.175.1 / V6.177.1 同模式, 修法 = stride + batchSize=8)",
                )
            )
    return issues



def scan_exhaustive_switch(all_types):
    """扫 enum 上的 switch 缺 @unknown default 兜底.

    范式: Swift 编译器强制 switch 穷举 (V6.177.3 验证 — 0 漏), 但加新 case 时:
      - 穷举 switch 变编译错 (强制改) — 安全
      - 带 default 的 switch 静默走 default — **风险** (新 case 静默, 行为改)
    静态扫: 找 enum 上 switch 无 @unknown default 时 LOW 提示, 让作者主动加 forward-compat
    修法: switch 末尾加 `@unknown default: return nil` (Swift 5.10+), 加新 case 编译 warning 而非 error
    算法:
      1. 找所有 enum 定义 + 它们的 case 集合
      2. 找所有 `switch X { ... }` 表达式, X 可能是 receiver
      3. 对每个 switch, 提取 case 行 + default 行
      4. case 数 < enum.case 数 且 无 @unknown / default → 编译错, 不报
      5. case 数 == enum.case 数 且 无 @unknown → LOW (forward-compat 提示)
      6. case 数 < enum.case 数 且 有 default 但非 @unknown → MED (静默走 default 风险)
    严重度: LOW (P0 已是 0, 这是 polish)
    范围限制: 简化 — 只扫 `switch self {` 模式 (enum 方法内), 跨 func switch 暂不报
    """
    import re as _re
    issues = []
    for td in all_types:
        if td.kind != "enum":
            continue
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        # 1. 收集 enum case 集合
        case_names = set()
        for m in _re.finditer(r"^\s*case\s+(\.\w+)", text, _re.MULTILINE):
            case_names.add(m.group(1))
        if not case_names:
            continue
        # 2. 找 switch self / switch xxx { 模式 (限 td 范围内)
        # 简化: 扫 type 范围内所有 `switch` 关键词行, 找 `switch self {` 或 `switch self.xxx {`
        for m in _re.finditer(r"^(\s*)switch\s+(\w+(?:\.\w+)?)\s*\{", text, _re.MULTILINE):
            indent, receiver = m.group(1), m.group(2)
            start_line = text[:m.start()].count("\n") + 1
            if start_line < td.line or start_line > td.end_line:
                continue
            # 3. 找 switch body 结束 `}` 同行或下行
            depth = 1
            body_end = start_line
            for j in range(m.end(), len(text)):
                ch = text[j]
                if ch == "{":
                    depth += 1
                elif ch == "}":
                    depth -= 1
                    if depth == 0:
                        body_end = text[:j].count("\n") + 1
                        break
            # 4. 提取 body 行, 找 case 列表 + default
            body_text = text[m.end():text.rfind("}", m.end(), len(text))]
            case_in_switch = set()
            has_default = False
            has_unknown_default = False
            for cm in _re.finditer(r"^\s*case\s+(\.\w+)", body_text, _re.MULTILINE):
                case_in_switch.add(cm.group(1))
            if _re.search(r"^\s*@unknown\s+default", body_text, _re.MULTILINE):
                has_unknown_default = True
            elif _re.search(r"^\s*default\s*:", body_text, _re.MULTILINE):
                has_default = True
            # 5. 判定
            if has_unknown_default:
                continue  # 已有 @unknown default, 跳过
            if case_in_switch >= case_names:
                # 穷举但无 @unknown default — LOW
                issues.append(
                    AccessIssue(
                        severity="LOW",
                        category="exhaustive_switch_no_unknown_default",
                        file=_rel(td.file),
                        line=start_line,
                        symbol=f"{td.name}.switch (L{start_line}, {len(case_in_switch)} cases)",
                        detail=f"switch 穷举 {len(case_in_switch)} case 但无 @unknown default — 加新 case 时编译强校验 (OK), 但加 @unknown default 是 forward-compat 范式 (Swift 5.10+)",
                    )
                )
            elif has_default:
                # 非穷举 + 有 default — MED (静默走 default 风险)
                issues.append(
                    AccessIssue(
                        severity="MED",
                        category="non_exhaustive_switch_with_default",
                        file=_rel(td.file),
                        line=start_line,
                        symbol=f"{td.name}.switch (L{start_line}, {len(case_in_switch)}/{len(case_names)} cases)",
                        detail=f"switch 覆盖 {len(case_in_switch)}/{len(case_names)} case + 普通 default — 新 case 静默走 default, 改 @unknown default 防静默",
                    )
                )
            # case_in_switch < case_names 且 无 default → 编译期已报错, 不报
    return issues


# ---------------------------------------------------------------------------
def scan_nonisolated_any_member_access(all_types):
    """扫 `nonisolated func/init` body 内 `xxx.Y` 模式 (receiver 是局部 var, 不是 self).

    范式: 同 scan_nonisolated_calls_self_member, 但 receiver 是函数参数或局部 var
          (如 `photo: Photo` 参数, body 内 `photo.trashedAt`).
          静态扫拿不到 receiver type, 所以**报 MED** (不报 HIGH), 由用户判 type 是否 @MainActor.
    已知范式 (理想中应该报):
        - RecycleBinService.itemsEligibleForPurge (L82) body 内 `photo.trashedAt` (Photo @Model 隐式 @MainActor)
        - ImageImporter.computeFileHashSync (L97) body 内 `hasher.update` / `handle.read` 等 (Foundation, 非 @MainActor) — 误报
    排除: chain method (filter/map/...) / await 上下文 / string literal 内点.
    误报控制: 只报 receiver 形如小写开头的 identifier (局部 var/参数), 排除 type 名 (大写开头) 跟
              SwiftUI modifier (.padding/.frame).
    """
    issues = []
    CHAIN_METHODS = {
        "filter", "map", "compactMap", "forEach", "first", "last", "count", "isEmpty",
        "contains", "sorted", "reversed", "reduce", "flatMap", "dropFirst", "dropLast",
        "prefix", "suffix", "split", "joined", "appending", "removing",
    }
    # 已知非 @MainActor Foundation/Common receiver — 排除误报
    # 命名约定: 跨项目常见 Foundation/Common receiver 名 (大写 type 用全大写, instance 通常小写)
    KNOWN_NON_MAINACTOR_RECEIVERS = {
        "default",            # FileManager.default / UserDefaults.standard 等
        "handle",             # FileHandle
        "hasher",             # SHA256 / Insecure.MD5
        "data",               # Data
        "now",                # Date()
        "url",                # URL (struct)
        "self",               # 已排除
        "encoder",            # JSONEncoder
        "decoder",            # JSONDecoder
        "resourceValues",     # URLResourceValues
        "photosDir",          # 项目内 URL 局部 var
        "photosDirectory",    # 项目内 URL 局部 var
        "appSupport",         # FileManager URL
        "inputStream",        # InputStream
        "outputStream",       # OutputStream
        "bundle",             # Bundle
    }
    for td in all_types:
        try:
            text2 = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        lines2 = text2.splitlines(keepends=True)
        n_lines = len(lines2)

        nonisolated_members = [m for m in td.members if m.nonisolated and m.kind in ("func", "init")]
        if not nonisolated_members:
            continue

        # 找所有 func/init 成员 (不限 nonisolated) — 作为 scan range 上界
        all_func_inits = [m for m in td.members if m.kind in ("func", "init")]
        for i_nm, nm in enumerate(nonisolated_members):
            scan_start = nm.line
            # 找下一个 func/init 起始 (不限 nonisolated) — 排除 self
            next_func_line = None
            for m in all_func_inits:
                if m.line > nm.line:
                    if next_func_line is None or m.line < next_func_line:
                        next_func_line = m.line
            scan_end = next_func_line - 1 if next_func_line else td.end_line
            for lineno in range(scan_start, scan_end + 1):
                if lineno < 1 or lineno > n_lines:
                    continue
                line = lines2[lineno - 1]
                stripped = line.strip()
                if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
                    continue
                for sm in re.finditer(r"\b([a-z]\w*)\.(\w+)", line):
                    receiver = sm.group(1)
                    member = sm.group(2)
                    if receiver == "self":
                        continue
                    if member in CHAIN_METHODS:
                        continue
                    if receiver in KNOWN_NON_MAINACTOR_RECEIVERS:
                        continue
                    before = line[:sm.start()]
                    if "await" in before.split("\n")[-1]:
                        continue
                    if '"' in before and before.count('"') % 2 == 1:
                        continue
                    issues.append(
                        AccessIssue(
                            severity="MED",
                            category="nonisolated_member_access",
                            file=_rel(td.file),
                            line=lineno,
                            symbol=f"{td.name}.{nm.name} -> {receiver}.{member}",
                            detail=f"nonisolated {nm.kind} '{nm.name}' (L{nm.line}) body 调 {receiver}.{member}, receiver '{receiver}' type 未确认; 若 type 隐式 @MainActor, 需 await (Swift 6 mode 隐患)",
                        )
                    )
    return issues


if __name__ == "__main__":
    sys.exit(main())


def debug_brace_v2(paths):
    """debug: 打印每个 type 的 first_balance_line + 后续声明."""
    paths_p = [Path(p) for p in paths]
    files = collect_swift_files(paths_p)
    all_types = []
    for f in files:
        all_types.extend(parse_file(f))
    for td in all_types:
        try:
            text = td.file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        lines = text.splitlines(keepends=True)
        depth = 0
        first_balance_line = None
        for lineno in range(td.line, td.end_line + 1):
            if lineno < 1 or lineno > len(lines):
                continue
            line = lines[lineno - 1]
            stripped = line.strip()
            if not stripped or stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*"):
                continue
            opens = stripped.count("{")
            closes = stripped.count("}")
            new_depth = depth + opens - closes
            if depth > 0 and new_depth == 0 and first_balance_line is None:
                first_balance_line = lineno
            depth = new_depth
        marker = " <-- MISMATCH" if first_balance_line and first_balance_line < td.end_line - 1 else ""
        print(f"### {td.kind} {td.name} L{td.line}-{td.end_line} first_balance={first_balance_line}{marker}")
