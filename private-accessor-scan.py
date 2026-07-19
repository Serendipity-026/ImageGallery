#!/usr/bin/env python3
"""private-accessor-scan.py — V6.255 静态扫: 跨 file private 引用系统收口

V6.236-254 9 次续暴露范式:
  - V6.236: 6 处 extension 写 @State private 字段跨 file
  - V6.237: 9 处 extension 写 @State/@Query private 字段跨 file
  - V6.241: 4 处遗漏 (smartFolders @Query + 3 个 @State)
  - V6.249: @AppStorage private × 3 + struct private × 1 (漏 ToolbarToggledKey)
  - V6.252: struct private × 1 (补 ToolbarToggledKey)
  - V6.253: @State private × 2 + computed var private × 18 + func private × 2 + Image 标注错
  - V6.254: @Query private × 2 + func private × 1

access-scan 扫的是 fileprivate, 不扫 private(set) / private static / @objc private / 跨 file private var/func/struct.
原 private-accessor-scan.py (V6.223) 只查 private(set) + private static + @objc private, 漏普通 private var/func 跨 file.

新 audit 维度 (V6.255):
  1. private_var_cross_file (HIGH) — extension 读 main file private var (Swift 5+ 范式: extension 同 type 跨 file 不可见)
     - 范式 8: V6.236/237/241/249/252/253/254 全中 (含 @State/@Environment/@FocusState/@AppStorage/@Query 5 维度)
  2. private_func_cross_file (HIGH) — extension 调 main file private func (同根)
  3. private_struct_cross_file (HIGH) — main file 引用其他 file private struct (同根)
  4. private_set_cross_file_write (HIGH) — V6.219 沿用
  5. private_static_cross_file_read (HIGH) — V6.220 沿用
  6. objc_private_cross_file (HIGH) — V6.220 沿用

property wrapper 维度 5 个: @State / @Environment / @FocusState / @AppStorage / @Query

Swift 范式 (实测 V6.236-254 9 次续):
  - private var/let 同 type extension 跨 file 读 FAIL (报 'is inaccessible due to private')
  - private func 同 type extension 跨 file 调 FAIL (同根, 跟 SE-0169 'private extension 同 file' 反例)
  - 跨 file extension 不能引用同 type private 成员
"""
import argparse
import os
import re
import sys
from collections import defaultdict
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent

parser = argparse.ArgumentParser(description="ImageGallery private-access scanner")
parser.add_argument(
    "--root",
    type=Path,
    default=REPO_ROOT / "ImageGallery",
    help="production Swift source root (default: ImageGallery)",
)
parser.add_argument(
    "--check",
    action="store_true",
    help="exit 1 when findings exist; default mode is advisory",
)
args = parser.parse_args()
ROOT = args.root.resolve()
if not ROOT.is_dir():
    print(f"error: source root does not exist: {ROOT}", file=sys.stderr)
    sys.exit(2)

findings = defaultdict(list)
type_members = defaultdict(list)  # type_name -> [(access, kind, name, file, line, has_objc, has_wrapper)]
file_types = defaultdict(list)    # file -> [(type_name, line, kind)]

PROPERTY_WRAPPERS = re.compile(r'@(State|Environment(?:\([^)]*\))?|FocusState|AppStorage(?:\([^)]*\))?|Query(?:\([^)]*\))?|Binding|ObservedObject|StateObject|EnvironmentObject)\b')


def mask_comments_and_string_literals(text):
    """Mask Swift comments/literals while retaining interpolation code."""
    output = []
    index = 0
    state = "code"
    interpolation_depth = None
    string_contexts = []
    string_delimiter = '"'
    comment_return_depth = None
    block_comment_depth = 0

    def mask(character):
        return "\n" if character == "\n" else " "

    while index < len(text):
        if state == "line_comment":
            character = text[index]
            output.append(mask(character))
            index += 1
            if character == "\n":
                state = "code"
                interpolation_depth = comment_return_depth
            continue

        if state == "block_comment":
            if text.startswith("/*", index):
                output.extend((" ", " "))
                index += 2
                block_comment_depth += 1
            elif text.startswith("*/", index):
                output.extend((" ", " "))
                index += 2
                block_comment_depth -= 1
                if block_comment_depth == 0:
                    state = "code"
                    interpolation_depth = comment_return_depth
            else:
                output.append(mask(text[index]))
                index += 1
            continue

        if state == "string":
            if text.startswith(string_delimiter, index):
                output.extend(" " for _ in string_delimiter)
                index += len(string_delimiter)
                interpolation_depth, string_delimiter = string_contexts.pop()
                state = "code"
            elif text.startswith(r"\(", index):
                # Literal text remains masked, but \(...) is executable Swift.
                output.extend((" ", " "))
                index += 2
                interpolation_depth = 1
                state = "code"
            elif text[index] == "\\":
                output.append(" ")
                index += 1
                if index < len(text):
                    output.append(mask(text[index]))
                    index += 1
            else:
                output.append(mask(text[index]))
                index += 1
            continue

        if text.startswith("//", index):
            output.extend((" ", " "))
            index += 2
            comment_return_depth = interpolation_depth
            state = "line_comment"
        elif text.startswith("/*", index):
            output.extend((" ", " "))
            index += 2
            comment_return_depth = interpolation_depth
            block_comment_depth = 1
            state = "block_comment"
        elif text.startswith('"""', index) or text[index] == '"':
            next_delimiter = '"""' if text.startswith('"""', index) else '"'
            output.extend(" " for _ in next_delimiter)
            index += len(next_delimiter)
            string_contexts.append((interpolation_depth, string_delimiter))
            string_delimiter = next_delimiter
            state = "string"
        elif interpolation_depth is not None and text[index] == "(":
            output.append("(")
            index += 1
            interpolation_depth += 1
        elif interpolation_depth is not None and text[index] == ")":
            output.append(" ")
            index += 1
            interpolation_depth -= 1
            if interpolation_depth == 0:
                state = "string"
                interpolation_depth = None
        else:
            output.append(text[index])
            index += 1

    return "".join(output)

for dirpath, _, files in os.walk(ROOT):
    for f in files:
        if not f.endswith('.swift'):
            continue
        fpath = os.path.join(dirpath, f)
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        # 去注释
        cleaned = re.sub(r'//[^\n]*', '', text)
        cleaned = re.sub(r'/\*.*?\*/', '', cleaned, flags=re.DOTALL)
        lines = cleaned.split('\n')

        in_type = None
        for i, ln in enumerate(lines, 1):
            stripped = ln.strip()
            m = re.match(r'^(?:public\s+|internal\s+|final\s+|private\s+)*(struct|class|enum|actor)\s+(\w+)', stripped)
            if m:
                in_type = m.group(2)
                file_types[fpath].append((in_type, i, 'main'))
                continue
            m = re.match(r'^extension\s+(\w+)', stripped)
            if m:
                in_type = m.group(1)
                file_types[fpath].append((in_type, i, 'extension'))
                continue
            if in_type:
                # 成员声明
                m = re.match(
                    r'^\s*((?:@\w+(?:\([^)]*\))?\s+)*)'  # property wrappers
                    r'((?:public|internal|fileprivate|private)(?:\(set\))?\s+)?'  # access
                    r'((?:public|internal|fileprivate|private)\s+static\s+)?'  # static + access
                    r'((?:@\w+(?:\([^)]*\))?\s+)*)'  # may have @objc
                    r'(var|let|func)\s+(\w+)',
                    stripped
                )
                if m:
                    access = 'internal'
                    if m.group(2):
                        access_text = m.group(2).strip()
                        if 'private(set)' in access_text:
                            access = 'private(set)'
                        else:
                            access = access_text.split()[0]
                    if m.group(3):
                        access = m.group(3).strip().split()[0]
                    kind = m.group(5)
                    name = m.group(6)
                    has_objc = bool(re.search(r'@objc', ln))
                    wrapper_match = PROPERTY_WRAPPERS.search(m.group(1) or '')
                    has_wrapper = wrapper_match.group(1) if wrapper_match else None
                    type_members[in_type].append((access, kind, name, fpath, i, has_objc, has_wrapper))

# 2. 扫 cross-file extension body 引用
SKIP_KEYWORDS = {'if', 'for', 'while', 'switch', 'guard', 'return', 'init', 'self', 'print', 'assert',
                 'precondition', 'fatalError', 'Task', 'await', 'try', 'do', 'catch', 'throw', 'throws',
                 'true', 'false', 'nil', 'else', 'in', 'out', 'where', 'as', 'is', 'inout', 'let', 'var',
                 'func', 'static', 'private', 'public', 'internal', 'fileprivate', 'struct', 'class',
                 'enum', 'actor', 'extension', 'import', 'final', 'override', 'required', 'convenience',
                 'lazy', 'weak', 'unowned', 'mutating', 'nonmutating', 'get', 'set', 'willSet', 'didSet',
                 'open', 'async', 'rethrows', 'indirect', 'new', 'old', 'lhs', 'rhs'}

for fpath, types in file_types.items():
    for type_name, type_line, kind in types:
        if kind != 'extension':
            continue
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        cleaned = re.sub(r'//[^\n]*', '', text)
        cleaned = re.sub(r'/\*.*?\*/', '', cleaned, flags=re.DOTALL)
        lines = cleaned.split('\n')
        body_start = type_line
        body_end = len(lines)
        for j in range(type_line, len(lines)):
            stripped = lines[j].strip()
            if j >= type_line and re.match(r'^(?:public\s+|internal\s+|final\s+|private\s+)*(struct|class|enum|actor|extension)\s+', stripped):
                if j > type_line - 1:
                    body_end = j
                    break

        for j in range(body_start - 1, body_end):
            ln = lines[j]
            stripped = ln.strip()
            if not stripped:
                continue
            line_no = j + 1
            # 1. self.X = ... (写) — 范式
            for m in re.finditer(r'\b(?:self\.)?(\w+)\s*=[^=]', ln):
                ref_name = m.group(1)
                if ref_name in SKIP_KEYWORDS:
                    continue
                for access, kind_decl, name, decl_file, decl_line, _, _ in type_members.get(type_name, []):
                    if name != ref_name:
                        continue
                    if access != 'private(set)':
                        continue
                    if decl_file == fpath:
                        continue
                    findings['private_set_cross_file_write'].append((
                        fpath, line_no, decl_file, decl_line,
                        f"extension 写 {type_name}.{name} = ... "
                        f"(private(set) 声明在 {decl_file}:{decl_line}, 跨 file 写 fail)"
                    ))
            # 2.5 private var 跨 file 写 (V6.256 新增: extension 写主 type private var 跨 file fail)
            for m in re.finditer(r'(?:self\.)?(\w+)\s*=[^=]', ln):
                ref_name = m.group(1)
                if ref_name in SKIP_KEYWORDS:
                    continue
                for access, kind_decl, name, decl_file, decl_line, _, has_wrapper in type_members.get(type_name, []):
                    if name != ref_name:
                        continue
                    if access != 'private':
                        continue
                    if kind_decl not in ('var', 'let'):
                        continue
                    if decl_file == fpath:
                        continue
                    decl_text = open(decl_file).read()
                    decl_line_text = decl_text.split('\n')[decl_line - 1]
                    if 'static' in decl_line_text:
                        continue
                    wrapper_tag = f" @{has_wrapper}" if has_wrapper else ""
                    findings['private_var_cross_file_write'].append((
                        fpath, line_no, decl_file, decl_line,
                        f"extension 写 {type_name}.{name}{wrapper_tag} = ... "
                        f"(private 声明在 {decl_file}:{decl_line}, 跨 file 写 fail)"
                    ))

            # 2. self.X 读 — 全部 private var/let 跨 file 读 fail (V6.236-254 9 次续范式)
            for m in re.finditer(r'\b(?:self\.)?(\w+)\b(?!\s*\(|\s*=)', ln):
                ref_name = m.group(1)
                if ref_name in SKIP_KEYWORDS:
                    continue
                for access, kind_decl, name, decl_file, decl_line, _, has_wrapper in type_members.get(type_name, []):
                    if name != ref_name:
                        continue
                    if access != 'private':
                        continue
                    if kind_decl not in ('var', 'let'):
                        continue
                    if decl_file == fpath:
                        continue
                    # 排除 static private (另算 private_static_cross_file_read)
                    decl_text = open(decl_file).read()
                    decl_line_text = decl_text.split('\n')[decl_line - 1]
                    if 'static' in decl_line_text:
                        continue
                    wrapper_tag = f" @{has_wrapper}" if has_wrapper else ""
                    findings['private_var_cross_file'].append((
                        fpath, line_no, decl_file, decl_line,
                        f"extension 读 {type_name}.{name}{wrapper_tag} "
                        f"(private 声明在 {decl_file}:{decl_line}, 跨 file 读 fail)"
                    ))
            # 3. self.X() 调 — private func 跨 file
            for m in re.finditer(r'\b(?:self\.)?(\w+)\s*\(', ln):
                ref_name = m.group(1)
                if ref_name in SKIP_KEYWORDS:
                    continue
                for access, kind_decl, name, decl_file, decl_line, has_objc, _ in type_members.get(type_name, []):
                    if name != ref_name:
                        continue
                    if access != 'private':
                        continue
                    if kind_decl != 'func':
                        continue
                    if decl_file == fpath:
                        continue
                    if has_objc:
                        findings['objc_private_cross_file'].append((
                            fpath, line_no, decl_file, decl_line,
                            f"extension 调 {type_name}.{name}() "
                            f"(@objc private 声明在 {decl_file}:{decl_line}, Selector runtime dispatch fail)"
                        ))
                    else:
                        findings['private_func_cross_file'].append((
                            fpath, line_no, decl_file, decl_line,
                            f"extension 调 {type_name}.{name}() "
                            f"(private 声明在 {decl_file}:{decl_line}, 跨 file fail)"
                        ))
            # 4. struct 引用: type_name.X (跨 file struct)
            for m in re.finditer(r'\b(\w+)\.(\w+)\b', ln):
                struct_name = m.group(1)
                member_name = m.group(2)
                if struct_name in SKIP_KEYWORDS:
                    continue
                for access, kind_decl, name, decl_file, decl_line, _, _ in type_members.get(struct_name, []):
                    if name != member_name:
                        continue
                    if access != 'private':
                        continue
                    if decl_file == fpath:
                        continue
                    findings['private_var_cross_file'].append((
                        fpath, line_no, decl_file, decl_line,
                        f"引用 {struct_name}.{member_name} "
                        f"(private 声明在 {decl_file}:{decl_line}, 跨 file 读 fail)"
                    ))

# 5. private struct 跨 file 引用: X.self 或 X()
for fpath, types in file_types.items():
    for type_name, type_line, kind in types:
        if kind != 'main':
            continue  # 只看 main file
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        # 检查 main file 是不是定义 'private struct X' / 'private class X' / 'private enum X'
        m = re.search(r'^private\s+(?:struct|class|enum|actor)\s+(\w+)', text, re.MULTILINE)
        if not m:
            continue
        private_struct_name = m.group(1)
        # 找其他 file 是否引用 this struct
        for other_path, other_types in file_types.items():
            if other_path == fpath:
                continue
            try:
                other_text = open(other_path).read()
            except (OSError, UnicodeDecodeError):
                continue
            # Symbol names inside comments or string literals are not Swift
            # references. The old raw text search treated signpost names such
            # as "ThumbnailPrefetchConfiguration" as cross-file access.
            other_text = mask_comments_and_string_literals(other_text)
            for line_no, ln in enumerate(other_text.split('\n'), 1):
                if re.search(r'\b' + re.escape(private_struct_name) + r'\b', ln):
                    if 'private ' + private_struct_name in ln:  # 排除自己声明
                        continue
                    findings['private_struct_cross_file'].append((
                        other_path, line_no, fpath, type_line,
                        f"引用 {private_struct_name} "
                        f"(private struct 声明在 {fpath}:{type_line}, 跨 file 引用 fail)"
                    ))

# 6. private static 跨 file 读 (V6.220)
for fpath, types in file_types.items():
    for type_name, type_line, kind in types:
        if kind != 'extension':
            continue
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        cleaned = re.sub(r'//[^\n]*', '', text)
        cleaned = re.sub(r'/\*.*?\*/', '', cleaned, flags=re.DOTALL)
        lines = cleaned.split('\n')
        body_start = type_line
        body_end = len(lines)
        for j in range(type_line, len(lines)):
            stripped = lines[j].strip()
            if j >= type_line and re.match(r'^(?:public\s+|internal\s+|final\s+|private\s+)*(struct|class|enum|actor|extension)\s+', stripped):
                if j > type_line - 1:
                    body_end = j
                    break
        for j in range(body_start - 1, body_end):
            ln = lines[j]
            for m in re.finditer(r'\b(?:self\.)?(\w+)\b(?!\s*\(|\s*=)', ln):
                ref_name = m.group(1)
                if ref_name in SKIP_KEYWORDS:
                    continue
                for access, kind_decl, name, decl_file, decl_line, _, _ in type_members.get(type_name, []):
                    if name != ref_name:
                        continue
                    if access != 'private':
                        continue
                    if kind_decl not in ('var', 'let'):
                        continue
                    if decl_file == fpath:
                        continue
                    decl_text = open(decl_file).read()
                    decl_line_text = decl_text.split('\n')[decl_line - 1]
                    if 'static' not in decl_line_text:
                        continue
                    findings['private_static_cross_file_read'].append((
                        fpath, j+1, decl_file, decl_line,
                        f"extension 读 {type_name}.{name} "
                        f"(private static 声明在 {decl_file}:{decl_line}, 跨 file fail)"
                    ))

# 去重
for cat in findings:
    seen = set()
    deduped = []
    for item in findings[cat]:
        key = (item[0], item[1], item[2], item[3])
        if key in seen:
            continue
        seen.add(key)
        deduped.append(item)
    findings[cat] = deduped

# Report
total = sum(len(v) for v in findings.values())
total_types = len(type_members)
total_members = sum(len(v) for v in type_members.values())
if total == 0:
    print(f"✅ 0 issue (扫 {total_types} 个 type 的 {total_members} 个成员)")
    print("Mode: gate" if args.check else "Mode: advisory")
    sys.exit(0)
for cat in sorted(findings.keys()):
    items = findings[cat]
    print(f"=== {cat} ({len(items)}) ===")
    for fpath, line, decl_file, decl_line, msg in items[:30]:
        print(f"  {fpath}:{line} {msg}")
    if len(items) > 30:
        print(f"  ... and {len(items) - 30} more")
print(f"\nTotal: {total}")
print("Mode: gate" if args.check else "Mode: advisory")
sys.exit(1 if args.check else 0)
