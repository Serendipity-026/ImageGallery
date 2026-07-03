#!/usr/bin/env python3
"""audit_enum_completeness.py — V6.208 A.3 audit 工具.

V6.207 修了 6 处 V6.201/204/205 收口期遗留的 @unknown default 错位 bug 后写这个工具防再范式.

规则:
  - 找含 @unknown default 的 file
  - 错位 (HIGH): @unknown default 写在 switch 块外 (跟 switch 同级)
  - 错位 (MED):  @unknown default 在 switch 块内, 但后面还有 case (应放 case 列表末尾)
"""
import os
import re
import sys

ROOT = "ImageGallery"


def strip_line_comment(ln: str) -> str:
    """剥除 // 后面的注释, 但保留 // 在 string 内. 简化: 找 // 即可 (项目无 // in string 用法)."""
    in_str = False
    for i, c in enumerate(ln):
        if c == '"' and (i == 0 or ln[i - 1] != '\\'):
            in_str = not in_str
        elif not in_str and c == '/' and i + 1 < len(ln) and ln[i + 1] == '/':
            return ln[:i]
    return ln


def find_switch_open(lines):
    """返回 [(switch_kw_line, open_brace_line)] 列表."""
    out = []
    for i, ln in enumerate(lines):
        if re.match(r'\s*switch\s+', ln):
            for j in range(i, min(i + 4, len(lines))):
                if '{' in lines[j]:
                    out.append((i, j))
                    break
    return out


def check_file(fpath):
    try:
        text = open(fpath).read()
    except (OSError, UnicodeDecodeError):
        return []
    lines = text.split('\n')
    findings = []

    # 找 @unknown default 行号 (代码行, 跳过注释)
    unk_lines = []
    for i, ln in enumerate(lines):
        code = strip_line_comment(ln).strip()
        if '@unknown default' in code:
            unk_lines.append(i)
    if not unk_lines:
        return []

    switch_starts = find_switch_open(lines)
    if not switch_starts:
        return []

    for unk_line in unk_lines:
        # 最近的**之前**的 switch 块起始
        prev_open_line = None
        for sw_kw, open_line in switch_starts:
            if open_line < unk_line:
                prev_open_line = open_line
            else:
                break
        if prev_open_line is None:
            findings.append(('HIGH', unk_line + 1, "前面无 switch 关键字 (file 顶层, 错位)"))
            continue

        # 数 depth (从 prev_open_line 那行含 { 开始)
        depth = 0
        for i in range(prev_open_line, unk_line + 1):
            for c in lines[i]:
                if c == '{': depth += 1
                elif c == '}': depth -= 1
        if depth <= 0:
            findings.append(('HIGH', unk_line + 1, "写在 switch 块外 (跟 switch 同级)"))
            continue

        # 找 switch 块结束行
        cur = depth
        close_line = None
        for i in range(unk_line + 1, len(lines)):
            for c in lines[i]:
                if c == '{': cur += 1
                elif c == '}': cur -= 1
            if cur == 0:
                close_line = i
                break
        if close_line is None:
            continue

        # 检查后面还有无 case
        for i in range(unk_line + 1, close_line):
            code = strip_line_comment(lines[i]).strip()
            if not code:
                continue
            if '@unknown default' in code:
                continue
            if re.search(r'\bcase\s+', code):
                findings.append(('MED', unk_line + 1, "后面还有 case (应放 case 列表末尾)"))
                break
    return findings


def main():
    all_findings = []
    file_count = 0
    for dirpath, dirs, files in os.walk(ROOT):
        for f in files:
            if not f.endswith(".swift"):
                continue
            fpath = os.path.join(dirpath, f)
            file_count += 1
            for sev, line, msg in check_file(fpath):
                all_findings.append((sev, fpath, line, msg))

    if not all_findings:
        print(f"✅ 0 issue ({file_count} files scanned)")
        return 0
    by_sev = {}
    for sev, fpath, line, msg in all_findings:
        by_sev.setdefault(sev, []).append((fpath, line, msg))
    for sev in ['HIGH', 'MED', 'LOW']:
        if sev in by_sev:
            print(f"=== {sev} ({len(by_sev[sev])}) ===")
            for fpath, line, msg in by_sev[sev][:30]:
                print(f"  {fpath}:{line} {msg}")
            if len(by_sev[sev]) > 30:
                print(f"  ... and {len(by_sev[sev]) - 30} more")
    print(f"\nTotal: {len(all_findings)} ({file_count} files scanned)")
    return 1 if any(s == 'HIGH' for s, _, _, _ in all_findings) else 0


if __name__ == "__main__":
    sys.exit(main())
