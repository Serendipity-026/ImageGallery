#!/usr/bin/env python3
"""swiftdata-query-audit.py — V6.210 A.6 audit 工具.

A.6 阶段: SwiftData @Query 性能深入. 扫 3 维度:
  1. duplicate_query_type (MED) — 同一 ModelType 在多个 view 重复 @Query
                                  (可能是 cache 共享, 也可能是 sort 分歧, 需人工判断)
  2. sort_divergence (MED)     — 同一 ModelType 不同 view 不同 sort key
                                  (强制多次 fetch, 不可 cache 共享)
  3. no_predicate (LOW)        — @Query 无 predicate, 全表扫
"""
import os
import re
import sys
from collections import defaultdict
from pathlib import Path

def extract_sort_key(params_text):
    """从 @Query(...) 参数里提取 sort key, 处理嵌套括号 (sort: [SortDescriptor(\X.Y)]).
    V6.402: FIX StandardSortDescriptors.x 静态常量模式识别."""
    idx = params_text.find('sort:')
    if idx < 0:
        return '<none>'
    rest = params_text[idx+5:].lstrip()
    # V6.402: 静态常量 sort 用法 (e.g. StandardSortDescriptors.photoByImportedDesc)
    if rest.startswith('StandardSortDescriptors.'):
        end = 0
        for i, ch in enumerate(rest):
            if ch.isalnum() or ch in '._':
                end = i + 1
            else:
                break
        return rest[:end]
    depth = 0
    in_bracket = False
    end = len(rest)
    for i, ch in enumerate(rest):
        if ch in '([':
            depth += 1
            in_bracket = True
        elif ch in ')]':
            depth -= 1
            if in_bracket and depth == 0:
                end = i + 1
                break
        elif ch == ',' and depth == 0:
            end = i
            break
        elif ch == '\n' and depth == 0:
            end = i
            break
    return rest[:end].strip()

ROOT = "ImageGallery"

# 扫所有 @Query 声明 (主 file, 不算注释)
findings = defaultdict(list)
all_queries = []  # [(model_type, sort_key, fpath, line)]

for dirpath, dirs, files in os.walk(ROOT):
    for f in files:
        if not f.endswith(".swift"):
            continue
        fpath = os.path.join(dirpath, f)
        try:
            text = open(fpath).read()
        except (OSError, UnicodeDecodeError):
            continue
        # 剥除 // 注释行 + /* */ 块
        cleaned = re.sub(r'//[^\n]*', '', text)
        cleaned = re.sub(r'/\*.*?\*/', '', cleaned, flags=re.DOTALL)
        # 找 @Query ... var name: [ModelType] (跳过 @Query( 各种参数)
        # V6.222.1: 改 robust regex——支持嵌套括号 (sort: [SortDescriptor(\Folder.order)])
        #   旧: @Query\s*(\([^)]*\))? — 只匹配 1 层括号, 漏 SidebarView 2 个 @Query
        #   新: @Query\b 之后 lazy match 到 var X: [Type], 单独提取 sort key
        for m in re.finditer(r'@Query\b[^;]*?var\s+(\w+)\s*:\s*\[(\w+)\]', cleaned):
            var_name = m.group(1)
            model_type = m.group(2)
            # 提取 sort key (从 @Query 与 var 之间)
            params = cleaned[m.start():m.end()]
            # V6.402: FIX (sort: <expr>) 后面任意字符, 直到第一个 ) — 单行 + StandardSortDescriptors 静态常量
            sort_match = re.search(r'sort:\s*([^)]+)\)', params)
            sort_key = extract_sort_key(params) if sort_match else '<none>'
            # 1-based line
            line = cleaned[:m.start()].count('\n') + 1
            all_queries.append((model_type, var_name, sort_key, fpath, line))
            # 3. no_predicate (但 sort 也算过滤, 只报 sort + predicate 都无)
            if not sort_match and 'predicate' not in params:
                findings['no_predicate'].append((fpath, line, f"@Query {var_name}: [{model_type}] 无 sort + 无 predicate (全表扫, 但只用于 count 时 OK)"))

# 1 + 2: 按 model_type 分组, 看重复 / sort 分歧
by_type = defaultdict(list)
for model_type, var_name, sort_key, fpath, line in all_queries:
    by_type[model_type].append((var_name, sort_key, fpath, line))

for model_type, queries in by_type.items():
    if len(queries) < 2:
        continue
    # 1. duplicate_query_type (>= 2 次)
    locations = [f"{Path(fp).name}:{ln} ({vn})" for vn, sk, fp, ln in queries]
    findings['duplicate_query_type'].append(
        ('<summary>', 0, f"{model_type} 重复 @Query {len(queries)} 次: {' / '.join(locations)}"))
    # 2. sort_divergence
    # V6.402 修: FIX <none> 不参与分歧判断 (V6.210 删了部分 @Query, 不是真正 sort 分歧)
    #   X前: 看到 <none> + StandardSortDescriptors.x X, X (误报)
    #   X后: XX sort key, X 1 种就X 0 分歧
    sort_keys = set(sk for vn, sk, fp, ln in queries if sk != '<none>')
    if len(sort_keys) > 1:
        findings['sort_divergence'].append(
            ('<summary>', 0, f"{model_type} sort 分歧 {len(sort_keys)} 种: {sorted(sort_keys)}"))

# Report
total = sum(len(v) for v in findings.values())
if total == 0:
    print(f"✅ 0 issue (扫 {len(all_queries)} 个 @Query)")
    sys.exit(0)
for cat in sorted(findings.keys()):
    items = findings[cat]
    print(f"=== {cat} ({len(items)}) ===")
    for fpath, line, msg in items[:30]:
        print(f"  {fpath}:{line} {msg}")
    if len(items) > 30:
        print(f"  ... and {len(items) - 30} more")
print(f"\nTotal: {total} (扫 {len(all_queries)} 个 @Query)")
sys.exit(0)
