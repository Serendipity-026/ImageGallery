# 评审与打磨方案索引

> 本目录是过程材料：记录某个时间点的判断、方案与落地状态，不保证与当前实现逐行同步。  
> 需要确认「现在是什么样」时，以当前代码、`docs/README.md` 和最新验收证据为准。

## 现行结论入口

- [2027-01-01 基础质量审查](2027-01-01-foundation-quality-review.md)：R-01～R-13 结构性债、运行时验证与工程基础复核，附截至 2027-01-02 的落地状态。
- [2026-12-31 基础工程质量审查](2026-12-31-foundation-quality-audit.md)：仓库结构、模块职责、一致性与门禁的首轮只读审查；治理后记已压缩为时间线。
- [12 月 26 日本地文件产品审视](ImageGallery-product-scope-2026-12-26.md)：查看、整理与管理的当前范围边界，附混合多选、跨格式文案和设置实窗。
- [工程治理记录](ENGINEERING-GOVERNANCE-2026-12-13.md)：目录、分层与治理基线。
- [Phase 18 验收记录](PHASE18-2026-12-13.md)：现行设计语言验收与 [54 组窗口对照](../evidence/phase18/README.md)。

其余记录按下文日期保留，只用于追溯当时判断；当前门禁与任务状态分别见 [工程健康](../quality/engineering-health.md)和[主计划](../plans/master-plan.md)。

## 2026-12 工作区审查（历史记录）

- [Phase 17 验收记录](PHASE17-2026-12-13.md)覆盖播放异常、混合媒体导航、焦点与拆分回归。
- [Phase 16 验收记录](PHASE16-2026-12-12.md)列出历史 UI 逐例复验、隔离检查与完整矩阵。
- [Phase 15 验收记录](PHASE15-2026-12-12.md)记录恢复、网页导入和文件故障回归。
- [12 月 12 日工作区审查与验收](2026-12-12-worktree-review.md)覆盖恢复事务、混合导入、播放器和当前失败项。
- [12 月 10 日设计一致性审查](2026-12-10-design-consistency-audit.md)记录当时的视觉抽查与设计差距。
- [12 月 8 日测试验收与修复计划](2026-12-08-test-acceptance-and-remediation-plan.md)记录干净提交上的测试情况，包含上次完整 UI 运行结果。

## 2026-12 界面打磨

| 报告 | 范围 | 状态 |
|---|---|---|
| [ImageGallery-p0-accessibility-audit-2026-12-02.md](ImageGallery-p0-accessibility-audit-2026-12-02.md) | 主窗口、设置、查看器、内嵌面板、浏览器扩展 popup；P0 对比度 / 键盘 / 命中区 | 已实施；P0-6 侧栏焦点环按用户要求取消，属已知取舍；证据见 `docs/evidence/p0-audit-2026-12-02/` |
| [ImageGallery-settings-polish-plan-2026-12-02.md](ImageGallery-settings-polish-plan-2026-12-02.md) | 设置页四栏；审美、层级、间距、控件对齐 | P0 / P1 / P2 已落地；证据见 `docs/evidence/p0-settings-2026-12-02/`、`p1-settings-2026-12-02/`、`p2-settings-2026-12-03/` |
| [ImageGallery-mainwindow-polish-plan-2026-12-03.md](ImageGallery-mainwindow-polish-plan-2026-12-03.md) | 主窗口网格 / 列表 / 筛选 / 空状态 / 工具栏 + Chrome popup | P1 5 项完成；P1-3 元数据按需显隐按用户要求回退；P2 3 项完成；证据见 `docs/evidence/p1-popup-2026-12-03/`、`p1a-empty-state-2026-12-03/` |

## 历史审查与专项

| 报告 | 范围 | 状态 |
|---|---|---|
| [ImageGallery-comprehensive-audit-2026-11-17.md](ImageGallery-comprehensive-audit-2026-11-17.md) | 功能逻辑、缺失功能、交互、UI 一致性、安全 | 只读审查，历史基线；不代表当前实现 |
| [ImageGallery-functional-quality-analysis-2026-11-18.md](ImageGallery-functional-quality-analysis-2026-11-18.md) | 功能完整性、代码结构、错误处理、性能、安全、UX | 只读审查，历史基线；不代表当前实现 |
| [ImageGallery-raw-slideshow-retry-changes-2026-11-18.md](ImageGallery-raw-slideshow-retry-changes-2026-11-18.md) | RAW 导入、幻灯片间隔、retry 修复 | 改动记录，不是审查报告 |
| [ImageGallery-native-experience-v1](ImageGallery-native-experience-v1/00-README.md) | macOS 原生体验与 Apple Photos 对标专项 V1.0 | S0/S1 完成，性能实测待补；代码基线 `fd441fe2` |

## 使用约定

- 新报告文件名使用 `YYYY-MM-DD-<主题>.md`（如 `2026-12-12-worktree-review.md`）；既有 `ImageGallery-<主题>-<日期>.md`、`PHASE*` 等旧名保留以免断链，不再沿用。
- 报告开头写清：范围、方式、代码基线、状态（只读 / 已实施 / 部分回退）。
- 方案落地后，在报告内追加「落地记录」；不要只改标题，让后来者无法判断哪些结论已经过时。
- 截图、命令输出等证据放 `docs/evidence/`，报告只链接目录或关键文件。
- [工程健康与本轮审查](../quality/engineering-health.md) · [报告模板](../templates/README.md)

- 本索引只做导航，不复制任务队列；当前任务状态仍以 `docs/plans/master-plan.md` 为准。
