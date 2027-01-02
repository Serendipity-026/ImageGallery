---
id: STANDARD-FILE-SIZE-BUDGET
title: 文件、目录与类型体量预算
type: standard
status: active
version: 1.0
created: 2026-12-31
updated: 2027-01-01
scope: Swift 生产代码
---

# 文件、目录与类型体量预算

`scripts/check-project-layout.py` 对生产 Swift 代码执行三道体量阈值：

- 单个文件超过 **400 行**；
- 单个目录直接包含超过 **15 个 Swift 文件**；
- 单个类型按片段累加超过 **800 行**（只在 `ImageGallery/` 内声明的类型计入；对
  `View` 等外部类型的扩展只是辅助面，不计入）。

超过阈值不是立即失败，但会记入 `scripts/size-budgets.json` 形成预算。预算只允许下降：

- 新文件越过阈值、已有文件行数增长、目录文件数增长、类型跨片段累加增长 → 门禁 FAIL，要求拆分或抽出协作对象；
- 文件、目录或类型已缩小 → 同一提交内运行 `python3 scripts/check-project-layout.py --update-budgets`
  下调预算，否则按 stale budget 报错。

## 为什么是预算而不是上限

`GridViewModel`、`Copy`、`PhotosMainContentView` 等历史巨型类型已按职责分布在多个文件中，
`Presentation/ViewModels/Settings/Settings.swift` 的持久化加载与 legacy 迁移已抽到
`SettingsLoader.swift`，单文件预算当前无超限条目。2027-01-01 的类型收紧把六个千行级类型
全部拆出协作对象后降到 800 行以下：`PhotosMainContentView`（1,685 → 776）、
`ContentViewModel`（1,193 → 719）、`PhotosMainWindowView`（1,150 → 635）、
`NativePhotoCollectionItem`（1,140 → 761）、`ImportViewModel`（916 → 620），以及
`GridViewModel`（2,657 → 1,549 → 718，先抽出编辑与删除协作对象，再抽出照片数据派生、
选择派生、库存统计、导航、相簿操作与侧栏实体解析）。`scripts/size-budgets.json` 当前
`files`、`directories`、`types` 三项均为空。它们按类型只减不增地记录，每次抽出协作对象
或减少片段后必须同步收紧预算。预算把"不再变胖"变成可执行门禁，并在每次缩小时锁住收益；
拆分按[架构文档](../../ARCHITECTURE.md) 的职责边界渐进推进。

## 操作

```bash
# 查看当前 review 项与预算校验结果
python3 scripts/check-project-layout.py

# 拆分或删除代码后收紧预算（只应改小）
python3 scripts/check-project-layout.py --update-budgets
```

该门禁接入 `python3 scripts/run-static-analysis.py` 与 CI 的 `static-analysis` job；
`scripts/tests/test_project_layout.py` 断言仓库预算与当前代码树一致。
