# ImageGallery Roadmap

> 更新日期：2026-12-20

## 任务事实源

当前可执行的路线、任务状态、验收标准和后续顺序只在：

[`docs/plans/master-plan.md`](plans/master-plan.md)

开始工作时只读取该文件：

1. 第 1 节：发布状态、当前产品工作与暂缓事项。
2. 第 2 节：对应阶段表中的状态与交付物。

本文不维护第二份任务表，避免历史版本、审计项和当前 NP 队列互相冲突。

## 当前阶段

恢复 Phase 19，优先完成全局设计精修。[AI 专项](plans/master-plan.md#ai)已完成 AI-02，暂停于 AI-03 之前。

[工程治理](reviews/ENGINEERING-GOVERNANCE-2026-12-13.md)已完成七批验收。[Phase 18.6 工程健康度与长期可维护性](quality/engineering-health.md)十批 40 项已验收，Phase 19 第 1 批纳入 [Design System 2.1｜视觉精修与体验深化](plans/master-plan.md#ds21)，完成后接续 06 列表与批量整理。以[主计划](plans/master-plan.md)判断当前执行项。

原 Phase 18.7 提案并入[Phase 20–22 功能健康度矩阵](plans/functional-health.md)。恢复后先完成 Phase 19，再依次进行功能与流程治理、性能验证、候选版复验。

Phase 0–14 均已关闭（Phase 14 的 NP-1408 由用户取消）。NP-805 正式签名 / 公证 / 发布仍阻塞于 Developer ID 与公证凭据。查看器已实现基础音视频播放，[Phase 15](reviews/PHASE15-2026-12-12.md)定向验收完成，[Phase 16](reviews/PHASE16-2026-12-12.md)已恢复测试基线，[Phase 17](reviews/PHASE17-2026-12-13.md)完成播放与混合导航回归，[Phase 18](reviews/PHASE18-2026-12-13.md)完成全局设计语言统一，[Phase 19](design/PHASE19-POLISH-2026-12-13.md)按 12 项任务、十批交付推进视觉与交互精修，从[六组明暗样稿与组件展示页](design/design-system.md)开始深化。文档共享转场的画面替换暂缓。产品工作和历史 NP 任务状态见[主计划第 1 节](plans/master-plan.md)。

## 2026-12 已完成的界面打磨

这轮工作由用户直接提出，不改变 NP 队列，也不把 NP-805 写成完成：

- 主窗口网格 / 列表 / 筛选 / 空状态 / 工具栏：P1 5 项、P2 3 项完成；P1-3「评分 / 色标按需显隐」按用户要求回退，恢复常驻点阵。
- 设置页：P0 / P1 / P2 三档完成；分组标题、行对齐、帮助链接已收口。
- Chrome / Safari popup：暖棕品牌、单一主按钮、深色模式；深色主按钮对比度 5.77:1。
- 证据与报告索引：[docs/reviews/README.md](reviews/README.md)、[docs/evidence/README.md](evidence/README.md)。

## Phase 15–22 产品成熟度提升

[专项设计方案](design/PRODUCT-MATURITY-PLAN-2026-12-12.md)将后续工作分为三轮。第一轮处理数据可靠性与测试基线，第二轮完善查看器、视觉、交互和核心流程，第三轮验证性能、架构与交付。任务状态见[主计划 §2](plans/master-plan.md)。

## 既有计划与专项的关系

用户于 2026-11-24 要求制定的[下一阶段优化计划](design/NEXT-STAGE-PRODUCT-OPTIMIZATION-PLAN-2026-11-24.md)保留为候选参考。原顺序 B → C → A → D 覆盖 Safari/Chrome 收集、基础检索、可靠性与性能基线、整理与导出效率；E–F 为后续候选。本文新增入口不改变历史 NP 状态，也不表示已经开始阶段验收。

2026-12-11 用户指定[查看器内音视频播放](design/VIEWER-MEDIA-PLAYBACK-PLAN-2026-12-11.md)作为接下来的产品方向；12 月 13 日完成播放与键盘导航验收，样本及限制见 Phase 17 记录。旧计划继续保留为候选，实际顺序遵循主计划及用户后续决定。

## 暂不纳入当前增强阶段的候选

以下方向继续暂缓，已有历史编号的任务保留原状态：

- 多窗口或独立照片窗口。
- 更多语言。
- 更新机制，需先完成第三方依赖与安全评审。
- 非破坏性裁剪、曝光/色彩调整与恢复原片。
- 人物识别、地点地图、云同步和多人共享。

如需启动其中任何一项，先在主计划中定义范围、优先级、数据安全边界和验收矩阵。

## 历史证据

- 版本历史：[`CHANGELOG.md`](../CHANGELOG.md)
- 已关闭审计：`docs/audit/`
- 历史设计方案：`docs/design/`
- 当前架构：[`ARCHITECTURE.md`](../ARCHITECTURE.md)
- 当前测试入口：[`TESTING.md`](../TESTING.md)
