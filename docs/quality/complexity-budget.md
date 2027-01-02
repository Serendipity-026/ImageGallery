---
id: STANDARD-COMPLEXITY-BUDGET
title: 候选函数复杂度预算
type: standard
status: active
version: 1.0
created: 2027-01-02
updated: 2027-01-02
scope: Swift 生产代码
---

# 候选函数复杂度预算

`scripts/engineering-health.py` 把满足任一条件的函数列为复杂度候选：

- 超过 60 行；
- 嵌套深度超过 4；
- 分支（`if` / `guard` / `case` / `for` / `while` / `catch`）超过 10；
- 参数超过 6。

`scripts/check-complexity.py` 把这些候选记录到 `scripts/complexity-budgets.json`，
键为相对 `ImageGallery/` 的 `路径::方法名`（同文件同名重载按行号追加 `#1`、`#2`），
值为 `branches` / `depth` / `lines` / `parameters`。预算只允许下降：

- 新进入候选阈值的函数没有资产条目 → 门禁 FAIL，要求拆分；
- 任一指标高于记录值 → 门禁 FAIL，不允许上调预算；
- 函数缩小或退出候选 → 必须运行 `python3 scripts/check-complexity.py --update-budgets`
  收紧基线，否则按 stale budget 报错；
- `--update-budgets` 默认拒绝新增候选或指标增长；只有经过审查的例外才允许显式传
  `--allow-growth`。

当前基线共 86 个候选函数（2027-01-02 从 90 降到 86：`DocumentThumbnailGenerator.image`、
`VideoThumbnailGenerator.image`、`PhotosMainContentView.startFlightTask`（现由
`SharedTransitionFlightDriver` 驱动）与 `PhotoDetailKeyboardHandler.handleWindowKeyEvent`
已按职责拆成小方法）。候选列表是词法统计结果，嵌套类型、计算属性与闭包内部分支
不作为独立函数统计。

## 操作

```bash
# 校验当前候选函数是否仍在预算内
python3 scripts/check-complexity.py

# 拆分或删除代码后收紧预算
python3 scripts/check-complexity.py --update-budgets
```

该门禁接入 `python3 scripts/run-static-analysis.py` 的 `complexity-budgets` 项；
`scripts/tests/test_complexity_budgets.py` 覆盖新增候选、增长拒绝、缩小收紧、
重载键名与仓库基线一致性。体量层面的文件/目录/类型预算见
[file-size-budget.md](file-size-budget.md)。
