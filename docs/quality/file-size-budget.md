---
id: STANDARD-FILE-SIZE-BUDGET
title: 文件与目录体量预算
type: standard
status: active
version: 1.0
created: 2026-12-31
updated: 2026-12-31
scope: Swift 生产代码
---

# 文件与目录体量预算

`scripts/check-project-layout.py` 对生产 Swift 代码执行两道体量阈值：

- 单个文件超过 **400 行**；
- 单个目录直接包含超过 **15 个 Swift 文件**。

超过阈值不是立即失败，但会记入 `scripts/size-budgets.json` 形成预算。预算只允许下降：

- 新文件越过阈值、已有文件行数增长、目录文件数增长 → 门禁 FAIL，要求拆分；
- 文件或目录已缩小 → 同一提交内运行 `python3 scripts/check-project-layout.py --update-budgets`
  下调预算，否则按 stale budget 报错。

## 为什么是预算而不是上限

`GridViewModel`、`Copy`、`PhotosMainContentView` 等历史巨型类型已按职责分布在多个文件中，
单文件均在阈值内；`Presentation/ViewModels/Settings/Settings.swift` 的持久化加载与 legacy
迁移也已抽到 `SettingsLoader.swift`，单文件预算当前无超限条目。
预算把"不再变胖"变成可执行门禁，并在每次缩小时锁住收益；拆分按
[架构文档](../../ARCHITECTURE.md) 的职责边界渐进推进。

## 操作

```bash
# 查看当前 review 项与预算校验结果
python3 scripts/check-project-layout.py

# 拆分或删除代码后收紧预算（只应改小）
python3 scripts/check-project-layout.py --update-budgets
```

该门禁接入 `python3 scripts/run-static-analysis.py` 与 CI 的 `static-analysis` job；
`scripts/tests/test_project_layout.py` 断言仓库预算与当前代码树一致。
