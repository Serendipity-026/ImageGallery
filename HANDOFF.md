# ImageGallery 开发交接

2026-12-17 · 从含 .git 和 ImageGallery.xcodeproj 的目录开始。在外层工作区先执行 `cd ImageGallery`。应用源码为仓库内的 ImageGallery/。

## 继续工作

1. 读取[主计划 §1–2](docs/plans/master-plan.md)。[Phase 18.6 十批 40 项](docs/quality/engineering-health.md)已验收，Phase 19 改造前后的[轻量复核](docs/quality/engineering-health.md)记录了恢复点 646c79ca 与增量检查。
2. [工程治理记录](docs/reviews/ENGINEERING-GOVERNANCE-2026-12-13.md)包含迁移和恢复边界。旧路径从[目录地图](docs/architecture/directory-structure.md)查找。运行[工具索引](scripts/README.md)及[测试指南](TESTING.md)中的对应检查。
3. 按 [NP-1906 内的 Design System 2.1 清单](docs/plans/master-plan.md#ds21)取首个未完成子项。先读[设计规范](docs/design/design-system.md)并核对正式窗口。40 项验收后恢复 06 列表与批量整理。

**2.0 基线**　输入与编辑、弹层与反馈已接入共享组件，交互与动效已接入首轮参数，[组件迁移清单](docs/evidence/phase19/component-migration/README.md)已归档，[设计系统全局视觉验收](docs/evidence/phase19/visual-acceptance/README.md)已完成定向复测。[组件展示页](docs/evidence/phase19/design-gallery/README.md)已可独立运行。[05 设置](docs/evidence/phase19/05/README.md)已接入四页正式源码，含图库恢复区和独立窗口验收记录。[04 沉浸查看](docs/evidence/phase19/04/README.md)已归档背景、缩放与返回对照。[03 图库与筛选](docs/evidence/phase19/03/README.md)已归档宽窄明暗对照。[02 图库与详情](docs/evidence/phase19/02/README.md)已记录真实窗口回归与候选排版。已有[三组试验和定向验证](docs/evidence/phase19/README.md)作为基线。按[设计系统 2.0](docs/design/design-system.md)交付六组明暗目标样稿和组件展示页。保留暖灰、暖棕、深墨、用户偏好及常驻评分和色标。

Phase 19 优先。原 Phase 18.7 提案的 48 项检查已分配到 [Phase 20–22](docs/plans/functional-health.md)，不单设插入阶段。

## 必须保留的边界

- 每轮先核对工作树。按明确路径审核新增、移动、删除和资源，不能仅提交已跟踪文件。不要整体清理、重置或覆盖工作区。治理前本地快照包含未提交资料，不可发布。
- [架构边界](ARCHITECTURE.md)保护 SwiftData、文件事务、恢复和原片。测试使用隔离图库。扩展共享资源以 Safari Resources 为源，按脚本同步到 Chrome。
- NP-805 仍需 Developer ID 和公证凭据。Time Machine 属性需签名版人工复验。NP-1408 已取消，NP-1204、1205、1207–1209 和文档共享转场画面替换继续暂缓。胶片带维持停用。
- 产品决策读[设计总册](docs/design/product-design.md)。此前审查与旧执行记录读[历史交接](docs/archive/2026/12/handoff-before-governance.md)。旧快照中的任务、命令与分支状态只作历史参考。
