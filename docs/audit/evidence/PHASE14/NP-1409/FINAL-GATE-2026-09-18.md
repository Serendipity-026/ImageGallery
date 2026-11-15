# NP-1409 最终 Gate 运行记录

> 日期：2026-09-18（最终复测完成于 2026-09-19）
>
> 范围：Phase 14 最终质量门禁的可重复自动化部分；VoiceOver 实际听读另见 NP-1408 人工验收清单。

## 已完成

- 静态门禁：`python3 scripts/run-static-analysis.py` 通过。private accessor、日志隐私、文档状态与 Localization Catalog 均为 0 个阻断项；文档状态审计确认当前任务为 `NP-1408 In Progress`。
- 扫描器自测：`python3 -m unittest discover -s scripts/tests -v` 通过（15/15）。
- 单元／集成矩阵：独立运行 `ImageGalleryTests`，result bundle 为 `/tmp/ImageGallery-NP1409-Unit-20260918-E.xcresult`。摘要为 1,059 通过、0 失败、1 跳过，整体结果为 Passed。
- 差异格式：`git diff --check` 通过。

## 运行环境与已知限制

- 前两次单元矩阵因 `/tmp` 可用空间仅 118MiB 而未能生成完整 result bundle；这些无效且可重建的临时产物已清理，释放空间后以新的隔离路径成功完成。该问题属于测试基础设施，不是产品失败。
- NP-1408 的 VoiceOver 实际听读顺序与播报仍需按其人工清单确认；自动化已覆盖 AX 元数据、键盘路径、辅助显示与三语言 UI。

## UI 首轮归因与定向复测

- 首轮完整 UI 矩阵结果为 57 通过、5 失败。失败集中在过期的成功导入横幅断言、依赖简体中文的相簿／标签侧栏查询，以及窄窗口视觉基线误把 Inspector 视为必须展示。
- 成功导入已恢复为仅刷新网格；失败导入仍保留可访问反馈。相簿和标签测试改为使用稳定的 `sidebar-allAlbums`／`sidebar-allTags` 标识。
- 窄窗口下点击 Inspector 先前会令工具栏进入激活态、但因宽度策略不挂载抽屉；现已在状态变更时立即执行折叠策略，避免误导性激活态。Viewer 视觉基线明确只验证紧凑窗口的图片优先行为。
- 5 项定向复测中前 4 项通过；Viewer 基线在修正后通过（1 通过、0 失败，bundle：`/tmp/ImageGallery-NP1409-UI-20260919-Viewer4.xcresult`）。
- 修正后的完整 `ImageGalleryUITests` 已重新执行并通过：62 通过、0 失败、0 跳过，正式 bundle：`/tmp/ImageGallery-NP1409-UI-20260919-Final.xcresult`。
- Release 构建通过；`ruby scripts/release-gate.rb` 的 11 项发布门禁全部通过，`git diff --check` 通过。

## 最终结论

NP-1409 的所有可自动化 Gate 已闭环：静态审计、扫描器自测、单元／集成矩阵、完整 UI 矩阵、Release 构建、发布门禁和差异格式检查均为通过。保留的唯一人工项目是 NP-1408 VoiceOver 听读验收；该项目不影响自动化门禁结论，但在发布前应由实际使用 VoiceOver 的验收者按清单完成确认。
