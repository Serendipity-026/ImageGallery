> 历史交接快照，以下任务和命令不再作为当前入口。

# ImageGallery 新会话交接

> 更新日期：2026-12-13
> 适用位置：仓库根目录
> 分支：`codex/worktree-consolidated-2026-07-20`
> 基线提交：以当前分支 HEAD 为准（12 月 12 日审查基线为 `949c8ee1` 加未提交工作区）
> 交接原则：以当前分支提交序列为权威基线；不要回退到 2026-08-01 的旧 HEAD。

## 0. 2026-12-13 接手摘要

- [产品成熟度提升计划](../../../../docs/design/PRODUCT-MATURITY-PLAN-2026-12-12.md)已纳入主计划 §2。[Phase 15 定向验收](../../../../docs/reviews/PHASE15-2026-12-12.md)完成。[Phase 16 完整验收](../../../../docs/reviews/PHASE16-2026-12-12.md)通过，[Phase 17 验收](../../../../docs/reviews/PHASE17-2026-12-13.md)通过。[Phase 18 全局设计专项](../../../../docs/reviews/PHASE18-2026-12-13.md)已完成。[NP-1901–1905 定向验证](../../../../docs/evidence/phase19/README.md)完成。当前为 NP-1906 设计系统与工作区精修。见[专项计划](../../../../docs/design/PHASE19-POLISH-2026-12-13.md)。以[项目设计语言](../../../../docs/design/PHASE18-DESIGN-LANGUAGE-2026-12-13.md)为准。
- **接续命令**　按[十批执行指令](../../../../docs/design/PHASE19-POLISH-2026-12-13.md)从第 1 批 01 主图库开始。固定隔离图库及视图，先取宽窄窗基线，再按[设计系统 2.0](../../../../docs/design/DESIGN-SYSTEM-2-2026-12-13.md)完成六组明暗样稿和开发组件展示页。原三组 HTML 试验与窄窗修正仅作基线。第 2–4 批依次处理工作区、图库、双面板。每批查[证据索引](../../../../docs/evidence/phase19/README.md)续做，按[测试指南](../../../../TESTING.md)复验，四批通过后再切换到 NP-1907。
- 先读[工作区审查](../../../../docs/reviews/2026-12-12-worktree-review.md)与[复测场景](../../../../TESTING.md#本轮回归场景)。恢复与混合导入已有隔离回归。网格媒体提示、定位和键盘焦点已复验。
- 音视频基础播放已进入查看器，胶片带停用。文档共享转场替换问题按要求暂缓。保留未提交的播放器、对话框、测试、媒体样本与文档。
- 12 月 13 日 ig18-1213 静态、扫描器、Debug、Release 与本地发布检查通过。单元与集成 1,310 通过、1 跳过，UI 163 项全部通过。之后增加窄窗尺寸断言并校正快捷键文案，已定向复测。Time Machine 排除属性需签名版人工验证。下方旧记录只代表对应日期。

### 2026-12-03 历史快照

- 主窗口 / 列表 / 筛选 / 空状态 / 工具栏的 P1 5 项、P2 3 项已完成；P1-3「评分 / 色标按需显隐」已按用户要求回退，**不要再加回 hover/focus 才显示的逻辑**。
- 设置页 P0 / P1 / P2 已完成；Chrome / Safari popup 已统一暖棕、单一主按钮和深色模式，深色主按钮对比度 5.77:1。
- 当前工作树仍有筛选 / 搜索 / 智能文件夹相关的未提交改动（25 个源码/测试文件）。这是进行中工作，**不要 `git add -A`，不要 reset/clean**；提交时用明确 pathspec。本次文档整理只改 `docs/`。
- 最近一次主 App Debug 构建通过；扩展契约在 2026-12-03 通过 `36/36` + `16/16`。XCTest 运行时仍受无 TTY 沙箱限制；需要时用 `script -q /dev/null xcodebuild test-without-building ...`。
- NP-805（Developer ID / 公证 / 发布）仍是 Blocked，不因为界面打磨完成而改成 Done。
- 评审与证据入口：[docs/reviews/README.md](../../../../docs/reviews/README.md)、[docs/evidence/README.md](../../../../docs/evidence/README.md)。

## 1. 新会话先读这里

建议按以下顺序读取，足以恢复当前上下文：

1. 本文件：工作区安全边界、最近结果和接手步骤。
2. [`docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md`](../../../../docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md)：任务状态的唯一事实源。
3. [`docs/design/PROJECT-DESIGN-BOOK-2026-08-01.md`](../../../../docs/design/PROJECT-DESIGN-BOOK-2026-08-01.md)：稳定的产品和设计决策。
4. [`ARCHITECTURE.md`](../../../../ARCHITECTURE.md)：当前生产路径、状态边界和文件安全规则。
5. 只有需要追查具体历史时，再进入 `docs/audit/`、`docs/reviews/` 和 `docs/evidence/`。

不要从聊天历史或旧路线图推断当前任务。`docs/ROADMAP.md` 只是入口，主计划才是状态事实源。

## 2. 当前产品状态

- Phase 0–10 已完成。
- Phase 12 的待整理、导入收件箱、可视化筛选和批量信息面板已完成。
- Phase 13 的 NP-1210–NP-1216 已全部完成，覆盖状态连续性、视觉布局、动画、反馈、辅助功能、大图库性能和最终验收。
- NP-1204 照片比较、NP-1205 回顾与发现、NP-1207 地图与位置、NP-1208 本地智能搜索、NP-1209 非破坏性编辑按用户决定继续暂停，不应自动恢复。
- NP 发布队列中的任务是 **NP-805 正式签名、公证与发布候选**，状态 **Blocked**；缺少 Developer ID 和 Apple 公证凭据。
- **2026-11-17 变更**：NP-1408 辅助功能与三语言验收由用户决定取消，不做该功能，不得自动领取；NP-1409 自动化 Gate 已闭环，Phase 14 关闭。详见主计划与 3.13 节。
- 没有凭据时，可以继续做用户明确提出的现有功能细节修复，但不要把 NP-805 假写为 Done，也不要自行领取暂停的新能力。
- **2026-11-15 追加**：Phase 13 之后，工作树又新增了 Safari 网页图片收藏扩展、Web 图片导入与 `imagegallery://` URL Scheme（最近 5 个提交），并完成了一轮全项目审查与安全加固。这些都不在 2026-08-13 的交接基线内，属于后续进行中的工作；NP-805 仍为 Blocked，不要因为新增功能而把它写成 Done。

## 3. 最近完成的工作

### 3.1 NP-1216 Phase 13 最终验收

完整记录：[`docs/audit/NP-1216-PHASE13-FINAL-ACCEPTANCE-2026-08-13.md`](../../../../docs/audit/NP-1216-PHASE13-FINAL-ACCEPTANCE-2026-08-13.md)

关闭时的基线：

- Debug / Release 构建通过。
- 完整 `ImageGalleryTests`：993 passed、1 skipped、0 failed；展开参数化执行为 1007 passed、1 skipped。
- 完整 `ImageGalleryUITests`：53 passed、0 skipped、0 failed。
- 50k 三样本性能预算通过；Grid 快照最大 5.712ms / 8ms，Grid 映射最大 53.862ms / 80ms。
- 静态、日志隐私、文档状态、本地化和 i18n 检查通过。
- 11 项本地发布门禁通过。
- 视觉证据：[`docs/audit/evidence/NP-1216-PHASE13-FINAL-2026-08-13/`](../../../../docs/audit/evidence/NP-1216-PHASE13-FINAL-2026-08-13/)

限制：本轮没有真实 VoiceOver 逐字人工核听；50k 固定 fixture 是回归预算，不是所有硬件和外部卷的容量承诺；正式分发仍需在最终候选提交上重跑签名、公证、staple 和 Gatekeeper 隔离启动。

### 3.2 NP-1216 后续：待整理与重复图提示统一

用户要求“整理未归档照片”和“重复照片”两块提示统一，包括占用高度。已完成：

- 新增共享 `ContextWorkspaceHeader`（后续在「重复项清理条迁工具栏」时退役）。
- 两页统一为 52pt 布局合同、`.headline` 标题、`.caption` 摘要、16pt 横向内边距、小号强调按钮、`.bar` 背景和单一底部分隔线。
- 待整理保留进度条；重复图保留清理动作。业务、文案含义和数据行为没有改变。
- 删除重复图页面原先的第二条 Divider，空状态不再出现双分隔线。
- 新增 `ContextWorkspaceHeaderTests`，并在 `DuplicateReviewUITest` 中验证两页真实 AX frame 等高。
- 增量验证：Debug build、定向单元测试、真实 UI 等高测试、`git diff --check`、静态检查和 11 项发布门禁通过。
- XCUITest 在 Retina 环境用设备坐标报告 52pt 为 104，因此 UI 只验证两页等高；绝对 52pt 由单元合同验证。
- 证据：[`docs/audit/evidence/NP-1217-CONTEXT-HEADER-2026-08-13/`](../../../../docs/audit/evidence/NP-1217-CONTEXT-HEADER-2026-08-13/)

注意：这次小范围修改后没有再次重跑完整 53 项 UI；不要把增量门禁误写成完整全量验收。

### 3.3 2026-11-15 全项目审查与安全加固

只读审查（539 个 Swift 文件 / 63,360 行）后按优先级完成：

- 清理 Timeline 渲染器移除后遗留的悬空测试引用（`PhotoTimelineGrouping`），改测现存的 `PhotoStats.groupByDate`，解除 `ImageGalleryTests` 的编译阻断。
- Web 导入安全链：新增 `RemoteImageHostPolicy`（拒绝 IP 字面量 / 内网与保留后缀 / 非默认端口 / 内嵌凭据）；下载服务改为逐跳重定向校验 + 超时 + 响应 `Content-Type` 强制 + App 私有 Caches 暂存；URL Scheme 参数严格化，并改为主窗口显式确认后才下发导入。
- `SECURITY.md` 重写为与实际实现一致，明确出站 HTTPS、三类跨进程通道与残余风险（DNS rebinding、盲 SSRF 回退、AppleScript 路径范围等）。
- 启动恢复日志改为一次 `#Predicate` 批量 fetch（原为每条 entry 全表 fetch）；批量重命名 save 失败回滚并在事务窗口禁用 autosave。
- CI/门禁：`test.yml` 全部 action pin 官方 SHA + 顶层最小权限 + build 超时修正；静态门禁覆盖 Safari 扩展目录；`bug-scan.py --json` 不再绕过 `--check`；`release-gate.rb` 的 C1/C2 校验配置数量、C8 校验凭据步骤内容、C10 覆盖全部 workflow。

验证结果：静态门禁、15 项 scanner 契约测试、11 项发布门禁、`git diff --check`、Swift 语法解析、URL 策略 19 个用例全部通过。

**2026-11-16 编译验证补充（宏展开障碍已解决）**：本机 Xcode 27.2 的 `swift-plugin-server` 宏展开失败可通过给 swiftc 注入 `-disable-sandbox` 绕过。在无工具沙箱环境执行 `xcodebuild ... OTHER_SWIFT_FLAGS="-disable-sandbox" build`（使用全新 DerivedData 目录）后：

- 生产 target `build` **EXIT=0，通过**。
- 测试 target `build-for-testing`（`SWIFT_ENABLE_BATCH_MODE=NO` 全量）**EXIT=0，通过**。

编译验证还发现并修复了 5 处 Phase 14 重构遗留的**测试代码与生产 API 不同步**（静态门禁无法发现，非本轮安全加固引入），均已单独提交：

1. `PhotoViewerZoomTests` — `prepareImageLoad(for:sourceURL:)` 新签名 + 「切换即清除旧帧」新语义。
2. `NativePhotoGridInteractionPolicyTests` / `PerformanceBaselineTests` — `NativePhotoGridDataMap.indexByID` 已移除，改用 `orderedIDs[index]`（保持 O(1)）。
3. `DuplicateCleanupServiceTests` — async `clean` + `await #expect(throws:)`。
4. `ContentViewModelBatchTests` — `BatchPhotoInfoSummary` 移除 `albums:` 参数。

**运行时测试（2026-11-30 更正）**：此前记录的本机无法执行运行时测试结论有误，根因不是 GUI 或签名缺陷。`xcodebuild test` / `test-without-building` 在 test runner 启动阶段卡住（`BUILD INTERRUPTED` / `Pseudo Terminal Setup Error`），是因为 XCTest 测试宿主需要分配伪终端，而无 TTY 的沙箱会拒绝 `openpty`（`openpty: Operation not permitted`）。外层套一个伪终端并允许其分配即可正常启动测试宿主：

```bash
script -q /dev/null xcodebuild test-without-building -scheme ImageGallery \
  -destination 'platform=macOS' -derivedDataPath <全新 DerivedData> \
  OTHER_SWIFT_FLAGS="-disable-sandbox" -only-testing:ImageGalleryTests
```

实测（2026-11-30）：`ImageGalleryTests` 可真正运行，9 个新套件 44 tests 全过；收口 F1–F4 之后为 1151 tests / 135 suites 全过（V1–V7 快照迁移测试已删除并替换为当前基线重开测试）。UI 测试（XCUITest）仍需普通终端 / GUI 会话执行，本轮未跑。

本机可用的编译命令模板（需无工具沙箱 + 全新 DerivedData 目录，避免旧 `.xctest` 污染导致 CodeSign 失败）：

```bash
xcodebuild -quiet -project ImageGallery.xcodeproj -scheme ImageGallery \
  -destination 'platform=macOS' -derivedDataPath <全新目录> \
  OTHER_SWIFT_FLAGS="-disable-sandbox" build
```

### 3.4 2026-11-16 网格拖拽与框选交互统一

用户反馈：主内容区从缩略图起手拖动会启动系统拖拽（照片随鼠标移动），与拖拽框选多选冲突。确认产品决策为**拖动一律框选、移除网格拖拽导出**。已实施：

- `NativePhotosCollectionGrid`：移除 `setDraggingSourceOperationMask(.copy)` 与 `pasteboardWriterForItemAt`，网格不再是拖拽源；保留 `registerForDraggedTypes([.fileURL])`（外部文件拖入导入不受影响）。导出/定位仍走右键菜单「在 Finder 中显示」。
- `NativePhotoCollectionView`：新增 `pendingDragStartPoint`；从缩略图按下的拖动在位移超过 4pt slop 后经 `NativePhotoGridDragStartPolicy` 转为框选，阈值内保持单击选中 / 双击打开 / ⇧连选 / ⌘多选 / 右键菜单。纯策略函数便于单测。
- 删除拖拽导出死代码 `NativePhotoFileDragWriter` 及其专属测试 `NativePhotoFileDragWriterTests.swift`。
- 引导文案 `selectAPhotoHint` 去掉 `⌥`，三语言（en / zh-Hans / zh-Hant）与 xcstrings 同步为「拖动 框选」。

验证：全量编译（生产 + 测试 target，`build-for-testing`）EXIT=0、零错误零警告；静态门禁、发布门禁、契约测试、bug-scan、本地化、diff-check 全 PASS；新增阈值策略 7 个用例独立编译运行全通过。运行时 UI 测试仍受本机 test runner 限制，需在普通终端确认「从缩略图拖动框选」的实际手感。

### 3.5 2026-11-16 遗留：统一 Web 主机策略源码

复核安全遗留时发现 `RemoteImageHostPolicy`（app）与 `SafariWebExtensionHandler.WebCollectionURL`（扩展）已经漂移：扩展端缺少 `instance-data*` 主机名拦截，也没有非法字符校验，接受面比宿主更宽。已改为单一权威实现：

- 将 `RemoteImageHostPolicy.swift` 移到顶层 `Shared/`，通过工程文件的 synchronized root group 同时编入 app 与 Safari 扩展 target；扩展的 `WebCollectionURL.isSupportedRemoteURL` 只剩一层委托，不再复制规则。
- `run-static-analysis.py` 默认把 `Shared/` 纳入与扩展相同的门禁；契约测试新增默认 Roots 断言，防止以后漏扫共享安全代码。
- `SECURITY.md`、`ARCHITECTURE.md` 更新为“共享源码编译进两个 target”，不再要求手工同步。
- `RemoteImageHostPolicyTests` 补入 `instance-data`、非法字符等扩展端原先漏掉的拦截用例。
- 编译验证还发现 `MainWindowModeTests` 未标注 `@MainActor`，在默认 MainActor 隔离下产生 Swift 6 告警；已补齐标注。

验证：16 项 scanner 契约测试、静态分析（app / 扩展 / Shared）、发布门禁、bug-scan、`git diff --check` 全 PASS；`build-for-testing` EXIT=0、零错误零告警。运行时 `test-without-building` 仍在本机 150s 内 `BUILD INTERRUPTED`（exit 124），确认是测试 runner 环境限制，不是编译或用例失败；需在普通终端跑完整测试。

### 3.6 2026-11-16 设置页原生化打磨

以“贴合 macOS 原生 Settings”为唯一目标做专项收口，未改动设置项的持久化语义：

- **弹性两列栅格**：`SettingsRow` / `SettingsActionRow` / 缩略图预览从固定 292pt + 304pt 改为 `min...max` 弹性列，并让整行占满可用宽度。原先窗口缩到 680pt 下限时，内容宽度 596pt 小于两列所需的 616pt，会挤压/裁切控件；现在默认宽度下仍保持原视觉列宽，缩小时才收敛。
- **原生分组层级**：`Typography.settingsSectionTitle` 从 `caption(12pt)` 改为 `subheadline(13pt).semibold`，与行标签同光学字号但更重，符合 macOS System Settings 的分组标题。
- **移除非原生组件**：删除全仓零调用的 `PhotosSettingRadios`（自绘圆点 + tap 手势模拟单选），保留系统 `Picker` 作为唯一选择控件；同步修正两处失效注释。
- **测试债清理**：`Phase6PresentationPolicyTests` 的 12 个设置尺寸断言仍停留在上一版常量，恢复运行时测试会必败；已同步到当前值，并新增最小宽度下两列不裁切的布局契约断言。

验证：16 项契约测试、静态分析、发布门禁、bug-scan、`git diff --check` 全 PASS；`build-for-testing` EXIT=0、零错误零告警。本机 test runner 仍无法启动，设置页真实视觉需普通终端运行 `LibraryBackupSettingsUITest` 与 `Phase6VisualAndLocalizationTest` 截图确认。

### 3.7 2026-11-16 查看器 chrome 字体回归系统原生

复核“macOS 原生体验”硬约束时发现，查看器底部计数器/缩放反馈共用的
`Typography.chromeIndex` 仍是 `Font.system(size: 13, design: .rounded)`：
圆体不是 macOS Photos 的系统字形，硬编码字号也不响应 Dynamic Type。

- `chromeIndex` 改为 `Font.body.weight(.semibold).monospacedDigit()`，保持默认尺寸下
  13pt semibold 的视觉，同时跟随系统文字大小与 SF Pro 字形。
- 未使用的 `chromeFileName` 同步改为语义 `Font.body`，避免后续复用时重新引入硬编码。
- 契约测试新增「Typography token 不得使用 `design: .rounded`」「chromeIndex 必须是
  `Font.body` + `monospacedDigit()`」两条断言。
- `CONTRIBUTING.md` 新增“macOS native design language”小节，把布局、字体、控件、
  动效、可访问性五项要求固化为贡献约定。

验证：`git diff --check`、契约测试、静态/发布/缺陷门禁与 `build-for-testing` 全通过；
运行时 UI 截图仍受本机 test runner 限制，需普通终端确认。

### 3.8 2026-11-16 原生化第三轮：退役自绘弹层 / 语义色 / 智能文件夹管理

- **退役自绘 option-list 弹层**：`OptionListPopoverController`、`PopoverItemFactory`、
  `PopoverChrome`、`OptionListItem`、`PopoverStyle` 及其测试在生产中零引用，是唯一
  一处用 CALayer 高亮点选态 + 0.15s 延时关闭模拟 `NSMenu` 的实现，随 15 个文件一并删除。
  连带的 `ClosureButton`（只为已消失的 filter popover 服务）与其专属测试也删除。
  编译验证发现漏网测试 `ClosureButtonHoverTests` 仍引用该类型，已修正。
- **字体 token 收口**：删除零引用的硬编码 12pt 文字 token `captionPlus`；
  `thumbnailPreview` 更名 `thumbnailPreviewIcon`。契约测试改为「所有
  `Font.system(size:)` token 名必须以 Icon / IconLarge / Count / Chevron 结尾」，
  从根上堵住新文字 token 绕过 Dynamic Type。
- **状态色统一**：新增 `Surface.success` / `Surface.error`，Toast、导入横幅、库健康检查
  不再写 `Color.green` / `Color.orange`；契约测试禁止生产代码出现这些固定色字面量。
- **智能文件夹行补齐原生管理入口**：侧栏行新增右键「重命名 / 删除」，与相册、标签一致。
  重命名走系统 alert（`GridViewModel` 新状态 + `MainWindowDialogConfiguration` 新绑定），
  删除只移除保存的筛选条件、不动匹配照片，选中项被删后回到「全部照片」。
  新增 3 个 `SmartFolderCreateTests` 用例覆盖重命名持久化、删除重置选择与照片不受影响。
  三语言 catalog 新增 `smartFolderRename` / `renameSmartFolder` / `deleteSmartFolder`。

验证：21 项契约测试、静态分析、11 项发布门禁、bug-scan、本地化审计、`git diff --check`
全 PASS；全量 `build-for-testing` exit 0（无错误无告警）。本机 test runner 仍无法启动，
运行时 UI 需普通终端跑完整测试并确认智能文件夹右键菜单的视觉与手感。

### 3.9 2026-11-16 工具栏下方信息整合 · 第一批（未归档 / 重复项）

- **未归档工作条迁工具栏**：`PhotosMainContentView` 的 `TriageWorkspaceHeader` 退役，
  改为在持有 `@SceneStorage` 的同一视图上挂 `ToolbarItem(id: "workspace.triage")`：
  常显进度文字 + 有剩余时的「开始 / 继续整理」按钮，保留 `triageWorkspaceContinue`
  与新的 `triageWorkspaceStatus` AX identifier。
- **重复项清理条迁工具栏**：`DuplicateReviewView` 的 `ContextWorkspaceHeader` 退役，
  改为就地挂 `ToolbarItem(id: "workspace.duplicates")`：组数/照片数（或扫描中）+ 清理/取消，
  保留 `duplicateReviewCleanButton`，新增 `duplicateReviewStatus`。
- **未提升状态**：SwiftUI 工具栏项挂在状态所有者视图上即可并入窗口工具栏，因此没有把
  `triageBaselineCount` 或 `keeperByHash` / `cleanupTask` 提到父层，避免镜像状态与
  `@SceneStorage` 场景隔离被破坏。
- **死代码清理**：删除 `ContextWorkspaceHeader.swift`、`TriageWorkspaceHeader.swift`、
  `ContextWorkspaceHeaderTests.swift` 与 `PhotosChromeRhythm.workspaceBarHeight`；
  `DuplicateReviewUITest` 的 header 等高断言改为工具栏状态/按钮存在性断言。
- 内容区基线：未归档不再占 52pt，与筛选同时激活时从 92pt 降为 40pt（筛选条留待第二批）。

验证：21 项契约测试、静态分析、11 项发布门禁、bug-scan、本地化审计、`git diff --check`
全 PASS；全量 `build-for-testing` exit 0、零错误零告警。运行时 UI 仍需普通终端确认
工具栏项在窄窗下的溢出顺序。

### 3.10 2026-11-16 工具栏下方信息整合 · 第二批（筛选）

- **筛选状态常显**：`NativePhotosToolbarFilterControl` 在激活时用系统 `.badge` 显示
  `FilterState.activeCount`；保留填充图标、accent 着色与 `activeFilterBadge` 的 help/AX value，
  按钮新增 `libraryToolbarFilter` identifier。
- **明细并入 popover**：`FilterPanelView` 顶部新增「当前筛选」区，逐个 chip 复用
  `FilterState.remove(_:)`；底部提供「创建智能文件夹」。原筛选条的
  `activeFiltersClearAll` / `activeFiltersCreateSmartFolder` AX identifier 保留。
- **调用链**：`PhotosMainWindowView` → `LibraryToolbar` → `NativePhotosToolbar` →
  筛选控件 → `FilterPanelView` 传递创建智能文件夹闭包；触发后立即关闭 popover，
  避免筛选面板与新建 sheet 叠在一起。
- **死代码清理**：删除 `ActiveFiltersBar.swift`、`activeFilterChip` 与 `filterPopoverClear`
  两个失效文案及其三语条目、`PhotosChromeRhythm.compactContextBarMinimumHeight`；
  新增静态契约断言，禁止 `ActiveFiltersBar` 回到 Swift 源码。

验证：22 项契约测试（新增筛选条缺席断言）、静态分析、11 项发布门禁、bug-scan、
本地化审计、`git diff --check` 全 PASS；全量 `build-for-testing` exit 0、零错误零告警。
本机 test runner 仍不可用，角标在真实工具栏上的渲染与 popover 尺寸需在普通终端 UI 确认。

### 3.11 2026-11-16 工具栏下方信息整合 · 第三批（相簿 / 标签）

- **页面工具项**：相簿与标签页各自就地挂工具栏，含独立作用域搜索框与新建按钮；
  相簿另有排序与文件夹管理菜单（沿用原 `headerActions` 的紧凑回退）。
- **搜索标识隔离**：`ToolbarSearchField` 增加 `prompt` / `identifier` / AX label / help
  参数，默认仍为 `libraryToolbarSearch`；页面分别用 `albumOverviewSearch` 与
  `tagOverviewSearch`，不复用图库标识符，回收站「无图库搜索框」断言保持成立。
- **说明文字归位**：`ContentView+BodyContent` 的 `navigationSubtitle` 改为单一优先级：
  Viewer > 选中数 > 标签页说明；相簿/标签的窗口标题仍由 `MainWindowMode` 提供。
- **死代码清理**：`CollectionOverviewHeader.swift` 退役，仅保留布局度量的
  `CollectionOverviewLayout.swift`；新增静态契约禁止页面头部组件回归。

验证：23 项契约测试、静态分析、11 项发布门禁、bug-scan、本地化审计、`git diff --check`
全 PASS；全量 `build-for-testing` exit 0、零错误零告警。本机 test runner 仍不可用，
相簿/标签工具栏搜索的焦点与窄窗溢出需在普通终端 UI 确认。

### 3.12 2026-11-16 缩略图尺寸收口与设置页原生细节

- **尺寸区间 110–240pt**：`ThumbnailSizingPolicy.minimum` 50 → 110，`presetSizes` 移除
  越界的 50/70pt；`ThumbnailDensity` 由五档收为 small/medium/large 三档（110/200/240），
  toolbar 缩放、设置页 Picker、持久化恢复与网格渲染共用同一 clamp。`clamp` 对 NaN /
  ±Infinity 回落默认 200，对越界写入（如 20、500）吸附到边界档位。
- **退役实时预览**：删除 `ThumbnailLayoutPreview` 三格 swatch 及其装配，
  连带清理 `thumbnailPreviewIcon` / `thumbnailPreviewHeight`、`settingsThumbnailSize*`
  文案、`thumbnailSize*` 与 `thumbnailDensity{Minimum,Compact}` 死文案，9 个三语键；
  本地化条目按原格式精确删除（保持小 diff）。
- **设置页原生化细节**：
  - 次要按钮移除 `.tint(.secondary)`——把 bordered 控件文字染灰会读成「禁用」，
    交回系统默认 label 颜色。
  - 分组标题 leading padding 12 → 14，与设置行水平内边距对齐。
  - `SettingsView+Advanced` / `LibraryHealthCheckView` 全部 `.font(...)` 直接调用
    改为 `Typography` token；失败态 30pt 硬编码图标改用装饰 token `sectionIcon`，
    固定 `.orange` 改用 `Surface.warningOrange`。
- **契约加固 4 条**：设置页只能使用 Typography token、次要按钮不得 tint、实时预览符号
  不得复活、尺寸策略区间锁死为 110/240 且无越界档位。契约测试 23 → 27 项。

验证：27 项契约测试、静态分析、11 项发布门禁、bug-scan（仅 1 个既有 MED）、三语本地化
审计、`git diff --check` 全 PASS；全量 `build-for-testing` exit 0、零错误零告警。
本机 test runner 仍不可用，设置页视觉与三档 Picker 手感需普通终端 UI 确认。

### 3.13 2026-11-17 验收闭环 + ⌘± 缩放改回自然列数

- **验收闭环两次全绿**：`accept-20261117-110303`（基线收口，UI 57/57 首次全绿）与
  `accept-20261117-115924`（缩放改造后，8/8 PASS）。单测 1015/1015（1 skip）、
  UI 57/57、Release 构建与发布门禁全部通过。证据：
  [`docs/evidence/acceptance-20261117.md`](../../../../docs/evidence/acceptance-20261117.md)、
  [`docs/evidence/acceptance-20261117-zoom.md`](../../../../docs/evidence/acceptance-20261117-zoom.md)。
- **框选/滑动修复**（`8bf2cc78`、`2170e048`、`9d139e90`）：
  - 网格指针选择加固 + 删除键转发到 SwiftUI（`deleteBackward:` 转发、
    `acceptsFirstMouse`、label `hitTest -> nil`）。
  - 一次触控板滑动手势合并为一次翻页（`PhotoDetailViewModel.consumeSwipe`
    + 350ms 冷却），修复连续滑动跳图。
  - 新增 Debug-only `UITestMarqueeBridge`：DistributedNotificationCenter 接收
    归一化坐标 → app 进程内 `NSEvent` 合成 → `NSApp.sendEvent` 走真实响应链。
    背景：XCUITest `press(thenDragTo:)` 在 macOS 26 因 AX frame 重解析死局零投递，
    runner 自发 CGEvent 无注入权限。调用点必须与类型同步包 `#if DEBUG`
    （Release 编译曾因此失败，`05fb1a3a` 修复）。
- **⌘± 缩放契约改回自然列数**（`f9474741`）：zoom 只拥有缩略图尺寸，列数由
  preset 自然派生（对齐 Apple 直接操纵模型）。删除 `userZoomOwnsColumnCount` 及
  整套 pending-zoom 合并机制（requestZoom/consumeZoomColumnDelta/discardPendingZoom/
  NativePhotoGridZoomDirection/applyUserZoom*），zoom 时 `policy.reset()` 自然解析。
  修复两个真实缺口：⌘- 到底永远到不了 110pt preset 的自然最大密度；工具栏缩放与
  设置面板同档布局不一致。sidebar/窗口 resize 的列数稳定契约与 sliver 下限不变；
  `SidebarGridResizeTest` 零改动兼容。契约测试改写为
  `toolbarZoomResolvesToThePresetNaturalColumnCount`（200→110→200，列数 4→8→4）。
- **本机 runner 限制确认**：普通终端直跑 `xcodebuild test` 测试宿主秒退
  （exited with code 0 before establishing connection）；验证一律走
  `scripts/run-acceptance.sh`（该通道测试宿主正常）。`run-acceptance.sh` 结束时
  自动清理派生数据；单测总数 1019 → 1015 为删除 4 个过时 zoom 机制测试。

### 3.14 2026-11-17 缩略图离散预设扩为 5 档

- **用户拍板**：坚持离散预设，110–240pt 区间分 5 档（等差 32.5pt 取整）：
  110 / 142 / 175 / 207 / 240。`ThumbnailDensity` 由 small/medium/large 三档扩为
  extraSmall/small/medium/large/extraLarge 五档，`ThumbnailSizingPolicy.presetSizes`
  同步；`defaultSize`（⌘0 重置）由 200 改为 medium = 175。
- **图标与文案**：五档图标点阵 9→6→4→2→1（`square.grid.3x3` / `3x2` / `2x2` /
  `rectangle.grid.1x2` / `square`），新增 `thumbnailDensityExtraSmall`/`ExtraLarge`
  三语键（最小 / 最大）。
- **迁移**：`SettingsMigrationPolicy.normalizedThumbnailSize` 继续走 clamp，老用户
  200 自动吸附到 207（最近档），NaN / ±Infinity 回落 175。rawValue small/medium/large
  保持不变，新增 extraSmall/extraLarge。
- **测试同步**：`ThumbnailDensityTests` 3→5 档断言，`ThumbnailSizingPolicyTests` /
  `SettingsMigrationPolicyTests` / `UserSettingsTests` / `ContentViewModelInitTests` /
  `ContentViewModelSelectionTests` 数值同步；`ARCHITECTURE.md` §3.3 档位表校正为新五档。

### 3.15 2026-11-17 设置页表单骨架换系统 Form + Section

- **用户拍板**：专项审查 REQ-02 已定（坚持离散、5 档）；设置页原生感改造走
  「换系统 Form + Section」路线，P1 三细节（header 字重对齐系统、去滑块常驻读数、
  分段控件自适应宽）一并纳入。
- **自绘骨架 → 系统 Form**：`SettingsPane` 改为 `Form { }.formStyle(.columns)`；
  删除 `SettingsGroup` / `SettingsActionRow` / `SettingsFooterActionRow`，统一用
  `Section(title)` + `SettingsRow`（基于 `LabeledContent`，label 左、control 右由
  AppKit 对齐）。删除 17 个硬编码 pt 常量（formWidth / textColumnWidth /
  controlColumnWidth / segmentedControlWidth / sliderWidth 等），
  `SettingsLayoutMetrics` 只保留窗口尺寸 5 个 + toast 边距。
- **删除死 token**：`Typography.settingsSectionTitle`（subheadline semibold）随
  自绘 header 一并移除，Section header 交给系统样式（caption + secondary）。
- **P1 细节**：`General` / `Thumbnail` 的 segmented Picker 去掉固定 276pt 宽；
  缩略图 Slider 去掉常驻 `Text("Npt")` 读数，改 `.frame(width: 200)`。
- **契约兼容**：新骨架继续用 Typography / Spacing token，`test_settings_views_use_
  typography_tokens_only` 与 `test_settings_spacing_uses_design_tokens` 无需改动即
  通过；仅重写 `Phase6PresentationPolicyTests` 中对已删常量的断言（2 测试 → 1）。
- **验证**：契约测试 45 项 OK、静态分析 PASS、`build-for-testing` SUCCEEDED、
  `git diff --check` clean。所有 accessibilityIdentifier 保留；`SettingsWindowIsolationTest`
  只依赖窗口标识，不受 Form 结构影响。设置页真实视觉（LabeledContent 两栏对齐、
  Section header 样式、Slider 宽度）需普通终端跑 UI 截图确认。

### 3.16 2026-11-17 空格键接 Quick Look 快速预览

- **用户拍板**：交互方式原生感改造的主攻方向是「空格键 Quick Look」，动效仅清理死
  token。目标对齐 Finder / Photos 的「空格快速预览、回车完整打开」分层。
- **策略拆分**：`NativePhotoGridKeyboardActivationPolicy.shouldOpen` 拆为
  `shouldOpen`（仅 Return=36）+ `shouldQuickLook`（仅 Space=49），`isPlainActivation`
  逻辑不变（无 device-independent 修饰键才触发）。
- **QuickLookController**（新增 `Scenes/MainWindow/PhotosStyle/QuickLook/`）：
  `QLPreviewPanelDataSource/Delegate` 单例，`present(fileURLs:at:)` 展示系统面板，
  `becomesKeyOnlyIfNeeded = true`（点击主窗口即关，对齐 Finder）。`QuickLookItem`
  用文件名填 `previewItemTitle`。
- **Grid 集成**：`NativePhotoCollectionView` 新增 `onQuickLook` 回调；coordinator
  `handleQuickLook()` 按选中集的有序 IndexPath 收集 `fileURL`，起始项优先
  `selectionAnchorID ?? keyboardFocusedID ?? selectedIDs.first`。
- **列表一致性**：`PhotoListView` 的 `.onKeyPress(.space)` 改为 `quickLookSelectedPhoto`
  （单张 Quick Look），`.return` 保持 `openSelectedPhoto`。
- **动效死 token**：删除未使用的 `Animations.press`（0.05s 按压），同步
  `Phase6PresentationPolicyTests.reduceMotionDisablesSharedAnimationTokens` 断言。
- **验证**：契约测试 45 项 OK、静态分析 PASS、`build-for-testing` SUCCEEDED、
  `git diff --check` clean。`import Quartz` 与 `QLPreviewPanel` API 已通过编译；
  真实浮层视觉与「再按空格关闭」的焦点时序需普通终端 UI 实测确认。

### 3.17 2026-11-17 空格 Quick Look 三层入口统一

- **发现的缺口**：3.16 只改了 AppKit 网格 `keyDown` 与列表 `.onKeyPress` 两层。
  第三层窗口级 SwiftUI surface（`gridInputHandling` 挂在整个 content body）的
  `.onKeyPress(.space)` 仍指向 `onSpace: enterImmersiveFromSelection()` —— 焦点
  一旦离开 collection view（点过工具栏 / 空白区 / 切换视图），空格就打开 viewer，
  与 Quick Look 分层冲突。这正是「焦点不同、空格行为不同」的根源。
- **共享规则**：新增纯策略 `QuickLookSelectionResolver`（泛型、`nonisolated`），
  按显示序筛出「已选中且文件存在」的项，返回有序 `fileURLs` 与锚点起始索引；
  缺失文件被跳过时索引不错位。网格 `handleQuickLook` 与窗口级 `onSpace` 都接入，
  三层空格从此共用一套顺序规则；`onReturn` 保持打开 viewer 不变。
- **单测**：新增 `QuickLookSelectionResolverTests` 6 例（显示序、锚点、回落、
  缺文件不错位、空选中）。
- **验证**：契约 45 项 OK、静态分析 PASS、release-gate 11 项 PASS、
  `build-for-testing` SUCCEEDED、`git diff --check` clean。本机 runner 仍秒退
  （`test runner exited with code 0 before establishing connection`），需在普通
  终端跑 `scripts/run-acceptance.sh` 确认真实浮层与焦点时序。

### 3.18 2026-11-17 设置页硬编码宽度清零

- **用户拍板**：本轮只清硬编码宽度，不动 TabView 形态（macOS `Settings` scene 配
  `TabView` 是 Apple 官方标准做法，顶部标签栏本身原生；侧边栏是产品风格取舍而非缺陷）。
- **改动**：`SettingsView+Thumbnail` Slider `width:200` → `maxWidth:.infinity`；
  `SettingsView+Library` 数据路径 `width:174` / 导入路径 `maxWidth:160` → 弹性；
  `SettingsView+Advanced` 两处备份进度条 `width:90` → 弹性。至此 3.15 之后设置页残留的
  4 处固定 pt 全部交给系统自适应。
- **布局链路**：`SettingsRow` trailing HStack 补 `.frame(maxWidth:.infinity,
  alignment:.leading)`，否则 fitting HStack 会把子视图的 `maxWidth` 塌缩到最小值；
  固定项（按钮、百分比文字）加 `.fixedSize()` 防止被弹性邻居挤压。Toggle/Picker 等
  固定控件维持 leading 位置，视觉不变。
- **验证**：契约 45 项 OK、静态分析 PASS、release-gate 11 项 PASS（含 C6 SwiftUI
  View 复杂度）、`build-for-testing` SUCCEEDED、`git diff --check` clean。本机 runner
  仍秒退；弹性宽度在无 GUI 环境的实际观感需普通终端截图确认。

### 3.19 2026-11-17 Quick Look 空格键接成 toggle

- **发现的缺口**：3.16/3.17 把三处空格入口都接到 `present()`，面板已可见时再按空格
  只会 `reloadData` + 保持在前面（`becomesKeyOnlyIfNeeded = true` 下面板未必是 key
  window，空格事件仍到主窗口入口），不会关闭。`QuickLookController.dismissIfVisible()`
  定义了却没有任何调用点——Finder 的空格是 toggle（再按收起），这里少了关的一半。
- **纯策略**：新增 `QuickLookTogglePolicy.action(isPanelVisible:hasPreviewItems:)` →
  `.present / .dismiss / .ignore`。关闭优先：面板可见时一律 dismiss，即使选中集在预览
  期间被清空；不可见且有项才 present，否则 ignore（保留空选中空格无操作）。
- **controller**：新增 `toggle(fileURLs:at:)` 走策略，`dismissIfVisible()` 从此真正被调用。
  网格 / 窗口级 `onSpace` 去掉 `guard !empty`（否则空选中时空格到不了 toggle，关不掉面板），
  把空数组直接交给策略；列表 `quickLookSelectedPhoto` 同理，无选中也走 toggle。
- **不做的事**：未在关闭后手动恢复 first responder——`becomesKeyOnlyIfNeeded` 下 AppKit
  关闭面板时会把 key window / 焦点交还主窗口，手动干预属本机无法验证的副作用。
- **单测**：新增 `QuickLookTogglePolicyTests` 4 例（可见→关含空选中、不可见有项→开、
  不可见无项→忽略、四态穷举）。
- **验证**：契约 45 项 OK、静态分析 PASS、release-gate 11 项 PASS、
  `build-for-testing` SUCCEEDED、`git diff --check` clean。本机 runner 仍秒退；
  「空格弹→再按空格收起→焦点回网格」的完整时序需普通终端 UI 实测确认。

### 3.20 2026-11-18 取消空格打开预览（撤销 3.16–3.19）

- **用户拍板**：取消「按空格打开预览」。Quick Look 浮层不再由空格唤出。
- **删除的入口**：AppKit 网格 `NativePhotoCollectionView.keyDown` 的
  `shouldQuickLook` 分支与 `onQuickLook` 回调；SwiftUI 列表的 `.onKeyPress(.space)`
  与 `quickLookSelectedPhoto`；窗口级 `gridInputHandling` 的 `.onKeyPress(.space)`
  动作链（`MainWindowInputActions.space` / `MainWindowBodyActions.onSpace` 一并移除）。
- **删除的实现**：`QuickLookController`、`QuickLookTogglePolicy`、
  `QuickLookSelectionResolver` 三个文件及其两组单测。整个工程不再有 `QLPreviewPanel`
  引用，二进制里也检索不到该符号。
- **保留的行为**：回车打开查看器（`shouldOpen`），方向键导航、⌫ 删除不变；查看器内
  空格仍是「下一张」，与本次撤销无关。
- **空格改为吞掉**：`NativePhotoGridKeyboardActivationPolicy.shouldSwallow` 让网格
  消费裸空格（带 ⌘/⌃/⌥ 的除外），避免按键沿响应链走到 AppKit 后触发系统提示音。
- **可访问性文案**：`a11yOpenPhotoHint` 三语同步去掉「空格」。
- **静态契约**：`test_space_no_longer_raises_quick_look` 锁死——`QuickLook` 目录不得
  重建、生产源码不得出现 `QLPreviewPanel`、策略层不得再有 `shouldQuickLook`。
- **验证**：Release 与 `build-for-testing` 均 SUCCEEDED；契约 109 OK、静态分析 PASS、
  `0 missing production localization values`。

### 3.21 2026-12-01 远端 CI 首次全链路验证与作用域收窄

为验证 1000+ 个只在本地存在的提交，分支推送到 `Serendipity-026/ImageGallery` 并运行 GitHub Actions。过程结论：

- macOS 验证收敛成**单个 Intel job**（`Build and Test`，`runs-on: macos-26-intel`）。拆成多个 macOS job 时曾反复因 arm64 runner 容量不足被取消（`The job was not acquired by Runner of type hosted`）。
- 必须用 **macOS 26** 镜像：工程 pbxproj 是 objectVersion 77，`macos-15` 的 Xcode 16.4 打不开；`sharedBackgroundVisibility` 等 API 也只有 Xcode 26 SDK 提供。
- 单测在远端一次通过（1153 tests / 136 suites）。前提是 `ImageGallery.xctestplan` 固定 `language = zh-Hans`、`region = CN`：runner 系统语言是 en-US，而大量断言比对中文文案（先在本机用 plan 切 en/US 复现了同样的 32 处失败，再切回 zh-Hans 全过）。
- UI 测试**不放 push 门禁**：hosted runner 没有可交互桌面会话，XCUITest 快照查询超时（一次实测 17 过 / 27 败，大量 `Failed to get matching snapshots: Timed out while evaluating UI query`，单测 60–105s，整套撞 60 分钟上限）。改为 `workflow_dispatch` 的 `ui_tests=true` 手动触发；本地普通终端仍是 UI 门禁。
- 日志与证据：CI 默认只跑 4 个 Linux job + 1 个 macOS job（build + 单测），约 10 分钟内完成。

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

**2026-11-15 现状更新**：当前工作树有约 252 个未提交路径（176 修改 / 69 未跟踪 / 7 删除），主要来自 Safari 扩展、Web 图片导入、iOS 边界文档以及本轮审查修复。它们不是上述三个提交的残留，请勿 reset / clean / checkout 或按旧基线覆盖。安全模型以 `SECURITY.md` 为准，网页导入架构以 `ARCHITECTURE.md` 第 6.3 节为准。

**2026-11-30 收口更新**：此前的 220 个未提交路径已在检查点提交 `98746172`（证据 `8ca070fb`）按逻辑边界归位。之后依次完成 F1 拆 `.task` 与滞后断言 `e5953c6`、F2 契约对齐 `54d6d231`、F3 媒体 P1 `af50cae2`、F4 单版本 schema `bb7b09c`；工作树恢复 clean。完整收口顺序与剩余项见 `docs/audit/MULTIMEDIA-REFACTOR-CLOSURE-CHECKLIST-2026-11-30.md`；状态以 `git status` / `git log` 实时结果为准。

注意：如果在改造方继续开发后又出现新的未提交面，提交时必须用 pathspec 显式选择路径，不要 `git add -A`；一次性全提会把构建必需的 schema 改动与无关 WIP 混在一起。

**远端状态（2026-12-01）**：`origin` = `https://github.com/Serendipity-026/ImageGallery.git`（公开仓库，当前默认分支即 `codex/worktree-consolidated-2026-07-20`）；原 `fighter-99/ImageGalleryXcode` 保留为 `upstream`，只作历史参考，不再推送。网络需走本机代理（`git -c http.proxy=http://127.0.0.1:7890`）。

## 5. 当前架构摘要

- SwiftUI 负责 Scene、组合和主要视图；AppKit 只用于原生网格、窗口、responder chain、Finder/分享等桌面边界。
- `ContentViewModel` 是窗口级业务门面，组合 `GridViewModel`、`ImportViewModel`、设置和窗口级 navigation/lifecycle/feedback/availability 状态。
- `MainWindowMode` 统一选择 Library、Viewer、Recycle Bin 的内容、标题和工具栏。
- 原生网格已拆为 collection view、item、layout、context menu 和 support 文件；不要重新塞回单个巨型 bridge。
- SwiftData 当前只发布 V8 单版本（`ImageGalleryCurrentSchema`），migration plan 无 stage；旧开发期 store 明确不兼容（loud fail，不自动删库）。新增持久字段必须先把 V8 冻结为独立快照，再新增 V9 与唯一相邻 stage。
- 原片进入应用托管存储；重命名、导入、永久删除和恢复继续保留 journal、staging、校验和补偿事务。
- 设置页图库维护由窗口级协调器承接；视图不应重新拥有面板、备份 Task、恢复调度和退出流程。
- 新 UI 文案进入 `Copy` / `Term` 与 `Localizable.xcstrings`，不要在 View 中加入生产裸字符串。

详细边界以 [`ARCHITECTURE.md`](../../../../ARCHITECTURE.md) 为准；全面审计及历史问题见 [`docs/audit/PROJECT-SOFTWARE-ENGINEERING-AUDIT-2026-08-01.md`](../../../../docs/audit/PROJECT-SOFTWARE-ENGINEERING-AUDIT-2026-08-01.md)。该审计中的 P0/P1 多数已在后续工作区中修复，不能只读旧报告就判定问题仍存在，必须核对当前实现和主计划。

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

本机注意（2026-11-30 更正）：在无 TTY 的沙箱里直接跑 `xcodebuild test` / `test-without-building`，test runner 会在启动阶段卡住（`BUILD INTERRUPTED`），根因是 XCTest 宿主分配伪终端被拒（`Pseudo Terminal Setup Error` / `openpty: Operation not permitted`）。用 `script` 包一层并允许伪终端分配即可执行单元测试：

```bash
script -q /dev/null xcodebuild test-without-building -scheme ImageGallery \
  -destination 'platform=macOS' -derivedDataPath <全新目录> \
  OTHER_SWIFT_FLAGS="-disable-sandbox" -only-testing:ImageGalleryTests
```

UI 测试（XCUITest）仍需普通终端 / GUI 会话。编译验证同样必须注入 `OTHER_SWIFT_FLAGS="-disable-sandbox"` 并使用全新 derived data。

本机注意（2026-12-01 新增）：仓库位于 `~/Desktop`（受 macOS TCC 保护），未沙盒的 Debug 测试宿主首次读取工程文件会触发「访问桌面文件」授权弹窗；若弹窗无法显示或无人确认，`FileManager.copyItem` 会阻塞在 `open()` 上，表现为整套单测无限挂起（本机实测 15+ 分钟无进展）。**本地跑全量单测请从 `/tmp` 等非 TCC 受保护目录的 clone 运行**，或给终端完整磁盘访问权限；不要在 Desktop 工作副本上判定门禁超时是测试缺陷。

远端 CI 与本地判定的分工（2026-12-01）：push/PR 只跑 Linux 静态门禁 + macOS 单 job 的 build 与 `-only-testing:ImageGalleryTests`；UI 测试通过 `workflow_dispatch` 输入 `ui_tests=true` 手动运行，或在本机 GUI 终端执行。CI 语言由 `ImageGallery.xctestplan` 固定为 zh-Hans/CN，避免 runner 系统语言导致中文文案断言失败。

## 7. 新会话接手步骤

1. 读取本文件和主计划第 1 节，核对 §1.1 当前任务、§1.4 既有工作和 §2 对应验收条件。
2. 执行只读 `git status --short`；已有修改和未跟踪文件均视为进行中工作，不要直接清理；提交用 pathspec，不要 `git add -A`。
3. 根据用户的新请求定位最小文件集合，先阅读相邻现有组件和测试。
4. 如果请求涉及 UI，使用当前构建的签名 Debug App 做修改前/后的真实界面检查；不要只凭 SwiftUI 代码判断视觉结果。
5. 只运行与修改风险相称的定向门禁；声称完整基线时必须确实重跑完整套件。
6. 任务关闭时同步主计划、设计总册（仅稳定结论）、测试结果和必要证据，不建立第二份任务队列。

## 8. 可直接粘贴给新会话的开场提示

```text
请先阅读仓库根目录 HANDOFF.md，并以 codex/worktree-consolidated-2026-07-20 的当前提交序列为权威基线。不要 reset、checkout、clean、应用旧安全 stash 或改写用户数据。任务状态以 docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md 为唯一事实源；Phase 13、14 已关闭，当前任务见 §1.1，Phase 15–22 验收要点见 §2。NP-805 因 Developer ID / Apple 公证凭据而 Blocked，NP-1204–NP-1205、NP-1207–NP-1209 继续暂停。先只读核对 git status 和与本次请求相关的文件，再按最小范围推进。
```
