#!/usr/bin/env python3
"""
SwiftUI @ToolbarContentBuilder / @ViewBuilder body 顶层 items 计数检查.

SwiftUI buildBlock overload 只支持 C0...C9 (10 args). body 超 10 顶层 items
Swift 编译器报误导错 "Extra arguments at positions #11, #12, #13" anchored 第 1 个 item.

退出码:
  0 = 无 violation
  1 = 有 violation (stdout 输出 detail)

Usage: python3 scripts/swiftui-builder-lint.py
"""
import re
import os
import sys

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
        issues = count_builder_items_in_file(f)
        all_issues.extend(issues)
    if all_issues:
        for issue in all_issues:
            print(issue)
        sys.exit(1)
    else:
        sys.exit(0)

if __name__ == "__main__":
    main()
