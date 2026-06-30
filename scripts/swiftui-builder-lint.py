#!/usr/bin/env python3
"""
SwiftUI View 复杂度检查.

3 个 lint:
  1. @ToolbarContentBuilder / @ViewBuilder body 顶层 items 计数 ≤ 10
     SwiftUI buildBlock overload 只支持 C0...C9 (10 args)
  2. View 表达式连续 .modifier with closure 数量 ≤ 30
     Swift type-check 推断时间, 30+ chained 容易超时
  3. .task / .onAppear / .onChange / .onReceive 闭包 顶层 statements ≤ 15
     closure body 复杂也让 type-check 超时 (V-9 hotfix #11 root cause)

退出码:
  0 = 无 violation
  1 = 有 violation (stdout 输出 detail)

Usage: python3 scripts/swiftui-builder-lint.py
"""
import re
import os
import sys

CLOSURE_MODIFIERS = ('.task', '.onAppear', '.onDisappear', '.onChange', '.onReceive', '.onSubmit',
                     '.onTapGesture', '.onLongPressGesture', '.onHover', '.onDrop', '.focused',
                     '.onKeyPress', '.onMove', '.onDelete', '.onInsert')

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
def matches_modifier_with_closure(stripped):
    """Check if a stripped line is a .modifier call with a closure (on same line).
    E.g., '.task {', '.onChange(of: x) { _, _ in }', '.onReceive(pub) { _ in }'"""
    if not stripped.startswith('.'):
        return False
    m = re.match(r'^\.(\w+)', stripped)
    if not m:
        return False
    rest = stripped[m.end():].lstrip()
    if not rest.startswith('('):
        return rest.startswith('{')
    depth = 1
    i = 1
    while i < len(rest) and depth > 0:
        if rest[i] == '(':
            depth += 1
        elif rest[i] == ')':
            depth -= 1
        i += 1
    if depth != 0:
        return False
    while i < len(rest) and rest[i] == ' ':
        i += 1
    return i < len(rest) and rest[i] == '{'

def is_closure_modifier_call(stripped):
    """Check if line starts with a CLOSURE_MODIFIERS prefix and contains { eventually."""
    for cm in CLOSURE_MODIFIERS:
        if stripped.startswith(cm + '(') or stripped.startswith(cm + ' {') or stripped.startswith(cm + '{'):
            return True
    return False

def find_closure_body_range(lines, k, body_end):
    """Given line k that starts a closure modifier, find (body_start_line, body_end_line) of the closure body."""
    # Find the { (may be on same line or later)
    l = lines[k]
    brace_pos = -1
    for ci, c in enumerate(l):
        if c == '{':
            brace_pos = ci
            break
    if brace_pos < 0:
        # Scan forward
        m = k + 1
        while m < body_end:
            if '{' in lines[m]:
                brace_pos = lines[m].index('{')
                k = m
                break
            m += 1
    if brace_pos < 0:
        return None, None
    
    # Now scan from this { forward to find matching }
    depth = 0
    line_idx = k
    char_idx = brace_pos
    while line_idx < body_end:
        l = lines[line_idx]
        for ci in range(char_idx, len(l)):
            c = l[ci]
            if c == '{':
                depth += 1
            elif c == '}':
                depth -= 1
                if depth == 0:
                    return (k, brace_pos + 1 if k == line_idx else 0), (line_idx, ci)
        line_idx += 1
        char_idx = 0
    return None, None

# ---------------------------------------------------------------------------
# Lint 1: builder body items 计数 ≤ 10
# ---------------------------------------------------------------------------
def count_builder_items_in_file(filepath):
    issues = []
    try:
        with open(filepath, "r") as f:
            lines = f.read().split("\n")
    except:
        return issues
    i = 0
    while i < len(lines):
        line = lines[i]
        builder_match = re.search(r"@ToolbarContentBuilder\b|@ViewBuilder\b", line)
        if builder_match:
            builder_type = "ToolbarContent" if "ToolbarContentBuilder" in line else "View"
            for j in range(i, min(i+3, len(lines))):
                func_match = re.search(r"\b(?:private )?(?:var|func) (\w+)\s*(?:\([^)]*\))?\s*(?:->\s*some\s+\w+)?\s*\{", lines[j])
                if func_match:
                    func_name = func_match.group(1)
                    body_start = None
                    depth = 0
                    body_end = None
                    for k in range(j, len(lines)):
                        for c in lines[k]:
                            if c == "{":
                                if depth == 0 and body_start is None:
                                    body_start = k + 1
                                depth += 1
                            elif c == "}":
                                depth -= 1
                                if depth == 0:
                                    body_end = k
                                    break
                        if body_start is not None and depth == 0:
                            break
                    if body_start is not None and body_end is not None:
                        top_items = 0
                        item_depth = 0
                        for line_idx in range(body_start, body_end):
                            bl = lines[line_idx]
                            stripped = bl.strip()
                            if not stripped or stripped.startswith("//"):
                                continue
                            if item_depth == 0 and not stripped.startswith((".", "}", "*", "/")):
                                leading = len(bl) - len(bl.lstrip())
                                if leading == 8:
                                    top_items += 1
                            for c in stripped:
                                if c == "{":
                                    item_depth += 1
                                elif c == "}":
                                    item_depth -= 1
                        if top_items > 10:
                            issues.append(f"  {filepath}:{j+1} {builder_type}Builder.{func_name}() body 顶层 items = {top_items} (限 ≤ 10)")
                    i = j + 1
                    break
        i += 1
    return issues

# ---------------------------------------------------------------------------
# Lint 2 + 3: chained View modifier + closure body complexity
# ---------------------------------------------------------------------------
def count_view_complexity_in_file(filepath):
    issues = []
    try:
        with open(filepath, "r") as f:
            lines = f.read().split("\n")
    except:
        return issues

    i = 0
    while i < len(lines):
        line = lines[i]
        decl_match = re.search(r'\b(?:private |public |internal |@MainActor\s+)*\b(func|var)\s+(\w+)', line)
        if decl_match is None:
            i += 1
            continue
        kind = decl_match.group(1)
        func_name = decl_match.group(2)
        decl_line = i

        # Find the opening brace
        depth = 0
        body_start = None
        body_end = None
        j = i
        found_some_view = False
        while j < len(lines):
            l = lines[j]
            in_string = False
            in_comment = False
            k = 0
            while k < len(l):
                c = l[k]
                if c == '/' and k+1 < len(l) and l[k+1] == '/':
                    in_comment = True
                    break
                if c == '"' and (k == 0 or l[k-1] != '\\'):
                    in_string = not in_string
                if not in_string and not in_comment:
                    if c == '{':
                        if depth == 0 and body_start is None:
                            body_start = j + 1
                        depth += 1
                    elif c == '}':
                        depth -= 1
                        if depth == 0:
                            body_end = j
                            break
                k += 1
            if 'some View' in l or ': some View' in l:
                found_some_view = True
            if body_start is not None and depth == 0:
                break
            j += 1
        
        if body_start is None or body_end is None or not found_some_view:
            i += 1
            continue

        # Lint 2: Count .modifier with closure at body top-level
        chain_count = 0
        # Track depth across the body to know when we're at top of body
        item_depth = 0
        for k in range(body_start, body_end):
            bl = lines[k]
            stripped = bl.strip()
            if not stripped or stripped.startswith("//"):
                continue
            if item_depth == 0 and matches_modifier_with_closure(stripped):
                chain_count += 1
            for c in stripped:
                if c == '{':
                    item_depth += 1
                elif c == '}':
                    item_depth -= 1
        
        if chain_count > 30:
            issues.append(f"  {filepath}:{decl_line+1} {kind} {func_name}() chained .modifier with closure = {chain_count} (限 ≤ 25, 防止 type-check timeout)")

        # Lint 3: For each .task / .onAppear / etc closure at top of body, count statements
        # Walk body again, this time track closures
        item_depth = 0
        in_modifier_closure = None
        closure_start_line = None
        closure_body_indent = None
        closure_statements = 0
        
        for k in range(body_start, body_end):
            bl = lines[k]
            stripped = bl.strip()
            if not stripped or stripped.startswith("//"):
                continue
            
            # Update depth based on line
            line_open = bl.count('{')
            line_close = bl.count('}')
            
            # If we just opened a closure that we should track
            just_opened = False
            if in_modifier_closure is None and item_depth == 0 and is_closure_modifier_call(stripped):
                in_modifier_closure = stripped.split('{')[0].strip()
                closure_start_line = k + 1
                closure_statements = 0
                if '{' in stripped:
                    current_indent = len(bl) - len(bl.lstrip())
                    closure_body_indent = current_indent + 4
                else:
                    m = k + 1
                    while m < body_end and '{' not in lines[m]:
                        m += 1
                    if m < body_end:
                        m_indent = len(lines[m]) - len(lines[m].lstrip())
                        closure_body_indent = m_indent + 4
                    else:
                        closure_body_indent = 12
                just_opened = True
            
            # If we're inside a tracked closure, count statements at closure_body_indent
            # Statements inside the closure are at item_depth == 1 (modifier's { incremented it)
            if in_modifier_closure is not None and item_depth == 1 and not just_opened:
                current_indent = len(bl) - len(bl.lstrip())
                if current_indent == closure_body_indent and stripped and not stripped.startswith(('.', '}', '/', '*')):
                    closure_statements += 1
            
            # Update depth for the next iteration
            for c in stripped:
                if c == '{':
                    item_depth += 1
                elif c == '}':
                    item_depth -= 1
                    if in_modifier_closure is not None and item_depth == 0:
                        if closure_statements > 10:
                            issues.append(f"  {filepath}:{closure_start_line} {in_modifier_closure} closure 顶层 statements = {closure_statements} (限 ≤ 10, 防止 type-check timeout)")
                        in_modifier_closure = None
                        closure_statements = 0
                        closure_body_indent = None
        
        i = body_end + 1
    return issues

def main():
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    swift_files = []
    for root, dirs, files in os.walk(os.path.join(repo_root, "ImageGallery")):
        if "ImageGalleryTests" in root:
            continue
        for f in files:
            if f.endswith(".swift"):
                swift_files.append(os.path.join(root, f))
    all_issues = []
    for f in swift_files:
        all_issues.extend(count_builder_items_in_file(f))
        all_issues.extend(count_view_complexity_in_file(f))
    if all_issues:
        for issue in all_issues:
            print(issue)
        sys.exit(1)
    else:
        sys.exit(0)

if __name__ == "__main__":
    main()
