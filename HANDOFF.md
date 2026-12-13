# ImageGallery 开发交接

2026-12-13 · 从含 .git 和 ImageGallery.xcodeproj 的目录开始。在外层工作区先执行 `cd ImageGallery`。应用源码为仓库内的 ImageGallery/。

## 继续工作

1. 读取[主计划 §1–2](docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md)。只按当前任务和验收证据继续，工程治理已完成七批验收。
2. [工程治理记录](docs/reviews/ENGINEERING-GOVERNANCE-2026-12-13.md)包含迁移和恢复边界。旧路径从[目录地图](docs/architecture/directory-structure.md)查找。运行[工具索引](scripts/README.md)及[测试指南](TESTING.md)中的对应检查。
3. 下一步从 [NP-1906 第 1 批](docs/design/PHASE19-POLISH-2026-12-13.md)的 01 主图库继续。已有[三组试验和定向验证](docs/evidence/phase19/README.md)作为基线。按[设计系统 2.0](docs/design/DESIGN-SYSTEM-2-2026-12-13.md)交付六组明暗目标样稿和组件展示页。保留暖灰、暖棕、深墨、用户偏好及常驻评分和色标。

## 必须保留的边界

- 用户有未提交工作。按明确路径审核新增、移动、删除和资源，不能仅提交已跟踪文件。不要整体清理、重置或覆盖工作区。治理前本地快照包含未提交资料，不可发布。
- [架构边界](ARCHITECTURE.md)保护 SwiftData、文件事务、恢复和原片。测试使用隔离图库。扩展共享资源以 Safari Resources 为源，按脚本同步到 Chrome。
- NP-805 仍需 Developer ID 和公证凭据。Time Machine 属性需签名版人工复验。NP-1408 已取消，NP-1204、1205、1207–1209 和文档共享转场画面替换继续暂缓。胶片带维持停用。
- 产品决策读[设计总册](docs/design/PROJECT-DESIGN-BOOK-2026-08-01.md)。此前审查与旧执行记录读[历史交接](docs/archive/2026/12/handoff-before-governance.md)。旧快照中的任务、命令与分支状态只作历史参考。
