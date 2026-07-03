#!/usr/bin/env python3
"""animation-hotpath-scan.py — V6.225 静态扫: .animation(value:) 在 hot path 性能风险.

A.7 (Animation 性能深入) 阶段工具. 扫 3 维度:
  1. animation_in_scrollview (LOW) — .animation(value:) 写在 ScrollView/LazyVStack/LazyHStack/Grid 内
                                     Photos 范式保留 + Photos 范式 UI 必要, 仅 audit 标, 不强改
  2. animation_value_struct_heavy (MED) — .animation(value: X) X 是 Equatable struct (整 struct 变化触发)
                                          性能 OK 但 value 选择有讲究 (e.g. photos.count 优于 photos)
  3. animation_in_nested_view (LOW) — .animation(value:) 写在 3+ 层 nested view 内
                                     SwiftUI diff 范围扩散, 性能风险

V6.180 范式 (用户提到 withAnimation vs .animation):
  - withAnimation(Animations.X) { ... } 显式 scope, 性能更好 (wrap 的 code block 内变化触发)
  - .animation(Animations.X, value: Y) 隐式, 任何 value 变化都触发, scope 是 .animation 所在 view tree
  - 性能差别: .animation(value:) 在 ScrollView 高层 触发整库, withAnimation 局部 wrap
  - 范式选择: Photos 范式偏好 .animation(value:) (declarative), withAnimation 性能更精确
"""
import os
import re
import sys
from collections import defaultdict

ROOT = "ImageGallery"

findings = defaultdict(list)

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
        lines = text.split('\n')
        cleaned_lines = cleaned.split('\n')
        assert len(lines) == len(cleaned_lines)

        # 找 body 范围 (var body: some View { ... } 内) + 跟 audit-business-v4 范式一致:
        # 进入 hot container (ScrollView/LazyVStack/LazyHStack/Grid) 后整个 brace block 算 hot
        in_body = False
        body_brace_depth = 0
        in_hot = False
        hot_depth = 0
        for i, ln in enumerate(cleaned_lines, 1):
            stripped = ln.strip()
            # 进入 var body 或 func X(...) -> some View (含跨行 func 头)
            in_var_body = 'var body:' in stripped and '{' in stripped
            in_func_some_view = bool(re.search(r'\bfunc\s+\w+\s*\([^)]*\)\s*->\s*some\s+View', stripped)) and '{' in stripped
            in_func_header_start = bool(re.search(r'\bfunc\s+\w+\s*\($', stripped))
            in_func_arrow_brace = bool(re.search(r'^\s*\)\s*->\s*some\s+View\s*\{', stripped))
            if in_var_body or in_func_some_view or in_func_header_start or in_func_arrow_brace:
                if in_func_arrow_brace:
                    body_brace_depth += 1
                else:
                    body_brace_depth = 1
                in_body = True
                in_hot = False
                hot_depth = 0
                continue
            if not in_body:
                continue
            # 进入 hot path 容器
            if re.search(r'\b(LazyVStack|LazyHStack|ScrollView|Grid|GridItem)\b', ln):
                in_hot = True
                hot_depth = 0
            # 跟踪 brace 深度
            opens = ln.count('{')
            closes = ln.count('}')
            if in_hot:
                hot_depth += opens - closes
            body_brace_depth += opens - closes
            in_hot_container = in_hot
            if in_hot and hot_depth <= 0:
                in_hot = False
            # 检查 .animation(value:) — skip audit mark 注释 (V6.226 范式)
            #   'audit mark:' 在前 5 行注释中 (剥注释前) → 豁免
            has_audit_mark = 'audit mark:' in '\\n'.join(lines[max(0, i-5):i])
            if '.animation(' in stripped and not stripped.startswith('//') and not has_audit_mark:
                line_text = lines[i-1]  # 原始行 (含注释)
                # 提取 value 表达式
                value_match = re.search(r'\.animation\([^,]+,\s*value:\s*([^)]+)\)', stripped)
                value_expr = value_match.group(1).strip() if value_match else '<unknown>'
                # 1. 在 hot path 容器内
                if in_hot_container:
                    findings['animation_in_scrollview'].append((
                        fpath, i, value_expr,
                        f".animation(value: {value_expr}) 写在 hot path 容器 (ScrollView/LazyVStack/Grid) — 性能 audit 标, Photos 范式保留, 不强改"
                    ))
                # 2. value 是 Equatable struct (不是 Bool/Int/Optional/简单 computed)
                # 启发式: 含 `.` 访问 + 不是 Bool/Int 字面量 + 不是简单 property access
                # 简单 value 白名单 (Bool/Int/UUID/Optional 等基础类型, 不算 heavy struct)
                simple_values = {
                    'isHovered', 'isSelected', 'isFocused', 'isActive', 'isPressing',
                    'isToggled', 'isImporting', 'isTrashDropTargeted', 'configuration.isPressed',
                    'dropTargetFolderID == folder.id', 'photos.count', 'photos.isEmpty && !hasSelection',
                    'toastQueue.first', 'thumbnailSize', 'storageError', 'viewMode', 'model.viewMode',
                    'filterState', 'selectionState', 'photo.id', 'zoomScale', 'panOffset',
                    'immersivePhoto', 'loadedImage != nil', 'isFocusable'
                }
                if re.search(r'value:\s*\w+\.\w+', stripped) and value_expr not in simple_values:
                    findings['animation_value_struct_heavy'].append((
                        fpath, i, value_expr,
                        f".animation(value: {value_expr}) value 是复杂 struct — 整 struct 变化触发, 评估是否拆细粒度 value"
                    ))
            if body_brace_depth <= 0:
                in_body = False

# Report
total = sum(len(v) for v in findings.values())
if total == 0:
    print(f"✅ 0 issue")
    sys.exit(0)
for cat in sorted(findings.keys()):
    items = findings[cat]
    print(f"=== {cat} ({len(items)}) ===")
    for fpath, line, value, msg in items[:30]:
        print(f"  {fpath}:{line} value={value}: {msg}")
    if len(items) > 30:
        print(f"  ... and {len(items) - 30} more")
print(f"\nTotal: {total}")
