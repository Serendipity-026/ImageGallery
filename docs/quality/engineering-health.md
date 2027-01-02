---
id: AUDIT-HEALTH
title: 工程健康度与长期可维护性
type: audit
status: accepted
version: 1.0
created: 2026-12-13
updated: 2027-01-02
scope: Phase 18.6
---

# 工程健康度与长期可维护性

2026-12-13 · Phase 18.6 · [主计划](../plans/master-plan.md)唯一维护执行状态。以证据判定，未测不计作通过。数据丢失、严重并发错误或构建失败阻止交付。

## 2027-01-02 · Swift 6 语言模式

5 个 Swift 目标（app、Safari 扩展、Tests、UITests、NativeHost）的 10 个 Debug/Release 配置由 `SWIFT_VERSION = 5.9` 切到 `6.0`，NativeHost 的 `SWIFT_STRICT_CONCURRENCY` 由 `minimal` 对齐为 `complete`。本地 Xcode 27.3 干净试编译 0 Swift 诊断；CI 的 Xcode 26.6（x86_64）随后在 `MediaPlaybackControls.swift` 与 `BatchPhotoInfoInspectorView.swift` 的 `Binding(get:set:)` 闭包转换处触发 swift-frontend IRGen 崩溃，两处以等价闭包字面量改写绕过（`6478221f`、`eb5b4b7c`），格式化带来的 `membershipMenu` 复杂度增长拆出两个 helper 并收紧预算 84→83（`cfcd1431`）。最终 CI run 53299886949 全绿（Swift 6 编译 + 双配置 `ImageGalleryTests`）。细节与风险见 [Swift 6 语言模式迁移记录](swift6-language-mode.md)。

## 2027-01-02 · 覆盖率保守下限

`scripts/coverage-summary.py --baseline scripts/coverage-baseline.json` 在 CI 的 `Coverage report` 步骤对 `ImageGallery.app` 行覆盖率设只减不增的下限。2027-01-02 基线取自 run 53278103711（提交 `32d07a85`）的 `coverage-53278103711` artifact：`ImageGallery.app` 40.59%（27,416 / 67,538），容差 1.0pp，下限 39.59%；同批次前两次 run 为 40.57% / 40.55%，波动小于 0.05pp。总览 48.81% 包含测试目标不计入门禁，避免用测试代码覆盖率稀释产品代码回归。低于下限时步骤退出非零，摘要仍写入 job summary 并随 artifact 归档。

## 2027-01-02 · 注释规范基线跟踪

`python3 scripts/check-comment-style.py --stats` 输出当前存量豁免与待偿还量：

| 指标 | 2027-01-02 数值 |
|---|---:|
| 生产 Swift 文件 | 585 |
| `comment-style-baseline.json` 豁免文件 | 305 |
| 含中文注释的文件（全部在豁免内） | 149 |
| 缺标准文件头的文件（全部在豁免内） | 183 |

2027-01-02 晚定向偿还 `Presentation/ViewModels/` 层：23 个文件完成中文注释英译，2 个仅缺文件头的文件补标准头，该层 68 个生产文件现已全部合规；同时从基线剔除 150 个已合规但仍挂在豁免表里的历史条目，豁免总数 554→349。触碰的 25 个文件按增量门禁完成 `swift-format` 整理，格式化使 `ContentViewModel+Selection.restoreSelection` 行数增长，已拆出 `restorePrefixedSelection` 与 `uuid(after:in:)` 并移出复杂度预算（83→82）。

2027-01-02 夜定向偿还 `Services/` 层：44 个基线文件全部合规（16 个文件的中文注释与中文日志英译，28 个仅缺文件头的文件补标准头），Services 层 63 个生产文件现已全部合规，豁免 349→305、含中文注释 165→149、缺文件头 211→183。整层（含 8 个非基线但格式欠账内的文件）按 `swift-format --strict` 整理后 lint 清零；格式化使 18 个预算函数行数或嵌套增长并新增 2 个候选，逐一拆出 helper（如 `DuplicateCleanupService.clean` → `verifyInitialIdentities`、`LibraryBackupService.createBackup` → `StagingState`/`recordStagedFile`、`LibraryMutationPublication` 状态快照移到 `+State.swift` 扩展文件），复杂度候选 82→70。其余存量集中在 Features、Scenes 等层，继续按触碰即偿还收敛。

新增文件必须带标准文件头、英文注释与 `// Sync discipline:`；存量文件按"触碰即偿还"处理：对某个存量文件做实质改动时，补标准文件头并把该文件注释改为英文，随后从基线移除，基线数量只减不增。CI 的 `Build and Test` job 对本次 push/PR 改动或新增的 Swift 文件运行 `scripts/lint-swift-format.sh --changed-since <base>`（`swift-format lint --strict`，只读；浅克隆下直接对比两棵树，diff 失败显式退出，`workflow_dispatch` 无变更集时跳过，无 diff 基线时退回 `--head-commit`，后者在无父提交时安全跳过），不要求整库一次性重排格式。

## 2026-12-17 · Phase 19 轻量复核

H-01 至 H-08 是设计系统 2.1 前的维护记录。历史验收数据保留在下方。结果仅针对所列版本和范围。

- H-01　核对 b6f2d9cc 之后修改的 89 个路径、新增的 220 个路径。新增包括 4 份应用源码、2 份测试、1 个脚本、1 份计划和 212 份设计证据。检查类型、空文件、图片签名、脚本语法、路径与差异格式。未逐像素审阅全部图片。排除本地配置、派生物、外层备份与忽略的启动脚本。
- H-02　应用、测试、工具和证据共同保存于本地 Git 提交 646c79ca7135a287f1b6d9124f62b787ae3694f5。恢复时将仓库克隆至新目录，独立检出该提交，保留工作区。没有远端备份保证。
- H-03　使用 git clone --no-hardlinks 和新 DerivedData，逐个比对 1,676 个文件的内容与执行位，独立副本工作树干净。macOS 严格编译并运行 ImageGalleryTests 共 1,321 项，1,320 通过、0 失败、1 跳过。Time Machine 属性仍需签名版人工确认。未在该副本重跑完整界面和发布验证。
- H-04　同一脚本比较 b6f2d9cc 与 646c79ca。应用 Swift 文件 495 → 499，行数 55,027 → 55,487，超过 400 行的文件均为 11，复杂函数候选均为 87，重复窗口 77 → 75。GridViewModel 仍跨 23 个片段，共 2,634 行。导入补偿、回收站事务及旧筛选编码继续由 Phase 20–21 覆盖。
- H-05　侧栏项目菜单的新增子项目、移动项目至、顶层接入三语目录，顶层复用已有键。修复独立扫描器的默认路径，静态验收开启中文硬编码检查。三语目录和硬编码扫描均为零遗漏候选，未逐语言点击这三个菜单。
- H-06　[组件归属](../standards/architecture-rules.md)复核后，批量重命名模板从 UI/Models 移至 Domain，评分控件从查看器菜单提取至 UI/Components/Selection。保留列表专用布局与业务回调。再次严格编译，单元与集成测试仍为 1,320 通过、1 跳过。批量详情、长项目名、展示页键盘操作三个界面测试通过。
- H-07　[增量门禁](../../scripts/engineering-health.py)按受控方向和符号比对，存量 15 条方向共 60 个符号引用，三条原严格方向保持为零。新增依赖和失效例外都需要处理。暂不拆分跨层筛选序列化、备份互斥和导入协调。
- H-08　与 646c79ca 独立检出对照，治理后应用 500 文件、55,490 行。超长文件 11、复杂函数候选 87、重复窗口 75，未发现新增或移除的候选。工具按内容对比重复窗口，不因行号变化误报。重复次数及语义等价改写仍需人工判断。Quick 验证 accept-20261217-220952 通过，含静态门禁及 130 项 Python 自测。

复跑时在当前仓库执行以下命令，第二行以后使用独立副本作为比较基准。

```sh
baseline=$(mktemp -d)
git clone --no-hardlinks . "$baseline"
git -C "$baseline" checkout --detach 646c79ca7135a287f1b6d9124f62b787ae3694f5
python3 scripts/engineering-health.py --compare-root "$baseline"
python3 scripts/engineering-health.py --check
```

### DS-01.1 后续回归

筛选面板 Esc 修正后，应用 500 文件、55,508 行。对比恢复点，filterInspectorDrawer 增加一行，复杂候选、超长文件和重复窗口总数不变。严格 Release 构建通过。明暗实窗、筛选关闭、批量取消选择、退出查看器和取消删除共 6 项界面测试通过。

单元回归首次在 speculativeDecodesLeaveCapacityForANewlyVisiblePhoto 的固定 15 ms 观察点失败。改用有超时的解码启动同步和实际顺序断言，绕开磁盘缓存，不改生产调度器。完整复跑 1,320 项通过、0 失败、1 跳过。缩略图管线 9 项再连续运行 5 轮通过。

## Phase 18.6 历史验收 · 2026-12-13

## 01 版本基线

原 HEAD a6adba36，233 个删除、83 个修改和 425 个未跟踪路径，原索引为空。两份本机恢复包 SHA-256 通过，治理后快照与工作文件逐项比对 1,435 个路径、内容、类型及执行位。排除本机配置、缓存与外层恢复资料。应用和测试 6bc86e96、文档与工具 42caf46d 已在当前分支本地提交，无远端推送。正式提交与治理后独立快照的树对象同为 09484639c7c662d4d0c6b2f3a0b0bc2b7a498faa。恢复时独立检出对应版本，保留当前工作区。

独立检出 42caf46d，运行 Xcode 的 ImageGalleryTests，1,313 通过、1 跳过。将 UI 测试包的 14 个非隐藏夹具按文件名与源目录逐字节比较，全部一致。后续代码与测试恢复点为 4e59f92d。旧提交仅作独立验证，不能覆盖用户工作区。

## 02 架构与依赖

在仓库根运行 `python3 scripts/engineering-health.py`，加 `--root` 可指定旧版本独立检出。仅统计应用 Swift，行数包括注释和空行。模块按目录识别，扩展按类型名汇总（嵌套类型保留限定路径，如 Copy.Panel），属性含计算属性。词法匹配可能遗漏多行声明、同名符号与动态调用，不能证明真实调用环或死代码。

| 指标 | 42caf46d | 4e59f92d |
|---|---|---|
| 文件 / 行 | 493 / 54,999 | 495 / 55,027 |
| 超过 400 行的文件 | 11 | 11 |
| 复杂度候选函数 / 重复窗口 | 87 / 77 | 87 / 77 |
| Core、Services、UI 指向 Presentation 的符号数，按边累计 | 4 | 0 |

当前 App 17、Core 42、Data 3、Domain 21、Features 76、Presentation 68、Scenes 120、Services 44、UI 104。DefaultTimeSource 和 ThumbnailCacheQuality 的持久化定义移至 Core，文案与图标移至 UI。ExportProgress 由 UI 反馈模型提供。保留原 rawValue 和默认值。

| 核心类型 | 片段 / 行 / 属性候选 | 改动边界 |
|---|---|---|
| GridViewModel | 23 / 2,634 / 125 | 选择、批处理和撤销相互关联，优先以事务测试隔离 |
| Copy | 34 / 2,130 / 872 | 集中文案，保留跨语言查询入口 |
| PhotosMainContentView | 8 / 1,316 / 45 | 组合图库和共享转场，调试标识仅供测试 |
| ContentViewModel | 16 / 1,186 / 26 | 协调子模型，避免添加第二份选择状态 |

Domain 与 Presentation 仍有双向类型引用。SmartFolder 编码 FilterState，直接迁移前需要旧筛选 JSON 样本。PhotoOrientation 调用 Services 的 LibraryBackupActivity，写入受备份互斥保护，拆出协调层前应覆盖并发备份与旋转。两处均为单 target 内的后续架构风险。

## 03 代码审查

采用[代码规范](../standards/code-style.md)。importURLs 的 383 行、54 个分支、8 层嵌套与 purgeSelectedIDs 的 224 行、32 个分支优先复核补偿顺序。PhotoRelinkingService.commit 有 9 个参数，将来可按文件身份和导入策略归组。重复候选按跨文件连续 8 个有效行、合计至少 220 字符匹配，重叠窗口不能相加为缺陷数。PhotoMetadata 和快照镜像保留独立生命周期。菜单 selector、设置窗口标题栏的字符串类名和 DEBUG 测试入口均有动态调用，保留并通过窗口测试复验，AppKit 内部类名仍有跨系统兼容风险。

## 04 编译与运行诊断

基线 Debug 的 25 个源码位置外另有 3 个测试宏展开诊断，旧 Release 日志有 17 个源码位置，按配置统计，不跨配置相加。首轮严格构建暴露测试宏问题并失败，失效结果不计验收。修复恢复测试的冗余 try、Markdown 表格枚举隔离、缩略图档位、悬停闭包捕获、主运行循环计时器、测试通知与 URL 键、调试字符串和工具栏弃用尺寸。构建失败时按退出码跳过依赖测试，不能凭产物目录判定成功。

上次完整 UI 日志有 71 次视图更新期间修改状态、165 次工具栏尺寸弃用和 5 次优先级诊断。共享转场矩形延后到主队列，合并同轮布局，忽略重复及已脱离窗口的视图。AIFF、窄窗口、共享转场 5 项定向通过。优先级提示曾出现在多相簿、搜索和标签场景，仅凭框架提示无法归因到具体调用。AppIntents 缺少依赖的元数据提示单列，不计作 Swift 源码告警。

## 05 数据与生命周期

| 范围 | 核对结果与回归依据 |
|---|---|
| 导入、移动、重命名 | ImageImporter 单项保存失败清理复制品和新模型。ContentViewModelBatchTests 覆盖目录归属、同名避让、扩展名和撤销。重命名持久化完成后才注册撤销。 |
| 引用与删除 | PhotoRelinkingService 独立上下文复查路径与文件身份，保存后再发布。RecycleBinService 先暂存文件。FileOperationRecoveryJournalTests 覆盖已提交清理、未提交恢复及拒绝外部路径。 |
| 备份、恢复、迁移 | BackupFileFailureTests 检查不可读目录及验证后变动。LibraryRestoreTransactionTests 检查损坏日志、未确认安装回滚与已提交清理。保持 V8 无旧库迁移阶段，未承诺支持更早的库。 |
| 窗口与选择 | 跨窗口发布通过 LibraryMutationPublication，ContentViewModelSelectionTests 与媒体切换测试保护选择和过期通知。观察者需随上下文释放。 |
| 资源回收 | 恢复和重连的安全作用域访问由 defer 配对释放。播放器停止时推进代次、停文件监听、取消 seek 并清空当前项。计时器弱引用宿主，宿主消失后失效。未做长期泄漏分析。 |

## 06 重构与回归

先处理并发和 UI 更新时序，再拆分有失败路径测试的播放器。loadAndMonitor 将文件可读性、替换检测与双监听安装交给 installFileMonitors，原方法从 95 行降到 64 行，失败仍统一走 stop。knownDuration 保留未知时长下的实际进度，滑块单独限制临时范围。新增测试覆盖非有限值、零、负数、极短时长，以及视图异步发布、合并、去重、卸载。未将文件导入或永久删除拆成多个提交步骤，避免改变补偿顺序。

## 07–08 文档与入口

[文档规范](../standards/documentation.md)管理字段、状态与八类模板。[迁移对照](../standards/naming.md)覆盖主计划、设计总册和候选设计系统。Phase 18 仍为现行设计，候选参数需分别验证。历史报告保留原始结论，链接指向当前入口。检查入口为 scripts/check_documents.py、document-status-audit.py 和 check-docs-links.py。

## 09 测试有效性

行为测试验证失败恢复和状态切换，源码契约防止入口与结构退化，窗口截图用于人工复核视觉效果。契约测试无法代替实际键盘焦点和数据恢复，截图无法证明撤销与持久化。现有 [分级验证](../standards/quality-gates.md)与 CI 共用静态检查和 Swift 严格编译。CI 的 UI 仍需显式触发，本机验收与远端运行分开记录。

## 10 验收证据

- 独立 Quick 验收 accept-20261213-185631 通过。124 项 Python 自测、23 份文档头、四组浏览器脚本通过。另跑 `python3 scripts/tests/native_host_runtime_test.py`，33 项通过。
- ig186-b 严格测试构建通过。单元、集成和性能测试 1,316 项，1,315 通过、0 失败、1 跳过。含 10 项性能基线，覆盖 5k、20k、50k 重算及 12、24、48 MP 解码等。测试宿主无法稳定读取 Time Machine 排除属性，需在签名发布版人工复验。
- 发布限制仍由 NP-805 跟踪。本轮未使用真实用户图库做破坏性演练，未执行正式签名、公证或远端 CI。
- ig186-b 的 UI 用时 41 分 52 秒，166 项通过，无失败或跳过。FullKeyboardAudioPlaybackUITest 和 FullKeyboardVideoPlaybackUITest 的 test_tabAndSpace 均通过。Release 构建与 11 项本地发布检查通过。Debug 和 Release 的 Swift 诊断为零，另有 6 次 AppIntents 元数据提取提示。
- UI 复测中，状态更新和工具栏尺寸诊断均降至零。仍有 5 条线程优先级提示，复现于 MultiAlbumUITest、SearchSuggestionTest、SearchTest 和 TagTest 两例，集中在文本框、菜单和编辑命令交互。日志未定位到业务调用栈。按性能风险保留，后续复测以 Thread Performance Checker 调用栈区分宿主与应用，出现可复现卡顿时优先处理。
- 前一次严格构建因宏诊断失败，脚本仍尝试使用不完整产物，且运行中修改脚本导致旧进程结尾解析失败。该次结果作废。修复后独立运行 ig186-b，并用模拟失败构建与残留目录验证两个测试阶段都会跳过。

最终 Quick 复验 accept-20261213-223029 通过，包含新增失败构建保护在内共 125 项 Python 自测。切换任务后再次检查 739 个相对链接、23 份文档头和唯一进行中任务，全部通过。

## 验收结论

EH-001 至 EH-040 的工程交付条件已满足。保留上述性能风险、签名复验和跨层依赖待办。验收当时从 NP-1906 第 1 批 01 主图库接续。当前设计进度以[主计划](../plans/master-plan.md)和[正式窗口证据](../evidence/phase19/README.md)为准。
