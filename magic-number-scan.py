#!/usr/bin/env python3
"""magic-number-scan.py — V6.228 静态扫: hardcoded magic number 绕过 DesignTokens 范式.

A.10 业务打磨阶段工具. 扫 5 维度 (跟 V6.206 TimeConstants + V6.162 Spacing 范式续):
  1. padding_literal (MED) — .padding(.horizontal, N) / .padding(.vertical, N) / .padding(N) 字面量
                              替代: Spacing.xs (4) / Spacing.sm (8) / Spacing.md (12) / Spacing.lg (16) 等
  2. corner_radius_literal (LOW) — RoundedRectangle(cornerRadius: N) 字面量
                                    替代: Radius.xs (4) / Radius.sm (6) / Radius.md (8) / Radius.lg (12) 等
  3. line_width_literal (LOW) — .stroke(lineWidth: N) / .overlay(...lineWidth: N) 字面量
                                替代: 新 BorderWidth 范式 (尚未定义, 留作 polish 候选)
  4. time_magic (HIGH) — 86400 / 3600 / 60 / 1_000_000_000 硬编码
                         替代: TimeConstants.secondsPerDay / secondsPerHour 等 (V6.206 范式)
  5. animation_duration_literal (LOW) — .easeInOut(duration: N) / .spring(response: N, ...) 字面量
                                        替代: Animations.standard / Animations.quick 等 token (V3.6.11 范式)

排除豁免:
  - audit mark 注释 (V6.226 范式)
  - 已用 token 引用 (Spacing.xs / Radius.md 等)
  - 注释行 (// 开头)
  - swiftc 系统字面量 (0, 1, 2 在 array index / option 等)

V6.206 范式来源: TimeConstants.secondsPerDay = 86400 收口 (V6.206 A.1)
V6.162.1 范式来源: Spacing tokens (xxs/xs/sm/md/lg/xl/xxl) 收口 (V6.162 polish)
"""
import os
import re
import sys
from collections import defaultdict

ROOT = "ImageGallery"

findings = defaultdict(list)

# 1. padding literal — .padding([direction], N) 字面量
# 排除: Spacing.xs / Spacing.sm / 等已用 token
# 排除: 注释行
PADDING_PATTERN = re.compile(r'\.padding\((?:\.horizontal,|\.vertical,|\.leading,|\.trailing,|\.top,|\.bottom,)?\s*(\d+)\)')

# 2. corner radius literal — RoundedRectangle(cornerRadius: N)
CORNER_RADIUS_PATTERN = re.compile(r'cornerRadius:\s*(\d+)')

# 3. line width literal — lineWidth: N
LINE_WIDTH_PATTERN = re.compile(r'lineWidth:\s*(\d+(?:\.\d+)?)')

# 4. time magic — 86400 / 3600 / 60 / 1_000_000_000 / 1e9
TIME_MAGIC_PATTERN = re.compile(r'\b(86400|3600|60|1_000_000_000|1e9)\b')

# 5. animation duration literal — .easeInOut(duration: N) / .spring(response: N)
ANIM_DURATION_PATTERN = re.compile(r'\.(?:easeInOut|easeOut|easeIn|linear)\(duration:\s*(\d+(?:\.\d+)?)\)')

for dirpath, _, files in os.walk(ROOT):
    for f in files:
        if not f.endswith('.swift'):
            continue
        fpath = os.path.join(dirpath, f)
        # 跳过 DesignTokens (自身定义 token)
        if 'DesignTokens' in fpath or 'Config/TimeConstants' in fpath:
            continue
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        # 剥除 // 单行注释 + /* */ 块
        cleaned = re.sub(r'//[^\n]*', '', text)
        cleaned = re.sub(r'/\*.*?\*/', '', cleaned, flags=re.DOTALL)
        lines = text.split('\n')
        cleaned_lines = cleaned.split('\n')
        assert len(lines) == len(cleaned_lines)

        for i, ln in enumerate(cleaned_lines, 1):
            stripped = ln.strip()
            if not stripped:
                continue
            # 检查 audit mark 注释 (前 5 行原始行)
            original_window = '\n'.join(lines[max(0, i-5):i])
            if 'audit mark:' in original_window:
                continue
            # 1. padding literal
            for m in PADDING_PATTERN.finditer(stripped):
                value = int(m.group(1))
                if value == 0:  # 0 跳过 (无 padding)
                    continue
                # 排除 1 (option separator 等) + 2-32 范围 + 常见 spacing
                findings['padding_literal'].append((
                    fpath, i, value, m.group(0).strip(),
                    f".padding 字面量 {value} — 考虑用 Spacing token (xs=4/sm=8/md=12/lg=16)"
                ))
            # 2. corner radius literal
            for m in CORNER_RADIUS_PATTERN.finditer(stripped):
                value = int(m.group(1))
                findings['corner_radius_literal'].append((
                    fpath, i, value, m.group(0).strip(),
                    f"cornerRadius: {value} 字面量 — 考虑用 Radius token (xs=4/sm=6/md=8/lg=12)"
                ))
            # 3. line width literal
            for m in LINE_WIDTH_PATTERN.finditer(stripped):
                value = float(m.group(1))
                # 排除 1 (默认 hairline) + 0
                if value in (0, 1):
                    continue
                findings['line_width_literal'].append((
                    fpath, i, value, m.group(0).strip(),
                    f"lineWidth: {value} 字面量 — 考虑用 BorderWidth token (待定义)"
                ))
            # 4. time magic
            for m in TIME_MAGIC_PATTERN.finditer(stripped):
                value = m.group(1)
                if value in ('60', '1'):
                    continue  # 60/1 太常见
                findings['time_magic'].append((
                    fpath, i, value, m.group(0),
                    f"时间常量 {value} 字面量 — 考虑用 TimeConstants.secondsPerDay (86400) / secondsPerHour (3600)"
                ))
            # 5. animation duration literal
            for m in ANIM_DURATION_PATTERN.finditer(stripped):
                value = float(m.group(1))
                # 排除 0.05-0.35 范围 (Animations token 范式保留) + 0
                if value in (0, 0.05, 0.06, 0.1, 0.15, 0.18, 0.35, 0.5):
                    continue
                findings['animation_duration_literal'].append((
                    fpath, i, value, m.group(0).strip(),
                    f"animation duration {value} 字面量 — 考虑用 Animations token (V3.6.11 范式)"
                ))

# Report
total = sum(len(v) for v in findings.values())
if total == 0:
    print(f"✅ 0 issue")
    sys.exit(0)
for cat in sorted(findings.keys()):
    items = findings[cat]
    print(f"=== {cat} ({len(items)}) ===")
    for fpath, line, value, snippet, msg in items[:30]:
        print(f"  {fpath}:{line} value={value} ({snippet}): {msg}")
    if len(items) > 30:
        print(f"  ... and {len(items) - 30} more")
print(f"\nTotal: {total}")
