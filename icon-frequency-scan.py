#!/usr/bin/env python3
"""icon-frequency-scan.py — V6.232 静态扫: SF Symbol 字面量 绕过 IconNames enum 范式.

A.11 (Icon 收口 V6.181 续) 阶段工具. 扫 3 维度:
  1. icon_literal (LOW) — SF Symbol 字面量 (systemImage: \"X\" / systemName: \"X\") 散落 caller
                         替代: IconNames.X enum (V6.63 / V6.95.53 / V6.181 / V6.182 范式)
  2. icon_orphan (MED) — IconNames enum 已定义但 caller 仍用字面量 (漏改)
                        价值: V6.232 调研发现 5 处 (V6.181 收口后, caller 没跟)
  3. icon_freq_distribution (LOW) — 频率分布统计, 收口 ROI 评估
                                 - 频率 >= 3: 高频必收口 (V6.181.1/2 范式)
                                 - 频率 2: 跨 file 收口 (V6.182.1 范式)
                                 - 频率 1: 业务关键 + 拼写错风险收口 (V6.182.2 范式)

V6.181 范式来源:
  - V6.181.1: 收口 5 个高频 (frequency >= 5)
  - V6.181.2: 收口 10 个中频 (frequency = 3)
  - V6.182.1: 收口 8 个 frequency = 2 跨多 file
  - V6.182.2: 收口 20 个 frequency = 1 业务关键
  - 跟 V6.176 enum defaultValue 范式一致

A.11 调研结果:
  - 27 个 SF Symbol 字面量散落 (16 freq=1 + 4 freq=2 + 5 freq=3 + 2 freq=4), 47 处使用
  - 14 个新候选未在 IconNames enum
  - 5 处已收口 enum 但 caller 仍用字面量 (V6.181 漏改)
"""
import os
import re
import sys
from collections import Counter, defaultdict

ROOT = "ImageGallery"

findings = defaultdict(list)

# 1. 扫 IconNames 已定义的 token
icon_names_enum = {}
icon_names_path = 'ImageGallery/UI/DesignTokens/IconNames.swift'
if os.path.exists(icon_names_path):
    text = open(icon_names_path).read()
    for m in re.finditer(r'static let (\w+)\s*=\s*"([^"]+)"', text):
        token_name = m.group(1)
        icon_value = m.group(2)
        icon_names_enum[icon_value] = token_name

# 2. 扫所有 SF Symbol 字面量
icon_counter = Counter()
icon_files = defaultdict(list)
icon_literal_locations = []  # (fpath, line, icon, defined_in_enum)

for dirpath, _, files in os.walk(ROOT):
    for f in files:
        if not f.endswith('.swift'):
            continue
        fpath = os.path.join(dirpath, f)
        if 'DesignTokens' in fpath:  # 跳过 IconNames 自身
            continue
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        # 找 systemImage: "X" / systemName: "X"
        for m in re.finditer(r'(?:systemImage|systemName):\s*"([^"]+)"', text):
            icon = m.group(1)
            line = text[:m.start()].count('\n') + 1
            icon_counter[icon] += 1
            icon_files[icon].append((fpath, line))
            if icon in icon_names_enum:
                icon_literal_locations.append((fpath, line, icon, icon_names_enum[icon]))

# 1. icon_literal — 报告未在 IconNames enum 的字面量
for icon, count in icon_counter.items():
    if icon in icon_names_enum:
        continue  # 跳过已收口 (在 2 报)
    # 跨 file 检查 (V6.182.1 范式)
    unique_files = len(set(f for f, _ in icon_files[icon]))
    severity = 'MED' if unique_files > 1 else 'LOW'
    if unique_files == 1 and count == 1:
        severity = 'LOW'  # 1 file 1 处, V6.182.2 范式候选
    findings['icon_literal'].append((
        icon, count, unique_files, severity,
        [f"{fpath.split('/')[-1]}:{line}" for fpath, line in icon_files[icon][:5]]
    ))

# 2. icon_orphan — 已收口 enum 但 caller 仍用字面量
for fpath, line, icon, token_name in icon_literal_locations:
    findings['icon_orphan'].append((
        fpath, line, icon, token_name,
        f'IconNames.{token_name} 已定义, 但 caller 仍用 \"{icon}\" 字面量 (V6.181 漏改)'
    ))

# 3. icon_freq_distribution — 频率分布
freq_dist = Counter(icon_counter.values())
for freq, count in sorted(freq_dist.items()):
    findings['icon_freq_distribution'].append((
        freq, count, '',
        f'frequency={freq}: {count} icons (frequency >= 3: 高频 V6.181 范式 / 2: 跨多 file V6.182.1 / 1: 业务关键 V6.182.2)'
    ))

# Report
total = sum(len(v) for v in findings.values())
if total == 0:
    print(f"✅ 0 issue (扫 {len(icon_counter)} 个 SF Symbol 字面量)")
    sys.exit(0)
for cat in sorted(findings.keys()):
    items = findings[cat]
    print(f"=== {cat} ({len(items)}) ===")
    if cat == 'icon_literal':
        # 按 frequency 降序
        for item in sorted(items, key=lambda x: (-x[1], x[0])):
            icon, count, unique_files, severity, locations = item
            print(f"  [{severity}] {icon:30} frequency={count}, files={unique_files}: {locations[0] if locations else ''}")
    elif cat == 'icon_orphan':
        for fpath, line, icon, token, msg in items[:30]:
            print(f"  {fpath.split('/')[-1]}:{line} \"{icon}\" → IconNames.{token}")
        if len(items) > 30:
            print(f"  ... and {len(items) - 30} more")
    else:  # icon_freq_distribution
        for freq, count, _, msg in items:
            print(f"  {msg}")
print(f"\nTotal: {total}")
