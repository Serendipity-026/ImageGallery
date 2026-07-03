#!/usr/bin/env python3
"""private-accessor-scan.py — V6.223 静态扫: private(set) / private static / @objc private 跨 file.

V6.215-220 反复暴露范式:
  - V6.215: 6 处 extension 写 @State private 字段跨 file
  - V6.217: 9 处 extension 写 @State/@Query private 字段跨 file
  - V6.218: 4 处遗漏 (smartFolders @Query + 3 个 @State)
  - V6.219: 1 处 private(set) 跨 file 写
  - V6.220: 20+ 处 @objc private func + private static let + private(set) FilterUnifiedPopoverController 系列

access-scan 扫的是 fileprivate, 不扫 private(set) / private static / @objc private.

新 audit 维度 (V6.223):
  1. private_set_cross_file_write (HIGH) — extension 写 main file private(set) var (Swift 范式: setter private 是 file-scope)
  2. private_static_cross_file_read (HIGH) — extension 读 main file private static var/let (Swift 范式: static private 是 file-scope)
  3. @objc private func 跨 file (HIGH) — V6.220 新发现: @objc private func swiftc 警告 (Selector runtime dispatch)

Swift 4+ 范式注意:
  - 普通 private var/let 同 type extension 跨 file 读 OK (不报)
  - private(set) var 同 type extension 跨 file 写 FAIL (报)
  - private static var/let 同 type extension 跨 file 读 FAIL (报)
  - private func 同 type extension 跨 file 调 OK (Swift 4+ SE-0169 范式) — 不报, 除非带 @objc (V6.220)
"""
import os
import re
import sys
from collections import defaultdict

ROOT = "ImageGallery"

findings = defaultdict(list)

# 1. 扫所有 file 的 type + extension 成员声明
type_members = defaultdict(list)  # type_name -> [(access, kind, name, file, line, has_objc)]
file_types = defaultdict(list)    # file -> [(type_name, line, kind)]

for dirpath, _, files in os.walk(ROOT):
    for f in files:
        if not f.endswith('.swift'):
            continue
        fpath = os.path.join(dirpath, f)
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        cleaned = re.sub(r'//[^\n]*', '', text)
        cleaned = re.sub(r'/\*.*?\*/', '', cleaned, flags=re.DOTALL)
        lines = cleaned.split('\n')

        in_type = None
        for i, ln in enumerate(lines, 1):
            stripped = ln.strip()
            m = re.match(r'^(?:public\s+|internal\s+|final\s+)*(struct|class|enum|actor)\s+(\w+)', stripped)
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
                # 成员声明: 多种 access 范式
                m = re.match(
                    r'^\s*(?:(@\w+(?:\([^)]*\))?)\s+)*'  # property wrapper (@State, @Query, @Environment, @objc, ...)
                    r'((?:public|internal|fileprivate|private)(?:\(set\))?\s+)?'  # access
                    r'((?:public|internal|fileprivate|private)\s+static\s+)?'  # static + access
                    r'(@\w+(?:\([^)]*\))?\s+)*'  # 可能有 @objc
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
                        access = m.group(3).strip().split()[0]  # 'private static' → 'private'
                    kind = m.group(4)
                    name = m.group(5)
                    has_objc = bool(re.search(r'@objc', ln))
                    type_members[in_type].append((access, kind, name, fpath, i, has_objc))

# 2. 扫 cross-file extension body 引用
SKIP_KEYWORDS = {'if', 'for', 'while', 'switch', 'guard', 'return', 'init', 'self', 'print', 'assert',
                 'precondition', 'fatalError', 'Task', 'await', 'try', 'do', 'catch', 'throw', 'throws',
                 'true', 'false', 'nil', 'else', 'in', 'out', 'where', 'as', 'is', 'inout', 'let', 'var',
                 'func', 'static', 'private', 'public', 'internal', 'fileprivate', 'struct', 'class',
                 'enum', 'actor', 'extension', 'import', 'final', 'override', 'required', 'convenience',
                 'lazy', 'weak', 'unowned', 'mutating', 'nonmutating', 'get', 'set', 'willSet', 'didSet',
                 'open', 'async', 'await', 'rethrows', 'indirect'}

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
        # extension body 范围
        body_start = type_line
        body_end = len(lines)
        for j in range(type_line, len(lines)):
            stripped = lines[j].strip()
            if j >= type_line and re.match(r'^(?:public\s+|internal\s+|final\s+)*(struct|class|enum|actor|extension)\s+', stripped):
                if j > type_line - 1:
                    body_end = j
                    break

        for j in range(body_start - 1, body_end):
            ln = lines[j]
            stripped = ln.strip()
            if not stripped:
                continue
            line_no = j + 1
            # 1. self.X = ... (写) — 范式: 'self.X = Y' 或 'X = Y' (implicit self)
            for m in re.finditer(r'\b(?:self\.)?(\w+)\s*=[^=]', ln):
                ref_name = m.group(1)
                if ref_name in SKIP_KEYWORDS:
                    continue
                for access, kind_decl, name, decl_file, decl_line, _ in type_members.get(type_name, []):
                    if name != ref_name:
                        continue
                    if access != 'private(set)':
                        continue
                    if decl_file == fpath:
                        continue
                    findings['private_set_cross_file_write'].append((
                        fpath, line_no, decl_file, decl_line,
                        f"extension 在 {fpath}:{line_no} 写 {type_name}.{name} = ... "
                        f"(private(set) 声明在 {decl_file}:{decl_line}, 跨 file 写 fail)"
                    ))
            # 2. self.X 读 — 仅 static private (其他 private 跨 file 读 OK)
            for m in re.finditer(r'\b(?:self\.)?(\w+)\b(?!\s*\(|\s*=)', ln):
                ref_name = m.group(1)
                if ref_name in SKIP_KEYWORDS:
                    continue
                # 排除函数调用 (跟正则看后续, 上面 'X(' 排除了, 这里只剩纯 read)
                for access, kind_decl, name, decl_file, decl_line, _ in type_members.get(type_name, []):
                    if name != ref_name:
                        continue
                    if access != 'private':
                        continue
                    if kind_decl not in ('var', 'let'):
                        continue
                    if decl_file == fpath:
                        continue
                    # 进一步: 只报 static private (非 static private 跨 file 读 Swift 4+ OK)
                    if 'static' not in ln[max(0, m.start()-30):m.start()]:
                        # 检查声明是不是 static
                        decl_text = open(decl_file).read()
                        decl_line_text = decl_text.split('\n')[decl_line - 1]
                        if 'static' not in decl_line_text:
                            continue
                    findings['private_static_cross_file_read'].append((
                        fpath, line_no, decl_file, decl_line,
                        f"extension 在 {fpath}:{line_no} 读 {type_name}.{name} "
                        f"(private static 声明在 {decl_file}:{decl_line}, 跨 file fail)"
                    ))
            # 3. @objc private func 跨 file (V6.220 新发现)
            # 难以在 extension 体内检测 @objc 引用 — 跳过, 只在 main file 检测 @objc private 声明 + 找跨 file extension 是否调
            # 上面 type_members 已记录 has_objc, 这里检查跨 file 调用
            for m in re.finditer(r'\b(?:self\.)?(\w+)\s*\(', ln):
                ref_name = m.group(1)
                if ref_name in SKIP_KEYWORDS:
                    continue
                for access, kind_decl, name, decl_file, decl_line, has_objc in type_members.get(type_name, []):
                    if name != ref_name:
                        continue
                    if not has_objc:
                        continue
                    if access != 'private':
                        continue
                    if decl_file == fpath:
                        continue
                    findings['objc_private_cross_file'].append((
                        fpath, line_no, decl_file, decl_line,
                        f"extension 在 {fpath}:{line_no} 调 {type_name}.{name}() "
                        f"(@objc private 声明在 {decl_file}:{decl_line}, Selector runtime dispatch fail)"
                    ))

# Report
total = sum(len(v) for v in findings.values())
if total == 0:
    print(f"✅ 0 issue (扫 {len(type_members)} 个 type 的 {sum(len(v) for v in type_members.values())} 个成员)")
    sys.exit(0)
for cat in sorted(findings.keys()):
    items = findings[cat]
    print(f"=== {cat} ({len(items)}) ===")
    for fpath, line, decl_file, decl_line, msg in items[:30]:
        print(f"  {fpath}:{line} {msg}")
    if len(items) > 30:
        print(f"  ... and {len(items) - 30} more")
print(f"\nTotal: {total}")
