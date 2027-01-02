---
id: REVIEW-FOUNDATION-2026-12-31
title: ImageGallery 基础工程质量审查报告
type: review
status: accepted
version: 1.0
created: 2026-12-31
updated: 2027-01-02
scope: 仓库结构、模块职责、代码一致性与工程基础门禁
---

# ImageGallery 基础工程质量审查报告

> 迁移说明（2027-01-02）：本文是 2026-12-31 只读审查报告的入库版本；正文保留当时的发现与数字，文末「治理后记」只做时间线摘要，逐轮细节见 git 历史与 [runtime-verification-log](../quality/runtime-verification-log.md)、[engineering-health](../quality/engineering-health.md)。当前门禁与状态以现行文档为准。

- 审查日期：2026-12-31
- 审查对象：仓库根目录 `ImageGallery/`（当时 HEAD `7b021693`，分支 `codex/worktree-consolidated-2026-07-20`）
- 审查范围：目录与文件结构、模块职责、命名与组织、依赖与配置、可读性与一致性、可维护性、重复代码、潜在缺陷、测试与构建配置
- 审查方式：只读静态审查 + 运行项目自带门禁脚本（未修改任何代码、配置或数据）
- 未执行项：未在本机跑 `xcodebuild build/test`（项目记录显示本机 runner 会超时，需普通终端另行验证），因此**编译与测试结论以脚本实测与仓库事实为准，不代表源码无法编译**；未逐张审阅 evidence 截图

---

## 一、总体判断

**一句话结论**：项目的基础工程能力在同类个人项目中属于明显偏上——分层目录、单一事实来源的契约测试、发布门禁、严格并发和 1,400+ 单元测试都已建立；但**当前工作树处于"门禁红灯 + 246 个未提交路径"的半成品状态**，且仓库体量与文档口径已出现明显漂移。**按现状不可直接交付或多人协作**，需先完成 P0 项，才能把已有的工程能力兑现为可复用的质量保障。

| 维度 | 评级 | 结论 |
|---|---|---|
| 目录与文件结构 | B+ | 9 个顶层目录职责清晰，`+` 扩展约定统一；但工作区双层嵌套、403 MB 证据文件入 Git、超长文件 15 个 |
| 模块职责划分 | B | 目标边界有明文；但分层例外表已固化 8+ 个反向方向，当前 WIP 还新增 `Presentation → Features: DiskFolders` |
| 命名与组织 | B+ | 类型/文件命名规范、语义化 token、目录即 Xcode 分组；扣分在 34% 扩展碎片、注释语言混用、无自动格式化 |
| 依赖与配置管理 | B | 零第三方运行时依赖、Action 全部 SHA 固定、发布门禁 11/11；但 Schema/工具链文档口径冲突、无 Git LFS、Debug/Release 沙盒行为不同 |
| 代码可读性 | B | 行宽控制好（>120 字符仅 1.0%）、文件头注释 62%；但巨型类型与 383 行/8 层嵌套函数拉低下限 |
| 一致性与可维护性 | B- | 文档/契约/实现三处漂移（Schema V7/V8、项目规模、Xcode 版本）；巨型类型与重复窗口数量偏高 |
| 重复代码 | B- | 77 个重复窗口集中在 11 对文件；设计系统双调色板与 AppleScript 命令族最典型 |
| 潜在缺陷 | B | 无 HIGH 级扫描发现；`try!` 4 处、`@unchecked Sendable` 16 处、1 处阻塞式 `Thread.sleep` 待人工确认 |
| 测试配置 | A- | 1,454 个 `@Test` + 299 个 UI 测试方法 + 132 个 Python 契约测试；当前 3 个契约失败，UI 测试无常态 CI |
| 构建配置 | B+ | Release 门禁全过、CI 开启 warnings-as-errors；工程文件单点手改、最低 Xcode 版本口径不一 |

---

## 二、门禁实测结果（2026-12-31，当前工作树）

| 门禁 | 命令 | 结果 |
|---|---|---|
| 契约自测 | `python3 -m unittest discover -s scripts/tests -p 'test_*.py'` | **FAILED (failures=3)** / 132 |
| 静态分析 | `python3 scripts/run-static-analysis.py` | **FAIL**（layer-boundaries、i18n 两项红） |
| 工程健康 | `python3 scripts/engineering-health.py --check` | **FAIL**：`new dependency: Presentation -> Features: DiskFolders` |
| 发布门禁 | `ruby scripts/release-gate.rb` | PASS 11/11 |
| 缺陷扫描 | `python3 bug-scan.py --check` | PASS（HIGH 0 / MED 8，8 条均为误报，见 P2-1） |
| 布局检查 | `python3 scripts/check-project-layout.py` | exit 0，15 个文件进入 "review" 清单（>400 行） |

同一个工作树上 **3 套门禁红**，而 CI 的 `static-analysis` job 会在 push 后原样失败。

---

## 三、问题清单（按严重程度）

### P0-1　工作树门禁未通过，WIP 特性越层且未本地化【阻断】

**证据**
- `python3 -m unittest discover -s scripts/tests -p 'test_*.py'`：132 项中 3 项失败，失败原因全部指向未提交的 `Features/FileBrowser` 与新改策略文件：
  - `test_shared_view_styles_across_scenes_and_features`：FileBrowser 内 **14 处**共享控件/间距/动效本地覆盖
  - `test_production_text_uses_typography_tokens`：2 处绕过 `Typography` 直接使用系统字体
  - `test_overview_pages_contribute_no_subtitle`：`WorkspaceSubtitlePolicy` 已加入 `.diskFolder?` 分支，契约仍断言旧源码文本
- `python3 scripts/run-static-analysis.py`：
  - `[GATE] layer-boundaries` → `new dependency: Presentation -> Features: DiskFolders`（exit=1）
  - `[GATE] i18n` → `DiskAssetViewer.swift`、`DiskBrowser.swift` 等至少 15 处硬编码中文（"返回文件夹"、"重试"、"清除搜索和筛选"…）
- 未跟踪的新 Swift 文件合计 **2,455 行**（`Features/FileBrowser/`、`Core/Cache/AudioThumbnailGenerator.swift`、`ThumbnailFailureCache.swift`、`DocumentFormat.swift`、音视频 Playback Stage 等）

**影响范围**：`ImageGallery/Features/FileBrowser`（新增）、`Presentation` 层、`Scenes` 层策略文件、本地化目录 `Localizable.xcstrings`；CI 的 `static-analysis` 与 `engineering-health` 门禁。

**风险**：架构单向依赖规则被继续破坏；中文硬编码会绕过三语本地化体系；契约测试是该项目防止设计系统回归的主要手段，红灯意味着后续合并失去防线；若以当前状态提交"干净"的假象会掩盖半成品。

**建议**
1. 先不合并、不发布；把 FileBrowser 依赖改为：`Presentation` 定义协议（如 `DiskFolderProviding`），由 `App`/`Scenes` 注入实现，或把共享模型下沉到 `Domain`/`Core`。
2. FileBrowser 文案全部迁入 `Copy` 体系并补三语键（或暂时从 production target 剔除该目录）。
3. 同步更新 `test_overview_pages_contribute_no_subtitle` 的断言，使其检查策略意图而非某一行源码。
4. 验收标准：三套脚本全部 exit 0 且 `bug-scan` HIGH 保持 0。

---

### P0-2　246 个路径未提交，协作与审查基线不成立【阻断】

**证据**
- `git status --porcelain`：**197 个已修改** + **49 个未跟踪**，合计 246 个路径；`git diff --stat` 合计 **+6,918 / −1,790**。
- 135 个 `ImageGallery/` 下的生产 Swift 文件被修改；未跟踪部分包含 2,455 行新 Swift、测试媒体（`artwork-tone.mp3`、`portrait-rotation.mov`、`preview-sun.mp4`、`viewer-recording.mp4`）以及 `docs/evidence/phase19/06/` 下 22 个证据目录。
- 改动主题混杂：磁盘文件夹浏览、音频/视频播放、阅读压力夹具、共享转场、PDF/Markdown 渲染、缩略图缓存、性能记录器。
- 当前分支相对 `master` 领先 **256** 个提交；`origin/master` 与本地 `master` 又有 884/36 的偏差；本地还留有 `codex-wip-checkpoint`、`codex/worktree-safety-2026-07-20` 等快照分支。

**影响范围**：全部模块；一切代码评审、回归定位、bisect、发布与多人协作。

**风险**：整个迭代成果只存在于一个工作树，任何误操作（`checkout -- .`、重装、磁盘故障）都会丢失；无法用 `git log` 区分"设计打磨"与"新功能半成品"；评审者只能看到 6,918 行的混合 diff，等于没有评审。

**建议**
1. 按逻辑边界切成可独立编译、可独立回滚的提交序列，建议至少拆为：① FileBrowser/磁盘文件夹（含测试）② 音频/视频播放 ③ 缩略图缓存与失败缓存 ④ 共享转场/PDF/Markdown 打磨 ⑤ 测试夹具与证据更新。
2. 每个提交单独过一遍门禁；无法回绿的部分不要进入主线。
3. 建立规则：功能分支合并前工作树必须干净；`docs/evidence` 新增批次单独提交，不与应用改动混在一起。
4. 清理已合并的快照分支，明确唯一主线（当前分支名带 `2026-07-20` 日期，实际却是最新开发线，易误判）。

---

### P0-3　工作区布局与版本库卫生：403 MB 证据入 Git、外层散落备份与 3.2 GB 构建产物【阻断→高】

**证据**
- 真正的 Git 仓库在 `.../ImageGallery/ImageGallery`，而外层工作区根目录**不是**仓库：`git status` 在根目录直接 `not a git repository`。外层散落 `.governance-backup-20261213/`（19 项，含 `baseline.bundle` 全仓 bundle）、`default.profraw`、`.DS_Store`；仓库根还有一份 0 字节 `default.profraw`。
- 仓库内 `build/` 目录 **3.2 GB**（已被 `.gitignore` 忽略但未清理；`scripts/clean-build-caches.sh` 默认干跑）。
- 受版本控制的 `docs/evidence` 有 **1,160 个文件 / 347 MB**；全仓受控文件约 **396 MB**、`.git` **423 MB**。仓库共 994 个 PNG、56 张 JPG、10 个 MP4 受控，`.gitattributes` 不存在，LFS 使用量为 0。
- 仓库根有 310 份 `.md`，`docs/` 下 15 个一级子目录（`evidence`、`audit`、`archive`、`plans`、`reviews`、`templates`…）。

**影响范围**：克隆/CI 拉取速度、仓库长期体积、新成员上手成本、备份与派生数据的误删/误提交风险。

**风险**：Git 历史一旦写入大二进制几乎不可逆；外层备份是完整的仓库 bundle + 变更日志，脱离版本控制且与工作树混放，既可能被误删，也可能在打包分享时泄露；`build/` 3.2 GB 会放大磁盘压力（项目自身记录过低磁盘导致 `xcodebuild` 失败）。

**建议**
1. 把仓库目录上移一层（或在外层补一个明确的 README 说明"仓库在 `ImageGallery/`"），避免在错误目录执行 Git 命令。
2. 停止把大截图/录屏继续提交进 `docs/evidence`：改为 Git LFS，或把二进制证据迁出仓库、仅在仓库保留 `README.md` 索引 + 关键结论 + 外部存储链接（历史瘦身需 filter-repo，可另行评估）。
3. 现在就执行 `scripts/clean-build-caches.sh --apply`；`.governance-backup-20261213` 与 profraw 移出工作区（不删除，移到备份盘）。
4. 增加 `.gitattributes`（`*.png/*.jpg/*.mp4/*.webp binary`），在 CI 增加"新增受控文件体积"告警阈值。

---

### P1-1　文档与实现漂移（规模、Schema 版本、Xcode 最低版本）

**证据**
- `ARCHITECTURE.md` 自述"当前规模约 400 个 Swift 文件、48,000 行（2026-11-30 实测）"；实测生产 Swift **534 文件 / 62,440 行**（+34% / +30%）。
- `docs/architecture/MULTIMEDIA-LIBRARY-PLAN.md:15` 写"代码当前为 V7"；实际 `ImageGallery/Data/Persistence/ImageGallerySchema.swift` 为 **V8**，`ARCHITECTURE.md:163` 已写 V8，`CONTRIBUTING.md:213` 也写 V1–V7 已删除。同一事实三份文档三个说法。
- 工具链：`README.md:38` "需要 Xcode 16.4 或更高"；`.github/workflows/test.yml` 注释与 job 却写 "objectVersion 77 needs Xcode 26+"，runner 固定 `macos-26-intel`，工程 `LastUpgradeCheck = 2660`。
- 工程实际：`objectVersion = 77`、`SWIFT_VERSION = 5.9`、`MACOSX_DEPLOYMENT_TARGET = 15.5`。

**影响范围**：新人环境准备、源码构建文档、CI 维护者、文档可信度。

**风险**：新人按 README 装 Xcode 16.4 可能打不开工程；按 `MULTIMEDIA-LIBRARY-PLAN` 理解 SwiftData 会得出错误的 schema 结论；项目自称"文档驱动"，文档漂移会削弱整套治理体系的可信度。

**建议**：把"当前 schema 版本、文件/行数、最低 Xcode、部署目标"收敛为单一事实源（可放在 `ImageGallery.xcodeproj` + `ImageGallerySchema.swift`，文档由脚本生成或在 CI 校验数字）；修正三处过期描述；用一台干净机器实测一次最低 Xcode 版本并写死到 README 与 CI 注释。

---

### P1-2　巨型类型与过度碎片化并存

**证据**（`scripts/engineering-health.py` 实测）
- `GridViewModel`：**2,751 行 / 23 个文件片段 / 105 个函数 / 129 个属性**
- `Copy`：约 **2,269 行 / 36 个片段 / 910 个属性**（`UI/Copy` 目录合计 2,609 行、36 个文件）
- `PhotosMainContentView`：1,645 行 / 10 片段；`ContentViewModel`：1,192 行 / 16 片段；`PhotosMainWindowView`：1,165 行；`NativePhotoCollectionItem`：1,140 行；`View` 命名空间：876 行 / 38 片段；`ImportViewModel`：824 行
- 15 个生产文件超过 400 行：`AppRuntimeEnvironment` 569、`PhotoViewerSharedTransition` 649、`NativePhotoGridLayout` 617、`LibraryBackupService` 539、`MediaPlaybackSession` 536、`PDFDocumentCanvas` 518、`PhotoListView` 499、`Settings` 498、`ChromiumHostInstaller` 494、`MarkdownDocumentParser` 469、`LargeLibraryFixture` 451、`PhotosMainWindowView+Feedback` 436、`RecycleBinService` 431、`ImageImporter+Import` 422、`PhotoViewerFilmstripView` 416
- 生产代码 183/534 个文件是 `Xxx+Area.swift` 扩展（34%）；`Scenes/MainWindow/Workspace/Shell/PhotosMainContent/` 路径深 6 层。

**影响范围**：`GridViewModel` 及其 23 个调用方、`ContentViewModel`、主内容视图、文案层。

**风险**：一个状态所有者跨 23 个文件，改一处要全局搜索；新成员理解单个业务要读 20+ 文件；`Copy` 作为单类型 910 个属性拖慢编译并制造巨型合并冲突；"按符号跳转"被切碎，重构（改名/移动）成本高。

**建议**
1. `GridViewModel`：把"选择、批量操作、导航/可见集合、统计"分别抽为协作对象（各持状态所有权），`GridViewModel` 只做组合；先在现有 `GridViewModel*Tests` 保护下做等价迁移，保持事务与撤销顺序不变。
2. `Copy`：保留类型名与键，但按 `Copy.Settings.*`、`Copy.Import.*` 等嵌套命名空间分层（现有 `Copy+SettingsPage` 已具雏形），控制单文件规模；不为拆分而改动文案键。
3. 对 15 个 >400 行文件设"只减不增"预算，把 `check-project-layout.py` 的 review 升级为可选失败模式。
4. 超过 10 个片段的新增类型在评审中直接打回。

---

### P1-3　分层单向依赖规则被例外表稀释，且新增越层

**证据**
- `scripts/layer-exceptions.json` 固化的反向依赖至少包括：`Core → App`、`Core → Features`、`Core → UI`、`Data → UI`、`Domain → Presentation`（`FilterState`、`ImportViewModel`、`MaterialSizeRange`、`SelectionState`、`TagMatchMode`）、`Domain → Services`（`LibraryBackupActivity`）、`Domain → UI`、`Presentation → App`、`Presentation → Features`（`Importer`、`ImageContentValidator`、`MediaFileValidator`、`WebImageDownloadService`、`WebImageImportRequest` 等 8 个符号）等 8+ 个方向。
- 本次工作树把 `DocumentFormat` 从 `Domain → Presentation` 例外中删除并新增 `Domain/Models/DocumentFormat.swift`（方向正确），但同一批改动又新增 `Presentation → Features: DiskFolders`，净效果是例外没有减少。
- 项目自身报告记录：存量例外曾达 15 条方向 / 60 个符号引用。

**影响范围**：`Presentation`、`Features`、`Domain`、`Services` 的依赖图；`run-static-analysis` 的 layer-boundaries 门禁；`engineering-health` 增量检查。

**风险**：当"例外"数量接近"正常依赖"数量时，规则只存在于文档里，新人按 `ARCHITECTURE.md` 的允许依赖表写代码会不断触发门禁，实际做法变成"加一行 JSON"；`Domain → Presentation`（`SmartFolder` 编码 `FilterState`）与 `Domain → Services`（旋转写备份互斥）是典型跨层耦合，后续很难单测、很难独立演进。

**建议**：做一次架构决策并落到文档：① 把真正共享的类型（`DocumentFormat`、导入请求/进度模型、校验器协议）下沉到 `Domain`/`Core`，逐条消项；② 对无法下沉的，把方向写进 `ARCHITECTURE.md` 的允许表，而不是只藏在 JSON 里。无论选哪条：**新代码零新增例外**，例外条目补 owner 与到期时间,并在 CI 打印"例外总数"趋势。

---

### P1-4　重复代码：77 个重复窗口，集中在 6 处可消除的结构性重复

**证据**（`engineering-health.py`：连续 ≥8 个有效行且合计 ≥220 字符）

| 重复窗口 | 文件对 | 性质 |
|---|---|---|
| 15 | `UI/DesignTokens/Colors/ChromePalette.swift` ↔ `ContentCanvasPalette.swift` | 设计 token 双份定义 |
| 12 | `Features/PhotoViewer/Views/Detail/PhotoDetailView.swift` ↔ `ImmersivePhotoStackWrapper.swift` | 查看器视图布局/堆叠重复 |
| 10 + 10 + 8 | `AppleScriptCommands+AddTag` ↔ `+CreateFolder`、`+AddTag` ↔ `+Import`/`+Open` | AppleScript 命令样板 |
| 10 | `Features/Import/Core/ImageImporter+Collect.swift` ↔ `+Dedup.swift` | 导入文件枚举逻辑 |
| 7 | `Features/Markup/MarkupService.swift` ↔ `MarkupSheet.swift` | 标注路径/几何 |
| 6 | `PhotoDetailView+Inspector.swift` ↔ `PhotosMainWindowView+Presentation.swift` | 检查器呈现 |
| 3 | `LibraryToolbar.swift` ↔ `NativePhotosToolbar.swift` | 工具栏 item 组装 |
| 其余 | 11 对文件（PhotoMetadata/Snapshot、Toolbar 等） | 镜像/小段复制 |

**影响范围**：设计系统颜色语义、查看器布局、AppleScript 命令、导入、标注。

**风险**：调色板两份定义会在下一次设计调整时只改一份，出现"同一语义两种颜色"的视觉漂移；查看器与 AppleScript 的重复逻辑会让修 bug 只修到一半（一个入口修了另一个没修）；测试无法覆盖镜像副本。

**建议**：调色板收敛为单一 token 源（另一份由它派生或删除）；AppleScript 抽公共命令骨架（参数解析、错误封装）；`Importer` 的枚举 helper 二选一；把"重复窗口数"纳入 PR 对比，新增窗口需说明理由。

---

### P1-5　高风险长函数 + UI 测试不在常态 CI + 测试目标并发等级更低

**证据**
- 复杂度候选 100 个，最突出：`importURLs` **383 行 / 54 分支 / 8 层嵌套**；`RecycleBinService.purgeSelectedIDs` **235 行 / 35 分支**；`MediaPlaybackSession.loadAndMonitor` 108 行 / 36 分支；`PhotosMainContentView.runMemorySession` 123 行 / 27 分支。
- CI（`.github/workflows/test.yml`）：`static-analysis`（含 132 个 Python 契约）、`extension-tests`、`bug-scan`、`build`（`build` + `ImageGalleryTests` 全量，warnings-as-errors）、`ui-test` 仅在 `workflow_dispatch` + `ui_tests=true` 时运行。299 个 UI 测试方法（58 文件 / 9,852 行）不在常态门禁内。
- `SWIFT_STRICT_CONCURRENCY`：App target `complete`，测试与 UI 测试 target 均为 `minimal`。
- 本机 `xcodebuild test` 因 runner 限制会超时（项目记录），单元测试只能靠 CI 或普通终端手跑。

**影响范围**：导入、回收站、媒体播放；全部窗口/键盘/可访问性回归；并发正确性验证。

**风险**：导入与回收站是数据安全相关路径，383 行 / 235 行的函数一次评审无法验证全部补偿分支；UI 回归只在有人手动触发时执行，回归平均发现时间拉长；测试目标用 `minimal` 无法在编译期拦住与生产 `complete` 不一致的并发用法。

**建议**：在现有测试保护下，把 `importURLs` 拆为"校验→复制→落库→补偿"四段（保持补偿顺序与事务边界不变，先加失败路径测试再拆）；`purgeSelectedIDs` 同理；把 5–10 个核心 UI 冒烟用例抽成可重复运行的子集，在夜间或发布前固定执行并记录环境；把 `ImageGalleryTests` 的 strict concurrency 提到 `targeted`/`complete`（可分目录推进）。

---

### P2-1　潜在缺陷面：并发逃逸口、强制解包与阻塞调用需逐点确认

**证据**
- `@unchecked Sendable` 共 **16 处**，集中在共享可变状态：`Core/Cache/ThumbnailCache.swift`、`DiskThumbnailCache.swift`、`ThumbnailRequestPipeline.swift`、`Core/Performance/PerformanceMetricsRecorder.swift`、`Core/Undo/ImageGalleryUndoManager+Entry.swift`、`Services/FileOperations/FileOperationRecoveryJournal.swift`、`Features/Import/Core/ImageImporter.swift`、`Features/Markup/MarkupService.swift` 等。
- `try!` 4 处：2 处在 `#Preview`（`ContentView+Preview.swift`、`BatchRenameSheet.swift`）、1 处 `BatchRenameTemplate.swift:169` 常量正则（可接受但无必要）、1 处同样属 Preview 容器。
- 阻塞调用：`LibraryBackupService.swift:453` 在 `sqlite3_backup_step` 重试循环里 `Thread.sleep(forTimeInterval: 0.05)`（需确认所在方法非 `@MainActor`，否则备份忙时卡界面）；`AppleScriptCommands.swift:79` 的 `DispatchQueue.main.sync` 已有 `Thread.isMainThread` 防护，属可接受。
- `fatalError` 真实调用 3 处，均为 `init(coder:)` 不可用（`MainWindowReopenBridge`、`PhotoInfoInspectorPanelHost`、`MainWindowSheets`/`MarkupSheet`），属常规写法。
- `bug-scan.py --check`：HIGH 0 / MED 8；8 条全是 `AppRuntimeEnvironment`、`PDFDocumentCanvas`、`OriginalEditRetention` 等的 `catch { return }`，其中 4 条位于 `#if DEBUG` 的 UI 测试通知钩子内，属**误报**——`bug-scan` 未区分 DEBUG 测试钩子与生产错误处理。

**影响范围**：缩略图缓存并发访问、备份/恢复、文件操作恢复日志、导入。

**风险**：`@unchecked Sendable` 把线程安全责任交给注释和人工；`ThumbnailCache` 等三个缓存类是全应用调用最热的共享状态，一旦有遗漏的锁/队列纪律就是数据竞争（通常表现为偶发崩溃或缓存串图，难复现）。`Thread.sleep` 若在主线程会让备份过程 UI 冻结。

**建议**：为每个 `@unchecked Sendable` 类型补一行"同步纪律"注释（由哪把锁/哪个队列保护），并在评审清单中标记；把缓存三件套评估迁移到 `actor` 或明确 `OSAllocatedUnfairLock` 边界；给 `bug-scan.py` 加 `#if DEBUG` 上下文过滤，避免 MED 长期噪声掩盖真问题；把 `try!` 纳入静态门禁（Preview 行内豁免）。

---

### P2-2　可读性与一致性：语言混用、风格工具缺位、目录过深

**证据**
- 生产 Swift 中 329/534（62%）使用统一 `// 文件头` 注释，其余 38% 无；注释中英混用（`GridViewModel.swift` 头部中文约束 + 英文文档注释；`PhotoStatsFilterTests.swift` 头部 "V4.36.x: ... 测 20 个 case"）。
- 行宽控制良好：>120 字符的行仅 616/62,442 = **1.0%**。
- 目录无 `.swiftlint.yml` / `.swiftformat` / `.editorconfig`；风格靠 `scripts/run-static-analysis.py` 的自定义规则与 `swiftui-builder-lint.py`。
- 目录深度最高 6 层；`PhotosMainContent/` 下 10 个 `PhotosMainContentView+*.swift` 片段。

**影响范围**：评审效率、新人阅读、历史搜索。

**风险**：无自动格式化时，不同作者/不同时期的风格漂移只能靠契约脚本抽样拦截；中英混排增加非中文成员的阅读成本；6 层路径让"目录即导航"的优点打折。

**建议**：在 `CONTRIBUTING.md` 明确"注释语言 + 文件头必填"并让契约检查覆盖全部新增文件；引入 `swift-format lint`（只读模式，不自动改写）作为可选门禁；把 `PhotosMainContent/` 的 10 个片段按职责收拢为 2–3 个子目录。

---

### P2-3　构建与配置：Debug/Release 安全姿态不同、工程单点手改、工具链口径不一

**证据**
- Debug：`ENABLE_APP_SANDBOX = NO`、`ENABLE_HARDENED_RUNTIME = NO`、独立的 `ImageGallery-Debug.entitlements`；Release：两者均 `YES`（release-gate 已验证）。
- `DEVELOPMENT_TEAM = ""`；发布签名依赖 CI secrets。
- `SWIFT_VERSION = 5.9`，App `SWIFT_STRICT_CONCURRENCY = complete`，测试目标 `minimal`；`LastUpgradeCheck = 2660`。
- 工程 `objectVersion = 77`，用 file-system synchronized groups（目录即分组，新增文件不必改 `project.pbxproj`）；`project.pbxproj` 31 KB 仍为手改，`release-gate.rb` 专门加了括号平衡检查。
- 仓库无 `Package.swift`，无 `.gitattributes`，无 LFS。

**影响范围**：本地调试、签名发布、CI 稳定性、回归保真度。

**风险**：Debug 与 Release 的沙盒/加固差异会让只在 Debug 验证过的文件访问、AppleScript、书签行为在发布版失败；最低 Xcode 版本口径冲突（见 P1-1）直接卡新人；单工程文件手改虽有结构门禁，但仍是单点；无 `swift test` 途径，所有纯逻辑测试也必须走 Xcode/CI。

**建议**：在 `CONTRIBUTING.md` 写明 Debug 关闭沙盒是开发便利而非发布配置，并在发布清单中保留"至少一次 Release 配置下手工验证文件访问/AppleScript/书签"；把最低 Xcode 版本写进 README 与 CI 注释并保持一致；补 `.gitattributes`；可选：把 `Domain`/`Core` 的纯逻辑抽成本地 Swift Package 以获得秒级 `swift test`（保持 Xcode 工程引用即可，非必须）。

---

### P2-4　文档与证据资产过载

**证据**：仓库 310 份 `.md`；`docs/` 15 个一级子目录；`docs/evidence` 403 MB / 1,160 个受控文件（含 94 篇 md + 截图/录屏）；`docs/reviews` 同时容纳 `PHASE15–18`、多个 2026-11 的 audit 与 12 月的产品范围文档；未跟踪的 `docs/evidence/phase19/06/` 又新增 22 个目录。

**影响范围**：检索成本、克隆体积、治理可读性。

**风险**：现行入口（`README → docs/README → ARCHITECTURE/TESTING/standards`）与历史证据混在同一目录层级，靠"记住约定"而非结构区分；每次设计评审都新增数百张截图，仓库继续膨胀。

**建议**：按"现行 / 归档 / 证据"三类明确边界（`docs/archive` 已具雏形），证据批次加 `README` 摘要页并迁出二进制；`docs/reviews/` 加日期前缀规范并只保留现行结论的入口链接。

---

### P3-1　工作区零散残留

**证据**：外层 `.DS_Store`（6 KB）、`default.profraw`（0 B）、`ImageGallery/default.profraw`（0 B）；仓库内 `scripts/__pycache__/`；`.codex/` 与 `script/` 在仓库目录内但被 `.gitignore` 忽略（本机工具链配置与本地启动脚本）。

**影响**：轻微——视觉噪音、误提交风险（`.DS_Store` 已被 ignore，profraw 仅在仓库根 ignore，外层不受保护）。

**建议**：清理；`.gitignore` 增加 `*.profraw`、`docs/Output/` 评估；外层目录若保留，加一份说明或忽略规则。

---

### P3-2　分支治理

**证据**：本地 6 个分支，含 3 个 WIP/快照分支（`codex-wip-checkpoint`、`codex/worktree-safety-2026-07-20`、`codex/worktree-safety-2026-08-01`）；当前分支名带 `2026-07-20`；本地 `master` 与 `upstream/master` 相差 ahead 884 / behind 36；HEAD 相对 `master` 领先 256 提交。

**风险**：难以判断哪条是发布线；"最新设计完成"的提交在一条名字像临时 worktree 的分支上；`upstream/master` 与本地主线脱节，未来同步代价大。

**建议**：确定唯一主线（master 或当前分支二选一），把 256 个提交以 PR/合并方式回归主线，删除已合并快照分支，并在 README/贡献指南写明分支模型。

---

### P3-3　测试资产局部过大、可移植性受限

**证据**：`MediaPlaybackUITest.swift` 1,390 行；`ContentViewModelBatchTests.swift` 884 行；UI 测试 58 文件 9,852 行 / 299 个 `test*` 方法；12 处 `XCTSkip` / `@Test(.disabled`；UI 测试依赖 3 个新增媒体夹具（mp3/mov/mp4）。单元测试和 UI 测试都在同一 Xcode 工程内、`parallelizable = false`。

**风险**：单个 UI 测试文件 1,390 行难以维护和并行；UI 测试强依赖本机桌面会话与媒体夹具，迁移/复跑成本高；12 处跳过需要有人定期复核是否仍应跳过。

**建议**：按场景拆分 `MediaPlaybackUITest`；为 skip 用例建立带原因的清单与复审周期；UI 测试保持"本地/手动"定位的前提下，提供一条可复现的脚本入口（记录系统版本、Xcode、显示器与权限前提）。

---

## 四、优先处理清单

| 顺序 | 事项 | 对应问题 | 完成标准 | 建议时限 |
|---|---|---|---|---|
| 1 | 让主干门禁回绿：修 `Presentation → Features: DiskFolders`、FileBrowser 文案与字体/控件契约、同步 `WorkspaceSubtitlePolicy` 测试 | P0-1 | unittest 132/132、`run-static-analysis.py` exit 0、`engineering-health.py --check` exit 0 | 立即（合并前） |
| 2 | 把 246 个未提交路径按主题切成可独立编译的提交序列 | P0-2 | 每个提交单独过门禁；`git status` 干净 | 立即 |
| 3 | 仓库/工作区卫生：清 `build/`、移出外层备份、冻结新增二进制证据、补 `.gitattributes` | P0-3 | `clean-build-caches.sh --apply` 后体积下降；外层无备份目录 | 本周 |
| 4 | 修正文档漂移（规模、Schema V7→V8、Xcode 最低版本）并建立单一事实源 | P1-1 | 三处文档一致，README 与 CI 注释一致 | 本周 |
| 5 | 架构决策：消项或正视分层例外表；`DocumentFormat` 迁移收尾 | P1-3 | 例外总数不增加；新增依赖零例外 | 本迭代 |
| 6 | 拆 `GridViewModel` 与 `Copy` 的巨型结构，设立 >400 行"只减不增"预算 | P1-2 | 两个类型片段数/行数下降且测试全绿 | 下一个迭代 |
| 7 | 消除调色板双份与 AppleScript/Importer 重复 | P1-4 | 重复窗口数由 77 明显下降（目标 −30% 以上） | 下一个迭代 |
| 8 | 给 `importURLs` / `purgeSelectedIDs` 加失败路径测试后拆分；`@unchecked Sendable` 逐点注释/迁移 | P1-5 / P2-1 | 长函数拆分后行为不变；16 处均有同步纪律说明 | 计划内 |
| 9 | 引入只读格式检查与注释语言规范；优化 `bug-scan` DEBUG 过滤；整理文档/证据分区 | P2-1 / P2-2 / P2-4 | 新增文件 100% 合规；MED 误报清零 | 计划内 |
| 10 | 分支模型收敛、清理快照分支、UI 测试拆分与 skip 清单 | P3-2 / P3-3 | 单主线；UI 冒烟可一键复跑 | 顺手/季度 |

---

## 五、建议保留的工程优势（不要在治理中弄丢）

1. **目录即导航 + file-system synchronized groups**：9 个顶层目录职责表清晰，新文件不改 `project.pbxproj`，大幅降低合并冲突。
2. **可执行的契约测试**（132 项 Python 自测）：把"不要旁路 Typography/Copy/共享控件"变成机器检查，而不是口号。
3. **工程健康脚本**（重复窗口、超大类、复杂度、依赖边增量）：本次多项发现直接来自它，是有价值的"体检仪器"。
4. **发布门禁 11 项全过**：App Sandbox、Hardened Runtime、隐私清单、公证 CI、Action SHA 固定、输入校验，安全底线扎实。
5. **零第三方运行时依赖 + 严格并发 `complete`**：依赖面小，并发意图明确；1,454 个 `@Test` + 299 个 UI 用例、测试代码约占源码 42%，投入罕见。
6. **设计系统文档与文案体系**：`Typography`、`Copy`、`NativePhotoGridHighlightStyle` 等已形成统一语言，前述问题属于"过度集中"而非"缺失"。

---

## 附录：复核命令

```sh
cd ImageGallery

# 门禁复跑（只读）
python3 -m unittest discover -s scripts/tests -p 'test_*.py'
python3 scripts/run-static-analysis.py
python3 scripts/engineering-health.py --check
python3 scripts/engineering-health.py
ruby scripts/release-gate.rb
python3 bug-scan.py --check
python3 scripts/check-project-layout.py

# 规模与状态核对
git status --porcelain | awk '{print $1}' | sort | uniq -c
git diff --stat | tail -3
find ImageGallery -name '*.swift' -print0 | xargs -0 wc -l | tail -1
git ls-files -z docs/evidence | xargs -0 du -ch | tail -1
du -sh .git build
```

> 说明：本报告只做审查与建议，未修改任何源码、配置或测试；所有数字均为 2026-12-31 对当前工作树的实测值。

---


---

## 治理后记（2027-01-02 精简）

截至 2027-01-02，审查清单已按以下顺序处理（提交号是对应阶段末尾，详细验证记录见 [runtime-verification-log](../quality/runtime-verification-log.md) 与 [engineering-health](../quality/engineering-health.md)）：

| 阶段 | 主题 | 结果 |
|---|---|---|
| P0-1 / P0-2 / P0-3 | 门禁回绿、未提交路径分组入库、工作区与证据卫生 | 完成；`size-budgets.json` 三项全空，工作树干净，`tmp_pack_*` 已清 |
| P1 第 1–4 轮 | Copy/IconNames、AppearanceMode、错误/Toast 模型下沉 | 完成（`cfc351eb`、`38c7f4ba`、`4a553618`） |
| P1 第 5–13 轮 | 导出/色标辅助、超大文件、Settings 加载、GridViewModel 协作对象、3 个分层例外清零、测试目标严格并发、Copy 嵌套命名空间 | 完成（`b37e71dd`、`dfdc6a9f`、`13c7d939`、`59be4284`、`c5a0f62a`、`d519d49f`、`fb4ed03c`、`2b725ce5`） |
| 后续治理轮 | 巨型类型预算与 6 个千行类型收紧、GridViewModel 再拆 6 个协作对象、4 个最高复杂度函数拆分与复杂度预算、测试配置/文案参数化/测试计划双语、增量格式门禁 | 完成；类型预算三项全空、复杂度预算 86→84、`TestLocalizations.json` 1,385 keys、CI 在 `af2c50c8` 起对触碰文件真实执行格式门禁 |
| 运行与发布侧 | CI 实测修复 7 轮、`docs/quality/runtime-verification-log.md` 建立、UI 套件托管 runner 结论（不可作门禁）、默认分支切到 `master` 并删除旧分支、旧仓库地址迁移 | 完成；唯一剩余缺口是交互式图形会话的 UI 冒烟实跑与发布签名凭据（NP-805） |
