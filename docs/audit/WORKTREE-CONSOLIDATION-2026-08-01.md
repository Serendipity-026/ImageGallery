# 工作区收口清单 — 2026-08-01

## 目的与边界

本清单只整理当前工作区的提交边界；不重置、丢弃或改写任何现有实现。目标是把混合改动收口为可独立审查、测试和回滚的提交，再开始后续产品迭代。

## 安全快照

- 工作分支：`codex/worktree-consolidated-2026-07-20`
- 安全分支：`codex/worktree-safety-2026-08-01`
- 安全快照：`stash@{0}`（`safety snapshot 2026-08-01 before worktree consolidation`）
- 快照提交：`fa5cb1e3`
- 快照前后工作区条目数：250

安全分支和暂存快照都保留，直到所有分组提交完成并通过最终发布门禁。

## 审计结果

- 已跟踪文件：162 个，约 8,900 行新增、5,607 行删除。
- 未跟踪内容主要是新增产品代码、测试及 99 项审计证据。
- 当前索引为空；尚未存在半暂存提交。
- 这是多条已验证产品线与一次架构收口共同叠加的工作区，不能按目录整体暂存。

## 归属分组

| 批次 | 主题 | 主要范围 | 风险 |
| --- | --- | --- | --- |
| C1 | 资料库基础与窗口级状态架构 | Schema 迁移、照片元数据、多相簿关系、恢复与健康服务、窗口生命周期、Grid 缓存、导入会话 | 高 |
| C2 | 原生界面与工作流 | 图库/大图/工具栏/侧边栏、设置页、设计令牌、可访问性、本地化、待整理、活跃筛选、导入横幅与重复图审查 | 中 |
| C3 | 质量证据与执行资料 | 主计划、审计报告、视觉与性能证据、设计 QA、性能录制脚本 | 低 |

## 交叉文件规则

以下文件包含多个批次的变更，必须按 diff hunk 归类，不可整文件暂存：

- `ImageGallery/App/ImageGalleryApp.swift`
- `ImageGallery/Localizable.xcstrings`
- `ImageGallery/Presentation/ViewModels/Content/ContentViewModel.swift`
- `ImageGallery/Presentation/ViewModels/Grid/GridViewModel.swift`
- `ImageGallery/Presentation/ViewModels/Import/ImportViewModel.swift`
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainWindowView.swift`
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainContentView.swift`
- `ImageGalleryTests/ContentViewModelInitTests.swift`

尤其是 `ContentViewModelInitTests.swift`：其中包含本轮基线回归测试及更早的功能测试，必须随对应实现分别提交。

## 推荐提交顺序

1. C1：资料库基础、可靠性服务与窗口级状态架构，并运行完整单元测试。
2. C2：原生界面、设置页与其编译闭包内的工作流；运行 UI 回归和视觉证据验收。
3. C3：仅在 C1、C2 均通过后，归档审计文档、截图、性能证据和自动化记录。

每个提交前后均执行：`git diff --check`、静态分析、相关定向测试与发布门禁。若一项失败，停止后续暂存。

## 现阶段结论

安全快照已完成，归档边界已建立。下一步从 C1 开始逐 hunk 建立第一个可验证提交；在此之前，不做全量暂存，也不删除任何快照或原有暂存记录。

## 执行记录

### C1 — 资料库基础与窗口级状态架构

执行时确认数据模型、导入元数据、资料库恢复、Grid 缓存与窗口级依赖注入形成一个不可拆分的编译闭包。因此 C1 同时收口了这些必要架构依赖；设置页视觉、图库/大图视觉细节、待整理工作流和审计证据仍保留在后续批次。

验收：隔离工作树的 `ImageGalleryTests` 为 922 通过、0 失败、1 跳过；静态分析与 8 项发布门禁通过。

### C2 — 原生界面与工作流

由于 `PhotosMainContentView` 直接组合了待整理、活跃筛选、导入会话和重复图审查组件，本批次将这些用户可见工作流与图库、大图、工具栏、侧边栏、设置页、设计令牌和本地化一并收口；这样能保持完整的编译与交互闭包。资料库底层服务与窗口级状态仍已在 C1 中完成。

验收：隔离工作树的 `ImageGalleryTests` 为 955 通过、0 失败、1 跳过；大图返回、设置窗口连续切换、隐藏侧边栏进入并返回大图的 UI 回归各 1 项通过；静态分析与 8 项发布门禁通过。

### C3 — 质量证据与执行资料

本批次仅归档主计划、设计 QA、各阶段审计报告、视觉/性能证据和 Phase 7 录制脚本。它不修改运行时代码、SwiftData schema 或用户可见行为。

验收：全部 Markdown、JSON 和截图证据保持原始内容与相对引用；`git diff --check`、录制脚本语法检查、静态分析与 8 项发布门禁通过。
