# ImageGallery Roadmap

> 更新日期：2026-09-12

## 任务事实源

当前可执行的路线、任务状态、验收标准和后续顺序只在：

[`docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md`](audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md)

开始工作时只读取该文件：

1. 第 1 节：唯一当前任务和后续队列。
2. 第 2 节：对应阶段表中的状态与交付物。

本文不维护第二份任务表，避免历史版本、审计项和当前 NP 队列互相冲突。

## 当前阶段

项目已完成 Phase 13，当前进入 Phase 14“桌面体验与质量收口”。当前任务、下一任务和队列不在本文复制；请直接读取主计划第 1–2 节。Phase 14 的详细范围和验收合同见 [`DESKTOP-UX-QUALITY-UPGRADE-PLAN-2026-09-12.md`](audit/DESKTOP-UX-QUALITY-UPGRADE-PLAN-2026-09-12.md)。正式发布任务 NP-805 仍等待 Developer ID 与 Apple 公证凭据。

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
