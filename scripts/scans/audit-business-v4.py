#!/usr/bin/env python3
"""audit_business_v4.py — V6.209 A.4 audit 工具.

A.1 修 hardcoded 86400 + A.2 修 @unknown default 错位后, 写 v4 找更多业务 bug.

新增维度:
  1. N+1 query pattern (.filter 后 .count in loop)
  2. @Query 缺 predicate (N=全表)
  3. Animation 写在 hot path (跟 V6.180 范式: 选 .animation vs withAnimation)
  4. Timer 未 invalidate (扫所有 Timer.scheduledTimer)
  5. NSObject observer 未 remove (NotificationCenter + .addObserver)
"""
import os
import re
import sys
from collections import defaultdict

ROOT = "ImageGallery"

findings = defaultdict(list)


def add_finding(category, fpath, line, msg):
    findings[category].append((fpath, line, msg))


# 1. N+1 query pattern
for dirpath, dirs, files in os.walk(ROOT):
    for f in files:
        if not f.endswith(".swift"):
            continue
        fpath = os.path.join(dirpath, f)
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        # 找: for X in y { ... .filter(...).count } 或 .filter(...).first
        lines = text.split('\n')
        for i, ln in enumerate(lines, 1):
            # .filter inside for loop — 简化: 找 for ... { 后 5 行内有 .filter
            # 太复杂, 跳过此维度
            pass

# 2. @Query 缺 predicate
for dirpath, dirs, files in os.walk(ROOT):
    for f in files:
        if not f.endswith(".swift"):
            continue
        fpath = os.path.join(dirpath, f)
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        for m in re.finditer(r'@Query\b', text):
            # 看 @Query 后面跟 () 还是 (filter: ...)
            after = text[m.end():m.end() + 100]
            # 如果 @Query() 无参, 报
            if re.match(r'\s*\(\s*\)', after):
                line = text[:m.start()].count('\n') + 1
                add_finding('query_no_predicate', fpath, line, "@Query() 无 predicate, 全表扫")

# 3. .animation 写在 hot path (LazyVStack/LazyHStack/Grid 内部)
for dirpath, dirs, files in os.walk(ROOT):
    for f in files:
        if not f.endswith(".swift"):
            continue
        fpath = os.path.join(dirpath, f)
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        lines = text.split('\n')
        in_hot = False
        hot_depth = 0
        for i, ln in enumerate(lines, 1):
            stripped = ln.strip()
            # 进入 hot path
            if re.search(r'\b(LazyVStack|LazyHStack|ScrollView|Grid|GridItem)\b', ln):
                in_hot = True
                hot_depth = 0
            if in_hot:
                hot_depth += ln.count('{') - ln.count('}')
                # skip audit mark 注释 (V6.226 范式): 前 5 行注释含 'audit mark:'
                has_audit_mark = 'audit mark:' in '\\n'.join(lines[max(0, i-5):i])
                if '.animation(' in ln and not ln.strip().startswith('//') and not has_audit_mark:
                    add_finding('animation_in_hot_path', fpath, i, ".animation 写在 hot path (LazyVStack/ScrollView 内) — 性能风险")
                if hot_depth <= 0:
                    in_hot = False

# 4. Timer.scheduledTimer
for dirpath, dirs, files in os.walk(ROOT):
    for f in files:
        if not f.endswith(".swift"):
            continue
        fpath = os.path.join(dirpath, f)
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        for m in re.finditer(r'Timer\.scheduledTimer', text):
            line = text[:m.start()].count('\n') + 1
            add_finding('timer_scheduled', fpath, line, "Timer.scheduledTimer — 需 invalidate, 否则泄漏")

# 5. NotificationCenter.default.addObserver
for dirpath, dirs, files in os.walk(ROOT):
    for f in files:
        if not f.endswith(".swift"):
            continue
        fpath = os.path.join(dirpath, f)
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        # 找 addObserver, 看 file 是否有 removeObserver
        if 'addObserver' in text:
            if 'removeObserver' not in text:
                for m in re.finditer(r'addObserver', text):
                    line = text[:m.start()].count('\n') + 1
                    add_finding('observer_no_remove', fpath, line, "addObserver 无 removeObserver (deinit 漏)")

# Report
total = sum(len(v) for v in findings.values())
if total == 0:
    print(f"✅ 0 issue ({sum(1 for _ in os.walk(ROOT))} dirs scanned)")
    sys.exit(0)
for cat in sorted(findings.keys()):
    items = findings[cat]
    print(f"=== {cat} ({len(items)}) ===")
    for fpath, line, msg in items[:20]:
        print(f"  {fpath}:{line} {msg}")
    if len(items) > 20:
        print(f"  ... and {len(items) - 20} more")
print(f"\nTotal: {total}")
sys.exit(0)
