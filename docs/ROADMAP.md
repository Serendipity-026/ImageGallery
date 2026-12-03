# ImageGallery Roadmap

> 更新日期：2026-12-03

## 任务事实源

当前可执行的路线、任务状态、验收标准和后续顺序只在：

[`docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md`](audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md)

开始工作时只读取该文件：

1. 第 1 节：唯一当前任务和后续队列。
2. 第 2 节：对应阶段表中的状态与交付物。

本文不维护第二份任务表，避免历史版本、审计项和当前 NP 队列互相冲突。

## 当前阶段

Phase 0–14 均已关闭（Phase 14 的 NP-1408 由用户取消）。当前唯一未完成任务是 NP-805 正式签名 / 公证 / 发布，阻塞于 Developer ID 与公证凭据。当前任务、下一任务和队列不在本文复制；请直接读取主计划第 1–2 节（[`PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md`](audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md)）。

## 2026-12 已完成的界面打磨

这轮工作由用户直接提出，不改变 NP 队列，也不把 NP-805 写成完成：

- 主窗口网格 / 列表 / 筛选 / 空状态 / 工具栏：P1 5 项、P2 3 项完成；P1-3「评分 / 色标按需显隐」按用户要求回退，恢复常驻点阵。
- 设置页：P0 / P1 / P2 三档完成；分组标题、行对齐、帮助链接已收口。
- Chrome / Safari popup：暖棕品牌、单一主按钮、深色模式；深色主按钮对比度 5.77:1。
- 证据与报告索引：[docs/reviews/README.md](reviews/README.md)、[docs/evidence/README.md](evidence/README.md)。

## 下一阶段产品计划

用户于 2026-11-24 要求制定的[下一阶段优化计划](design/NEXT-STAGE-PRODUCT-OPTIMIZATION-PLAN-2026-11-24.md)已建立，状态为 Pending。按 B → C → A → D 依次覆盖 Safari/Chrome 收集、基础检索、可靠性与性能基线、整理与导出效率；E–F 为后续候选。本文新增入口不改变历史 NP 状态，也不表示已经开始阶段验收。

## 暂不纳入当前增强阶段的候选

以下仍只是产品方向，尚未取得任务编号，不得跳过主计划当前队列直接实施：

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
