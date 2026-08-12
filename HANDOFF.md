# ImageGallery 新会话交接

> 更新日期：2026-08-13
> 适用位置：`/Users/iridescent/Desktop/软件设计/ImageGallery/ImageGallery`
> 分支：`codex/worktree-consolidated-2026-07-20`
> 基线提交：`888205f8 Archive Phase 13 audits and visual evidence`
> 交接原则：以当前分支提交序列为权威基线；不要回退到 2026-08-01 的旧 HEAD。

## 1. 新会话先读这里

建议按以下顺序读取，足以恢复当前上下文：

1. 本文件：工作区安全边界、最近结果和接手步骤。
2. [`docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md`](docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md)：任务状态的唯一事实源。
3. [`docs/design/PROJECT-DESIGN-BOOK-2026-08-01.md`](docs/design/PROJECT-DESIGN-BOOK-2026-08-01.md)：稳定的产品和设计决策。
4. [`ARCHITECTURE.md`](ARCHITECTURE.md)：当前生产路径、状态边界和文件安全规则。
5. 只有需要追查具体历史时，再进入 `docs/audit/` 和 `docs/audit/evidence/`。

不要从聊天历史或旧路线图推断当前任务。`docs/ROADMAP.md` 只是入口，主计划才是状态事实源。

## 2. 当前产品状态

- Phase 0–10 已完成。
- Phase 12 的待整理、导入收件箱、可视化筛选和批量信息面板已完成。
- Phase 13 的 NP-1210–NP-1216 已全部完成，覆盖状态连续性、视觉布局、动画、反馈、辅助功能、大图库性能和最终验收。
- NP-1204 照片比较、NP-1205 回顾与发现、NP-1207 地图与位置、NP-1208 本地智能搜索、NP-1209 非破坏性编辑按用户决定继续暂停，不应自动恢复。
- 当前唯一任务是 **NP-805 正式签名、公证与发布候选**，状态 **Blocked**；缺少 Developer ID 和 Apple 公证凭据。
- 没有凭据时，可以继续做用户明确提出的现有功能细节修复，但不要把 NP-805 假写为 Done，也不要自行领取暂停的新能力。

## 3. 最近完成的工作

### 3.1 NP-1216 Phase 13 最终验收

完整记录：[`docs/audit/NP-1216-PHASE13-FINAL-ACCEPTANCE-2026-08-13.md`](docs/audit/NP-1216-PHASE13-FINAL-ACCEPTANCE-2026-08-13.md)

关闭时的基线：

- Debug / Release 构建通过。
- 完整 `ImageGalleryTests`：993 passed、1 skipped、0 failed；展开参数化执行为 1007 passed、1 skipped。
- 完整 `ImageGalleryUITests`：53 passed、0 skipped、0 failed。
- 50k 三样本性能预算通过；Grid 快照最大 5.712ms / 8ms，Grid 映射最大 53.862ms / 80ms。
- 静态、日志隐私、文档状态、本地化和 i18n 检查通过。
- 11 项本地发布门禁通过。
- 视觉证据：[`docs/audit/evidence/NP-1216-PHASE13-FINAL-2026-08-13/`](docs/audit/evidence/NP-1216-PHASE13-FINAL-2026-08-13/)

限制：本轮没有真实 VoiceOver 逐字人工核听；50k 固定 fixture 是回归预算，不是所有硬件和外部卷的容量承诺；正式分发仍需在最终候选提交上重跑签名、公证、staple 和 Gatekeeper 隔离启动。

### 3.2 NP-1216 后续：待整理与重复图提示统一

用户要求“整理未归档照片”和“重复照片”两块提示统一，包括占用高度。已完成：

- 新增共享 [`ContextWorkspaceHeader`](ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/ContextWorkspaceHeader.swift)。
- 两页统一为 52pt 布局合同、`.headline` 标题、`.caption` 摘要、16pt 横向内边距、小号强调按钮、`.bar` 背景和单一底部分隔线。
- 待整理保留进度条；重复图保留清理动作。业务、文案含义和数据行为没有改变。
- 删除重复图页面原先的第二条 Divider，空状态不再出现双分隔线。
- 新增 `ContextWorkspaceHeaderTests`，并在 `DuplicateReviewUITest` 中验证两页真实 AX frame 等高。
- 增量验证：Debug build、定向单元测试、真实 UI 等高测试、`git diff --check`、静态检查和 11 项发布门禁通过。
- XCUITest 在 Retina 环境用设备坐标报告 52pt 为 104，因此 UI 只验证两页等高；绝对 52pt 由单元合同验证。
- 证据：[`docs/audit/evidence/NP-1217-CONTEXT-HEADER-2026-08-13/`](docs/audit/evidence/NP-1217-CONTEXT-HEADER-2026-08-13/)

注意：这次小范围修改后没有再次重跑完整 53 项 UI；不要把增量门禁误写成完整全量验收。

## 4. Git 收口与工作区安全状态

此前累计的约 146 个已修改文件与 26 个未跟踪路径已按边界收口为三个本地提交：

1. `4c38e549 Consolidate library architecture and native workflows`：产品架构、原生体验与对应单元/UI 测试。
2. `89dec876 Harden release and performance quality gates`：性能预算、静态检查、发布工作流与供应链门禁。
3. `888205f8 Archive Phase 13 audits and visual evidence`：主计划、设计总册、软件工程审计、设置键清单与视觉/测试证据。

交接文档将在紧随其后的独立提交中归档。完成后正常工作区应为空；若新会话看到改动，应把它们视为交接后的新工作，不要假定是上述累计基线的残留。

- 未经用户明确要求，不要执行 `git reset`、`git checkout --`、`git clean`、大范围还原或覆盖式生成工程文件。
- `.gitignore` 已加入 `__pycache__/` 与 `*.py[cod]`，Python 缓存不会进入提交。
- 不要触碰默认图库、SwiftData store、`Photos/`、`PendingDeletion/`、recovery journal 或用户备份来“修好测试”。
- UI 测试必须继续使用隔离的 storage root、SwiftData store 和 UserDefaults suite。
- 安全分支 `codex/worktree-safety-2026-08-01` 与 `stash@{0}` 仍保留；不要在没有核对差异的情况下应用、删除或合并它们。
- 这些提交尚未推送远端。

## 5. 当前架构摘要

- SwiftUI 负责 Scene、组合和主要视图；AppKit 只用于原生网格、窗口、responder chain、Finder/分享等桌面边界。
- `ContentViewModel` 是窗口级业务门面，组合 `GridViewModel`、`ImportViewModel`、设置和窗口级 navigation/lifecycle/feedback/availability 状态。
- `MainWindowMode` 统一选择 Library、Viewer、Recycle Bin 的内容、标题和工具栏。
- 原生网格已拆为 collection view、item、layout、context menu 和 support 文件；不要重新塞回单个巨型 bridge。
- SwiftData V1–V4 是已发布历史；新增持久字段必须从独立 V5 schema 和相邻迁移阶段开始。
- 原片进入应用托管存储；重命名、导入、永久删除和恢复继续保留 journal、staging、校验和补偿事务。
- 设置页图库维护由窗口级协调器承接；视图不应重新拥有面板、备份 Task、恢复调度和退出流程。
- 新 UI 文案进入 `Copy` / `Term` 与 `Localizable.xcstrings`，不要在 View 中加入生产裸字符串。

详细边界以 [`ARCHITECTURE.md`](ARCHITECTURE.md) 为准；全面审计及历史问题见 [`docs/audit/PROJECT-SOFTWARE-ENGINEERING-AUDIT-2026-08-01.md`](docs/audit/PROJECT-SOFTWARE-ENGINEERING-AUDIT-2026-08-01.md)。该审计中的 P0/P1 多数已在后续工作区中修复，不能只读旧报告就判定问题仍存在，必须核对当前实现和主计划。

## 6. 验证命令

先运行与改动范围相称的定向测试；准备关闭任务时再运行完整矩阵。

```bash
# 差异与静态门禁
git diff --check
python3 scripts/run-static-analysis.py
ruby scripts/release-gate.rb --skip-tests

# Debug / Release
xcodebuild build -quiet \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -configuration Debug \
  -destination 'platform=macOS'

xcodebuild build -quiet \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -configuration Release \
  -destination 'platform=macOS'

# 完整单元 / UI
xcodebuild test -quiet \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -only-testing:ImageGalleryTests

xcodebuild test -quiet \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -only-testing:ImageGalleryUITests
```

Xcode 可能输出 `DebuggerLLDB.DebuggerVersionStore.StoreError` / `no debugger version`。若测试最终通过，这是本机 Xcode 环境警告；不要仅凭该行判定产品失败。

## 7. 新会话接手步骤

1. 读取本文件和主计划第 1 节，确认 NP-805 仍为唯一当前任务且为 Blocked。
2. 执行只读 `git status --short`；正常基线应为空。若出现改动，先确认它们是否为交接后的新工作，不要直接清理。
3. 根据用户的新请求定位最小文件集合，先阅读相邻现有组件和测试。
4. 如果请求涉及 UI，使用当前构建的签名 Debug App 做修改前/后的真实界面检查；不要只凭 SwiftUI 代码判断视觉结果。
5. 只运行与修改风险相称的定向门禁；声称完整基线时必须确实重跑完整套件。
6. 任务关闭时同步主计划、设计总册（仅稳定结论）、测试结果和必要证据，不建立第二份任务队列。

## 8. 可直接粘贴给新会话的开场提示

```text
请先阅读仓库根目录 HANDOFF.md，并以 codex/worktree-consolidated-2026-07-20 的当前提交序列为权威基线。不要 reset、checkout、clean、应用旧安全 stash 或改写用户数据。任务状态以 docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md 为唯一事实源；Phase 13 已完成，NP-805 因 Developer ID / Apple 公证凭据而 Blocked，NP-1204–NP-1205、NP-1207–NP-1209 继续暂停。先只读核对 git status 和与本次请求相关的文件，再按最小范围推进。
```
