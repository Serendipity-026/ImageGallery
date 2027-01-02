# ImageGallery 开发交接

2027-01-02 · 仓库位于 `ImageGallery/`，远端 `https://github.com/Serendipity-026/ImageGallery`，默认分支 `master`。本文件只做入口指针，不维护提交号或任务队列；需要当前状态时按下面的入口实时查询。

## 先读什么

1. [工程健康与基线](docs/quality/engineering-health.md)：注释基线、复杂度预算、覆盖率下限等长期指标。
2. [运行时验证记录](docs/quality/runtime-verification-log.md)：CI `Build and Test` / `Static Analysis` 结果、失败与修复、UI 套件在托管 runner 上的结论。
3. [测试指南](TESTING.md) 与 [工具索引](scripts/README.md)：本地与 CI 的门禁命令、测试计划、增量格式门禁、复杂度/体量预算。
4. [评审索引](docs/reviews/README.md)：含 [2026-12-31 基础工程质量审查](docs/reviews/2026-12-31-foundation-quality-audit.md) 与 [2027-01-01 基础质量审查](docs/reviews/2027-01-01-foundation-quality-review.md) 及其落地状态。
5. 产品方向读[设计总册](docs/design/product-design.md)与[主计划](docs/plans/master-plan.md)；发布前检查读 [v1.0 发布清单](docs/v1.0-release-checklist.md)。旧任务流水与冻结结论只在 [历史交接](docs/archive/2026/12/handoff-before-governance.md) 与 `docs/evidence/`，不作为当前实现依据。

## 当前事实（以实时查询为准）

- `master` 是唯一远端分支且为默认分支；push 触发的 `test` workflow 运行 `Static Analysis`、`Build and Test`（增量格式门禁 + build + zh-Hans/en 两配置 `ImageGalleryTests` + 覆盖率下限）、`Bug Pattern Scan`、`Browser Extension Tests`。
- 本机 Xcode 27.3 与 CI Xcode 26.6 有工具链差异（详见[运行时验证记录](docs/quality/runtime-verification-log.md)）；本机 `test-without-building` 会话无法稳定启动，完整单元测试以 CI 结果为准。
- 托管 runner 无法运行完整 UI 套件（无交互桌面，超时且全部为 snapshot 超时）；`ui_tests=true` 仅作诊断入口。UI 冒烟需在你自己登录的 Terminal.app 会话执行 `scripts/run-ui-smoke.sh`（agent shell 中 runner 会 `signal abrt`）。2027-01-02 已在 macOS 27.3.1 / Xcode 27.3 的 Terminal.app 对 `c608d1e2` 完整跑通（两配置各 8 用例，16 test runs 0 failed；脚本在 bash 3.2 下的变量解析缺陷已修复）；新候选发布前仍需重跑，细节见运行时验证记录。
- `docs/evidence/` 存量为冻结证据（`check-tracked-asset-budget.py` 当前 640 个 ≥256KB 资产 / 357.8 MB，预算 420 MB），新增大二进制先压缩或外置。
- 发布侧唯一外部阻塞是 Developer ID 证书与公证凭据（NP-805）；Release 配置下的沙盒、书签与 Time Machine 属性仍需签名版人工复验。

## 必须保留的边界

- 每轮先核对工作树。按明确路径审核新增、移动、删除和资源，不能仅提交已跟踪文件。不要整体清理、重置或覆盖工作区。
- [架构边界](ARCHITECTURE.md)保护 SwiftData、文件事务、恢复和原片。测试使用隔离图库。扩展共享资源以 Safari Resources 为源，按脚本同步到 Chrome。
- 历史快照中的任务、命令与分支状态只作历史参考；当前门禁与任务状态以现行文档、CI 与 `git log` 为准。
