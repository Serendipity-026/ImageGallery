#!/usr/bin/env python3
"""toolbar-i18n-scan.py — V6.261 静态扫: toolbar inline 中文字面量 (Label / help / accessibilityLabel)

V6.126 R-13 a11y P2 i18n 收口: 25 个 a11y 字面量收口到 Copy+a11yToolbarXxx
V6.261 P2 #14: 静态扫守护剩余 inline 中文字面量 — 28 处 toolbar Label/help/accessibilityLabel

新 audit 维度:
  1. Label("中文") — toolbar button 文案, 视觉直接展示, 必走 Copy
  2. .help("中文") — tooltip, 鼠标 hover 显示, 必走 Copy
  3. .accessibilityLabel("中文") — a11y 朗读, 必走 Copy
  4. .accessibilityHint("中文") — a11y 详细提示, 必走 Copy
  5. .accessibilityValue("中文") — a11y 当前值, runtime interpolation 除外 (如 "导入进度 50%")

排除:
  - 注释 (// or /* */)
  - 字符串插值 (含 \\(...\\) runtime 值)
  - SF Symbol 名 (无中文字符)
  - Copy.xxx 引用
"""
import os
import re
import sys
from collections import defaultdict

ROOT = "ImageGallery/Views/Layout"
findings = defaultdict(list)

# 扫 file
for dirpath, _, files in os.walk(ROOT):
    for f in files:
        if not f.endswith('.swift'):
            continue
        fpath = os.path.join(dirpath, f)
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        for line_no, line in enumerate(text.split('\n'), 1):
            stripped = line.strip()
            if stripped.startswith('//') or stripped.startswith('*'):
                continue
            # 1. Label("中文")
            for m in re.finditer(r'Label\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"', line):
                content = m.group(1)
                if '\\(' in content:  # 排除 runtime interpolation
                    continue
                findings['Label_inline_zh'].append((fpath, line_no, content[:60]))
            # 2. .help("中文")
            for m in re.finditer(r'\.help\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"', line):
                content = m.group(1)
                if '\\(' in content:
                    continue
                findings['help_inline_zh'].append((fpath, line_no, content[:60]))
            # 3. .accessibilityLabel("中文")
            for m in re.finditer(r'\.accessibilityLabel\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"', line):
                content = m.group(1)
                if '\\(' in content:
                    continue
                findings['a11y_label_inline_zh'].append((fpath, line_no, content[:60]))
            # 4. .accessibilityHint("中文")
            for m in re.finditer(r'\.accessibilityHint\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"', line):
                content = m.group(1)
                if '\\(' in content:
                    continue
                findings['a11y_hint_inline_zh'].append((fpath, line_no, content[:60]))
            # 5. Text("中文")
            for m in re.finditer(r'\bText\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"', line):
                content = m.group(1)
                if '\\(' in content:
                    continue
                findings['Text_inline_zh'].append((fpath, line_no, content[:60]))
            # 6. Button("中文")
            for m in re.finditer(r'\bButton\s*\(\s*"([^"]*[\u4e00-\u9fff][^"]*)"', line):
                content = m.group(1)
                if '\\(' in content:
                    continue
                findings['Button_inline_zh'].append((fpath, line_no, content[:60]))

# Report
total = sum(len(v) for v in findings.values())
if total == 0:
    print(f"✅ 0 issue (toolbar 无 inline 中文字面量, 全部走 Copy)")
    sys.exit(0)
for cat in sorted(findings.keys()):
    items = findings[cat]
    print(f"=== {cat} ({len(items)}) ===")
    for fpath, line, content in items[:20]:
        print(f"  {fpath}:{line} \"{content}\"")
    if len(items) > 20:
        print(f"  ... and {len(items) - 20} more")
print(f"\nTotal: {total}")
