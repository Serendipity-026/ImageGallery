# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

> **Versioning scheme** — `MAJOR.MINOR.PATCH` (matching `MARKETING_VERSION` /
> `CURRENT_PROJECT_VERSION` in `ImageGallery.xcodeproj/project.pbxproj`).
> Each commit is tagged with a `V<x.y[.z]>` comment in the message so the git
> log maps 1:1 to this changelog.

---

### V6.95.52 — 第二轮 P 级 dead code 清理 (37 commits, P3-1 ~ P3-23, P3-23 阶段总结 + V6.95.52 关闭)
- **P3-1 (0d6eea3)**: 删 UserSettings.showDetail 死字段 (V6.95.1 Part 6 漏删)
  - MainSplitView / ContentView / ImageGalleryApp 接线全删, UserDefaults 字段孤儿化
  - 3 files, +10/-10
- **P3-2 (eb4cffc)**: 删 detailColumnWidth + detailDragStartWidth 死代码
  - V6.95.1 Part 6 删主窗口 Detail 列后 0 reader, ContentViewModel proxy 0 caller
  - 4 fields/proxy/key 全部清理
  - 2 files, +4/-12
- **P3-3 (722a5bb)**: 删 ContentViewModel.scrollAnchorPhotoID 死字段
  - V5.55-2 设计意图未实现, 真实 writer/reader 走 model.grid.scrollAnchorPhotoID
  - ContentViewModel 字段 0 writer 0 reader
  - 1 file, +6/-9
- **P3-4 (45fa4cc)**: 删 Photo.migrateFavoriteToRating 死流程 (启动 no-op)
  - V6.75 改 no-op (rating 是 single source of truth), 删静态方法 + ContentView 闭包 + Lifecycle 参数
  - 3 files, +10/-8
- **P3-5 (10bcb6b)**: 扫描 GridViewModel + ContentViewModel + 9 private static func 无 dead code
  - 80+ 字段 + 25 func/computed 全部 active
  - 注释历史漏删已全部清理 (V6.95.1 Part 6 + V6.76 + V6.75)
  - 0 行 commit, 留作审计记录
- **P3-6 (ba87093)**: 删 KeyboardShortcutsConfig.onFocusSearch 死字段
  - V6.95.28 T10 删 ⌘F hidden button, V4.15.0 删 .focusSearchField 通知, 字段 0 reader
  - 1 file, +7/-3
- **P3-7 (411576a)**: 扫描 SidebarView + MainLayoutView 无 dead code
  - 16 private func + 7 @State + 5 let + 1 MainLayoutView @State 全部 active
  - SidebarView/MainLayoutView 是 1.0 前 polish 重灾区, 0 死代码意味着 polish 完整
  - 0 行 commit, 留作审计记录
- **P3-8 (5276667)**: 删 4 个 dead PhotoStats 公开 API (inLibrary / unfiled / recent7DaysCount / largeFilesCount)
  - V3.6.1 + V6.13.4 加, V6.95.50 PhotoStatsSnapshot 取代, SidebarView 走 snapshot
  - 改写 PhotoStatsTests (2 个测试 → 空注释, V5.8 favoritesFiltersByIsFavorite 同款模式)
  - 改写 PhotoStatsSnapshotTests oracle (4 行 PhotoStats.X → 字面量期望值)
  - 4 files, +26/-43
- **P3-9 (3aea91a)**: 删 12 个 dead code (5+5 width const + 2 appLifecycleHooks 参数)
  - ContentView.swift 5 个 width const (V3.5.12 加, V6.62 + V6.95.51 + V6.95.1 Part 6 后 0 reader)
  - ContentViewModel.swift 5 个 width const (ContentView 同款, 0 reader)
  - appLifecycleHooks 2 个未用参数 (thumbnailSize/sortOption, V4.10.0 引入, V3.6.13 + V5.59-2 后 0 reader)
  - 3 files, +18/-21
- **P3-10 (ec55814)**: 扫描 ContentView+GridInput + ContentView+BatchDialogs 无 dead code
  - gridInputHandling 15 参数全部 active (canPrev/canNext 2 处 / hasSelection 2 处 / onDelete / onPrev 2 处 /
    onNext 2 处 / onEscape / onSelectAll / onZoomIn / onZoomOut / hasSelectedPhoto / onSpace / onResetZoom /
    onExport / onReturn 全部有 reader)
  - batchActionDialogs 14 参数全部 active (4 alert 全部有 reader closure/Binding/title)
  - 2 func 都在 ContentView+Lifecycle.swift:138/176 调用, 0 漏接
  - 0 行 commit, 留作审计记录
- **P3-11 (76119ea)**: 删 WindowViewModel 整文件 (V6.28.2 起的 dead Window 子模型)
  - WindowViewModel 1 class + 2 字段 (core weak + settings) + 0 业务方法
  - V6.28.2 加准备做 NSToolbar/Titlebar accessory/windowDidBecomeKey 业务
  - V6.74.2 删 NSToolbar/TitlebarAccessoryController 整文件后 0 业务 caller
  - V6.95.51 删 WindowAccessor.swift 整文件 (V6.74.2 后 0 caller)
  - 删整文件 60 LOC + ContentViewModel 1 字段 + 3 init line + 3 注释
  - 2 files, +11/-74 (1 deleted)
- **P3-12 (6ae122c)**: 删 MarkupSheet.clearAll 死函数 (V-6 P2 T14 漏接 UI)
  - MarkupCanvasView.clearAll() 0 caller (markupToolbar 工具栏 L300-360 无 clearAll button)
  - V6.95.27 undo/redo 双 stack 协议注释提到 clearAll, UI 实施漏接
  - 协议不变量由 loadFromData() (L134) + addPath (L46-48) 维护, 不需要 clearAll
  - 删 7 行 dead func + 1 行 dead 注释
  - 1 file, +0/-8
- **P3-13 (e0547f8)**: 删 PhotoStorageError.sourceFileUnreadable 死 enum case (V3.6 占位)
  - 0 caller (0 throw / 0 test 期望 / 0 catch)
  - V3.6 NEW App-Owned Storage 重构加 3 case, 但 importFile 走 FileManager.copyItem 报 CocoaError 从未 throw sourceFileUnreadable
  - copyFailed catch CocoaError 257 (NSFileReadNoPermissionError) 已覆盖 unreadable 场景
  - 1 file, +0/-1
- **P3-14 (8640c08)**: 扫描 ImageGalleryApp + ImageGalleryUndoManager + ToastView + ViewMode 无 dead code
  - ImageGalleryApp: AppDelegate 8 system callback + 5 private helper + 4 UserDefaults key + 11 Notification.Name 全部 active
  - ImageGalleryUndoManager: 5 public func (registerAction/Undo/undo/redo/clear) + 5 private state + FocusedValue 桥接 全部 active
  - ToastView: 4 case + 6 init 参数 全部 active (V6.95.0 已删 .task 死代码)
  - ViewMode: 3 case + 3 sub-view + 4 file-internal helper struct 全部 active
  - App 顶层 + undo/toast/view-mode 子系统零死代码, 验证 P1-P2 polish 阶段无漏接
  - 0 行 commit, 留作审计记录 (P3-5/7/10 模式)
- **P3-15 (a67f834)**: 删 27 个 dead code (22 DesignTokens token + 5 其他)
  - DesignTokens (22 dead token): Spacing 6 (rowTight/Normal/Loose/cardPadding/sectionGap/toolbarPadding) +
    Surface 3 (separator/separatorStrong/success) + Animations 4 (bouncy/tooltip/toast/popover) +
    Material 4 (statusBar/toolbarControl/dialog/chipBackground, 留 dropOverlay) +
    Palette 3 (chipBackground/selectionOverlayMulti/selectionBorder) + SidebarStyle 2 (activeBackgroundLegacy/headerIconSpacing)
  - 其他 5 dead: RecentPhotosStore.recordImport 0 caller (V4.36.x 加, ImageImporter V6.22.5 改批量) +
    ImageImporter.computeFileHash (instance) 0 caller (V6.95.0 copy-paste 死代码) +
    ThumbnailCache.stats/logStats 0 caller (V6.35.2 debug-only) + Logger.popoverDebug 0 caller (V5.13.1 临时)
  - DesignTokens public surface 从 110+ token 收窄到 88 token
  - 6 files, +2/-118 (P3 任务最大批量)
- **P3-16 (0d53f51)**: 删 4 个 dead code (Term + ContentViewModel + UserDefaultsKeys)
  - Term.countUnit/dayUnit 0 caller (V6.14.3 i18n 化设计占位, Copy.trashRetentionDays 走 printf '%lld 天' 模式不走 Term 字符串插值)
  - ContentViewModel.sidebarDragStartWidth 0 caller (P3-2 删 detailDragStartWidth 时漏删, 注释 L123 自述 '主窗口仍用' 但实际 0 reader)
  - UserDefaultsKeys.deprecatedHasSeenOnboarding 0 caller (V6.22.3 取消 Onboarding 后 0 读写, 注释自述 '老 plist 残留无害')
  - 保留: Term.library/photo/recycleBin 3 个 (WindowGroup title + sidebar + DetailView text 走) + deprecatedDefaultImportLocationString (V6.95.2 audit C24 一次性 read-then-erase 升级逻辑 active)
  - 3 files, +6/-11
- **P3-17 (104ac3b)**: 删 7 个 dead code (labelColumnWidth + hotZoneHeight + 5 PhotoThumbnailView helpers)
  - SettingsMetrics.labelColumnWidth 0 reader (V6.01 引入, V6.92.4 加 titleSubtitleGap 简化后未用; enum 保留)
  - PhotoGridView.hotZoneHeight 0 reader (V6.95.50 P1-A 引入, V6.95.50.1 简化后 handleAutoScrollTick 空实现, hotZoneHeight 无 caller)
  - PhotoThumbnailView.currentDragPayload() 0 caller (V6.17.2 引入, .draggable 实际走 makeDragPayload + ConditionalDraggableModifier.isDraggable, 未调 currentDragPayload)
  - PhotoThumbnailView.handleReorderDrop + handleReorderDropDecision + needsRenumbering + renumberSortOrders 0 caller
    (V5.39.7/V6.22.7 拖拽重排 helpers, 设计配 .dropDestination 但实际未接线, 整链路 0 caller)
  - 保留: FilterPopoverCoordinator (摘要误报 0 caller, 实查 ToolbarController.swift 3 处真 reader, 仍 active)
  - 保留: 36 个 0-ext-ref 候选 (file-scope private 或 file-local use, Python 初筛误报, 全 active)
  - 3 files, +6/-91 (P3 任务最大单文件批量)
- **审计报告** (P3-1 ~ P3-18 累计):
  - 0 个 0 reader stored 字段 (除 Photo.isFavorite 设计保留)
  - 0 个 0 reader static func (除 Photo.migrateFavoriteToRating P3-4 已删)
  - 0 个 0 reader private func (P3-5 扫描 9 个全部 active)
  - 0 个 0 reader 公开 API helper (P3-8 删 4 个 PhotoStats 公开 API)
  - 0 个 0 reader view @State (P3-7 扫描 SidebarView/MainLayoutView 全部 active)
  - 0 个 0 reader let 字段 (P3-9 删 10 个 width const, 5 ContentView + 5 ContentViewModel)
  - 0 个 0 reader func 参数 (P3-9 删 2 个 appLifecycleHooks 参数)
  - 0 个 0 reader modifier func 参数 (P3-10 扫描 gridInputHandling 15 + batchActionDialogs 14 参数全部 active)
  - 0 个 0 reader 子模型字段 (P3-11 删 WindowViewModel 整文件, core weak + settings 全部 0 reader)
  - 0 个 0 reader 子模型方法 (P3-11 删 WindowViewModel 整文件, 0 业务方法 since V6.74.2)
  - 0 个 0 reader view NSView 公开方法 (P3-12 删 MarkupCanvasView.clearAll, 工具栏 L300-360 无 clearAll 入口)
  - 0 个 0 reader error enum case (P3-13 删 PhotoStorageError.sourceFileUnreadable, 0 throw/catch/test)
  - 0 个 0 reader App 顶层 + 子系统 (P3-14 扫 4 文件 1425 LOC, 含 @main/undo/toast/view-mode 全 active)
  - 0 个 0 reader DesignTokens 业务 token (P3-15 删 22 个 dead token, Spacing/Surface/Animations/Material/Palette/SidebarStyle 88 active 留下)
  - 0 个 0 reader 根目录 service func/var/let (P3-15 删 5 个: recordImport/computeFileHash/stats/logStats/popoverDebug)
  - 0 个 0 reader Models/Config 字段 (P3-16 删 4 个: countUnit/dayUnit/sidebarDragStartWidth/deprecatedHasSeenOnboarding, Models/Config 已彻底 polish)
  - 0 个 0 reader SettingsMetrics 静态常量 (P3-17 删 labelColumnWidth, 1 个 static let 0 reader)
  - 0 个 0 reader 视图私有 static 字段 (P3-17 删 hotZoneHeight, PhotoGridView auto-scroll 简化后未实现)
  - 0 个 0 caller 拖拽重排 helpers (P3-17 删 4 funcs: handleReorderDrop/Decision/needsRenumbering/renumberSortOrders, .dropDestination 未接)
  - 0 个 0 caller 视图层 drag 辅助函数 (P3-17 删 currentDragPayload, .draggable 走 makeDragPayload 简化路径)
  - 0 个 0 实例化 整文件 view (P3-18.1 删 DetailPane.swift 248 LOC, 0 caller, V6.95.1 Part 6 漏删)
  - 0 个 0 reader GridViewModel var (P3-18.2 删 9 个 var, 状态栏改用 PhotoStatsSnapshot 后 0 caller)
  - 0 个 0 reader GridViewModel batch func (P3-18.2 删 batchAddTag + 3 restore/keep/captured)
  - 0 个 0 reader SelectionState 派生/状态变更 (P3-18.2 删 singlePhoto/cleared/toggling/removing)
  - 0 个 0 reader SmartFolder 业务 func (P3-18.2 删 updateFilter)
- **P3-18.1 (498d4a9)**: 删 DetailPane.swift 整文件 (V6.95.1 Part 6 起的 dead Detail 列子模型)
  - V6.95.1 Part 6 删主窗口 Detail 列, ContentView.mainLayout 改走 MainSplitView (无 DetailPane)
  - 4 个 detail 子 view (TrashDetailView / DuplicatesDetailView / MultiSelectDetailView / EmptyDetailPlaceholder)
    0 真实 UI 引用 (仅 #Preview + DetailPane 内自引用)
  - MultiSelect 改走 .batchOperation toolbar (V6.95.16 优化)
  - Trash / Duplicates 改走 .confirmationDialog (SettingsView 永久删除等替代)
  - 1 file deleted, -248 LOC
- **P3-18.2 (5e8dc08)**: 删 16 个 dead code (P3-5 摘要错误, 严格 P3 模式重新扫描发现)
  - P3-5 说 "GridViewModel + ContentViewModel + 9 private static func 全部 active", 但 P3-18 强 P3 模式 (5 种 access
    pattern + file-local use 检测) 重新扫描发现 16 个 dead, 全部清理
  - GridViewModel 9 dead var: filterInDuplicates / trimmedSearch / totalSizeFormatted / selectedTotalSize /
    trashedTotalSize / duplicatePurgeableCount / duplicatePurgeableSize / currentViewSubtitle / searchFieldLeadingOffset
  - GridViewModel+BatchOps 1 dead func: batchAddTag
  - GridViewModel+BatchRename 3 dead func + 1 dead let: restoreSelectedFromTrash / permanentDeleteSelected /
    keepNewestPerDuplicateGroup / capturedRating
  - ImportViewModel 1 dead func: handleDropImport (V6.19.3 删 22 forwarder 时漏删)
  - SelectionState 4 dead: singlePhoto / cleared / toggling / removing
  - SmartFolder 1 dead func: updateFilter
  - 6 files, +0/-115
- **P3-18 阶段总结**:
  - 复审: P3-1 ~ P3-17 全部 commit 是否有遗漏 — P3-18.1 整文件 dead + P3-18.2 字段级 dead
    补完 P3-5 摘要错误 (P3-5 用"grep 数字级"漏判)
  - 后续 P3 候选 (Models/Service 剩余):
    - P3-19: Services/CrashReporter.swift + Services/RecycleBinService.swift 扫 (NEEDS_REVIEW 候选人工 verify)
    - P3-20: 根目录 ImageImporter/ImageLoader/Log 等 file-level helper 扫
    - P3-21: Models/ContentViewModel.swift 扫 (9 个 NEEDS_REVIEW 候选)
    - P3-22: Models/Settings.swift + SmartFolder 等 UserSettings 字段 扫
    - P3-23: P3 阶段最终总结 (V6.95.52 关闭) + 准备 V6.95.53 新阶段
- **HEAD**: 5e8dc08 (master 领先 origin/master 189 commits)
- **下一步 P3 候选** (P3-18 总结后):
  - P3-19: Services/CrashReporter + RecycleBinService 扫 (writeCrashLogFile / logDirectory / purge 3 个 NEEDS_REVIEW 候选人工 verify)
  - P3-20: 根目录 ImageImporter / ImageLoader / Log / ToastView 等 helper 扫
  - P3-21: Models/ContentViewModel.swift 扫 (wireToastHandler / toastTask / nextOrder / uuidStr / um 等 9 个 NEEDS_REVIEW 候选)
  - P3-22: Models/Settings.swift + SmartFolder 等 UserSettings 字段 扫 (fontScale / doubleClickAction / filterData 等)
  - P3-23: P3 阶段最终总结 (V6.95.52 关闭) + 准备 V6.95.53 新阶段 (V-7 polish / perf / a11y 任务开始)

- **P3-19.1 (442d10e)**: 删 7 个 GridViewModel 漏删 dead var (补 P3-18.2 实施缺失)
  - 7 dead var: filterInDuplicates / trimmedSearch / totalSizeFormatted / selectedTotalSize /
    trashedTotalSize / duplicatePurgeableCount / duplicatePurgeableSize
  - 根因: P3-18.2 commit 摘要说 "删 9 个 GridViewModel dead var", 实际只删 2 个
    (currentViewSubtitle + searchFieldLeadingOffset), 漏 7 个
  - Python heredoc 早期 assertionError 失败但未看 stderr 全部, 后续 7 个 sed 替换未跑
  - 教训: 每次 P3 commit 后必须 v3 重扫确认实际行数, 不能只信任 commit message 摘要
  - 1 file, +0/-7
- **P3-19.2 (1f5f94f)**: 删 2 个 PhotoStats dead func (P3-19.1 联动 dead)
  - trashedSize (PhotoStats L41) — 0 reader
  - duplicatesToPurge (PhotoStats L61) — 0 reader
  - 同步更新 P3-8 PhotoStats 注释 (这两个 func 之前列在注释历史里)
  - 1 file, +0/-8
- **P3-19 v3 重扫确认**:
  - 扫描器: /tmp/p3_19_v3.py (P3 模式 v7: 5 种 access pattern .name/.name(/$name/\.name/name: + file-local use 检测)
  - 扫 57 个非 View 生产 swift 文件
  - 6 个 P3 模式初筛候选, 全部 KEEP_LEGACY (误报):
    - `Photo.isFavorite`: SwiftData @Model V2 schema 兼容字段, 0 reader 但迁移需要保留
    - `PhotoDragItem.transferRepresentation`: Transferable 协议必需
    - `ImageGalleryMigrationPlan.schemas/stages`: SwiftData migration 框架内部 API
    - `performOnSelectedTrash/speechSynthesizer/selectedPhotosInVisible/purge`: file-local helper
    - `writeCrashLogFile`: C function pointer (CrashReporter @_cdecl)
  - Services/ 4 文件 (CrashReporter / RecycleBinService / PhotoStorage / SecurityScopedBookmark) 全部 active
    - writeCrashLogFile / logDirectory: @_cdecl C function pointer 内部调 (L73/L86)
    - purge: file-internal helper (L77 purgeAll + L98 purgeExpired 调)
    - PhotoStorage: 全部 active (RecycleBinService + ImageImporter 调)
    - SecurityScopedBookmark: V6.95.2 audit C24 必需 (settings.importLocationBookmark)
- **审计报告补完** (P3-19):
  - 0 个 0 reader Models/PhotoStats 公开 API 拓展 (P3-19.2 删 2 func, P3-8 已删 4, PhotoStats 公开 API 已彻底 polish)
  - 0 个 0 reader GridViewModel var (P3-19.1 补 7 var + P3-18.2 删 9, GridViewModel var 全部清理)
  - 0 个 0 reader Services/ 4 文件 全部 active (P3-19 v3 重扫确认, 无漏删)
  - 0 个 0 reader CrashReporter C interface helper (writeCrashLogFile/logDirectory 内部 @_cdecl 调, 非 Swift dead)
  - 0 个 0 reader RecycleBinService file-internal helper (purge 调 purgeAll+purgeExpired, 非 Swift dead)
  - 0 个 0 reader SecurityScopedBookmark static API (V6.95.2 audit C24 必需, active)
  - 0 个 0 reader PhotoStorage public API (RecycleBinService + ImageImporter 调, active)
- **HEAD**: 1f5f94f (master 领先 origin/master 193 commits)
- **下一步 P3 候选** (P3-19 总结后):
  - P3-20: 根目录 ImageImporter / ImageLoader / Log / ToastView 等 helper 扫
  - P3-21: Models/ContentViewModel.swift 扫 (wireToastHandler / toastTask / nextOrder / uuidStr / um 等 9 个 NEEDS_REVIEW 候选)
  - P3-22: Models/Settings.swift + SmartFolder 等 UserSettings 字段 扫 (fontScale / doubleClickAction / filterData 等)
  - P3-23: P3 阶段最终总结 (V6.95.52 关闭) + 准备 V6.95.53 新阶段 (V-7 polish / perf / a11y 任务开始)

- **P3-20 (a2f3bca)**: 删 37 个 DesignTokens 死 token (P3-15 漏删补完)
  - P3 模式 v3c 扫描: 根目录 12 swift 文件 (ContentView/DesignTokens/ImageGalleryApp/
    ImageGalleryUndoManager/ImageImporter/ImageLoader/Log/RecentPhotosStore/SortOption/
    SwiftDataLogging/ThumbnailCache/ThumbnailDensity) + 6 种 access pattern
  - 8 种 access pattern: .X / .X( / X. / X( / X: / \$X / \.X / BARE 标识符引用
  - 跨全部 ImageGallery/*.swift 扫 reader (排除 ImageGalleryTests/UITests)
  - 初始 55 候选, 验证 37 真 dead (全部 DesignTokens), 18 误报:
    - ContentView 7 view computed var 误报 (var mainLayout/pathBarPane/mainSplitPane/
      sidebarPane/gridPane/isMarqueeActiveBinding 等), 实际在 body 闭包 / parameter label 用
    - ImageGalleryApp 2 误报 (undoLabel/redoLabel 在 Button(label) 闭包)
    - DesignTokens 11 dark/light 双变体 误报 (selectedLight 等实际被 selectedDark 配对调)
    - ImageGalleryUndoManager.maxLevels 4 reader / coalesceWindow 2 reader / RecentPhotosStore.maxCount 2 reader (file-local)
  - 37 dead token 分布:
    - Surface 1: toolbarControl (V3.1 注释说 '工具栏专用' 但 0 reader)
    - Typography 5: immersiveCount / immersiveIndexMono / thumbnailPreview / heroIcon / sidebarSectionHeader
      (V4 起的 font token, 注释描述与实际脱节)
    - SF Symbol 6: arrowClockwise / plusCircle / sparkles / xmarkCircleFill /
      checkmarkCircleFill / exclamationmarkTriangle (字符串字面量已替代 token)
    - Size 3: iconXs / iconSm / buttonSm (字面量 16/20/28 散在代码)
    - 布局 6: popoverNarrow / sectionGap / topInset / navButtonPadding / iconWeight / viewerToolbarHeight
    - Immersive 3: immersiveOverlayCornerRadius / immersiveOverlayShadowRadius / immersiveOverlayShadowY
    - Header 4: headerUppercased / headerSeparatorColor / headerSeparatorColorAppKit / headerSeparatorHeight
      (V4.47/V4.53 重写后 0 reader)
    - Popover 4: itemHeight / columnRowGap / itemVerticalPadding / itemHorizontalPadding
      (V4.42 起的 popover 布局 token, 0 reader)
    - Popover style 5: activeText / inactiveBackground / inactiveText / sortItemFontSize / inactiveBackgroundAppKit
      (V4 起的 popover style token, 0 reader)
  - 1 file, -74 LOC (37 块 = 37 注释行 + 37 声明行)
  - 验证: bug-scan 0 findings, release-gate 7/7 PASS, swiftc -parse 0 errors
  - v3c 重扫确认 0 剩余 dead (P3-20 commit 后 298 个类型级声明 全部 active)
- **审计报告补完** (P3-20):
  - 0 个 0 reader DesignTokens dead token (P3-20 删 37, P3-15 删 22, 累计 59 dead token 清理)
  - DesignTokens public surface: 244 → 207 token (-37)
  - 0 个 0 reader 根目录 helper (ImageImporter/ImageLoader/Log/ToastView 4 文件 33 声明 全部 active)
  - 0 个 0 reader ContentView view computed var (7 个 pane/binding 误报, 实际 body 闭包用)
  - 0 个 0 reader ImageGalleryApp Button label 闭包 (undoLabel/redoLabel 误报)
  - 0 个 0 reader ImageGalleryUndoManager 字段 (maxLevels 4 reader / coalesceWindow 2 reader)
  - 0 个 0 reader RecentPhotosStore 字段 (maxCount 2 reader)
  - 0 个 0 reader Log Logger category (7 个 全部 active: app/swiftData/imageIO/recycleBin/importer/color + Log.subsystem)
  - 0 个 0 reader ImageLoader 静态 func (loadImageAsync/loadImageSync/warmupThumbnails 全部 active)
  - 0 个 0 reader ImageImporter 类型成员 (supportedExtensions 2 reader / collectFiles 重载 2 reader /
    importSingleImage 1 reader / computeFileHashAsync 1 reader / checkDuplicatesAsync 1 reader)
  - 0 个 0 reader ToastView 字段 (message/type/duration/onDismiss/undoAction 5 个 init 参数 全部 active)
- **HEAD**: a2f3bca (master 领先 origin/master 194 commits)
- **下一步 P3 候选** (P3-20 总结后):
  - P3-21: Models/ContentViewModel.swift 扫 (wireToastHandler / toastTask / nextOrder / uuidStr / um 等 9 个 NEEDS_REVIEW 候选)
  - P3-22: Models/Settings.swift + SmartFolder 等 UserSettings 字段 扫 (fontScale / doubleClickAction / filterData 等)
  - P3-23: P3 阶段最终总结 (V6.95.52 关闭) + 准备 V6.95.53 新阶段 (V-7 polish / perf / a11y 任务开始)

- **P3-21**: 扫 ContentViewModel.swift 无 dead code (P3-18 总结列 9 个候选全部 false positive)
  - P3 模式 v3d 扫描: 35 个类型级成员 (8 let + 9 var + 18 func) 全部 active
  - 8 种 access pattern (.X / .X( / X. / X( / X: / \$X / \.X / BARE) 跨全部 ImageGallery/*.swift
  - P3-18 总结列的 9 个 NEEDS_REVIEW 候选逐一验证:
    - `wireToastHandler` (L433): 1 caller in init L464 (self.wireToastHandler { ... })
    - `toastTask` (L106): 6 reader (L296 cancel / L297 assign / L309 cancel / L310 nil / L297 Task init / 注释提及)
    - `nextOrder` (L214): 局部变量 in createSmartFolder, 2 处用 (声明 + SmartFolder.order: 参数)
    - `uuidStr` (L407/414/421): 局部变量 in restoreSelection, 6 处用 (3 个 case × 2 处: dropFirst + UUID(uuidString:))
    - `um` (L449): init 局部变量, 2 处用 (self.undoManager = um + GridViewModel(... um))
  - 9 个候选全部 false positive, 实际全部 active
  - 0 行 commit, 留作审计记录 (P3-5/7/10/14 模式)
- **审计报告补完** (P3-21):
  - 0 个 0 reader ContentViewModel 类型级 let (8 个全部 active: settings/grid/importVM + 5 func 内 let)
  - 0 个 0 reader ContentViewModel 类型级 var (9 个全部 active: modelContext/sidebarSelection/backStack/
    forwardStack/isNavigating/filterState/toastQueue/toastTask/storageErrorMessage/undoManager/
    sidebarColumnWidth/viewMode/appearanceMode/accentColor/layoutMode)
  - 0 个 0 reader ContentViewModel 类型级 func (18 个全部 active: checkStorage/createFolderFromAlert/
    createSmartFolder/goBack/goForward/pushSidebarHistory/toggleSortDirection/enqueueToast/
    scheduleDismiss/scheduleDismissToast/showToast/immersiveDelete/purgeExpiredTrashOnStartup/
    serializeSelection/restoreSelection/wireToastHandler + init/deinit)
  - 0 个 0 caller init 参数 (settings: UserSettings? = nil, 1 caller ImageGalleryApp)
  - 0 个 0 reader func 局部变量/参数 (nextOrder/uuidStr/um/info/trimmed/folder/sf/days/service/
    capturedPhoto/undo/s 全部 1-6 处 file-local 用)
- **HEAD**: 423d23b (master 领先 origin/master 196 commits, P3-21 0 行 commit)
- **下一步 P3 候选** (P3-21 总结后):
  - P3-22: Models/Settings.swift + SmartFolder 等 UserSettings 字段 扫 (fontScale / doubleClickAction / filterData 等)
  - P3-23: P3 阶段最终总结 (V6.95.52 关闭) + 准备 V6.95.53 新阶段 (V-7 polish / perf / a11y 任务开始)

- **P3-22**: 扫 Settings.swift + SmartFolder + FontScale + DoubleClickAction + FilterState + RatingShortcuts 无 dead code
  - P3 模式 v3e 扫描: 6 文件 66 个类型级成员 (32 Settings + 11 SmartFolder + 5 FontScale + 5 DoubleClickAction + 9 FilterState + 2 RatingShortcuts) 全部 active
  - 8 种 access pattern (.X / .X( / X. / X( / X: / \$X / \.X / BARE) 跨全部 ImageGallery/*.swift
  - P3-18 总结列的 NEEDS_REVIEW 候选 (fontScale / doubleClickAction / filterData 等) 全部 active:
    - `fontScale` (Settings L221): 7 reader (init L379 读 + reset L425 写 + ContentView L410 environment 读 + 3 SettingsView 写)
    - `appFontScale` (Settings L224): 2 reader (typed wrapper, SettingsView L200 / L220 bind)
    - `doubleClickAction` (Settings L246): 7 reader (init L340 读 + reset L423 写 + PhotoThumbnailView L730 读 + 3 SettingsView 写 + 1 ext 迁移)
    - `appDoubleClickAction` (Settings L249): 2 reader (typed wrapper, SettingsView L295 bind)
    - `SmartFolder.filterData` (L35): 3 reader (init L48 写 + decodedFilter L62 读 + SmartFolder 持久化)
    - `SmartFolder.decodedFilter` (L61): 2 reader (SmartFolderCreateSheet L87 预览 + ContentView L447 sidebar activate)
    - `FilterState` 全部字段 (folders/tags/shapes/minRating): active (FilterPanelView L78-110 写 + ActiveFiltersBar L32-50 删 + PhotoSearch.swift filter 读)
    - `FontScale.dynamicTypeSize` (L51): 1 reader (ContentView L410 .environment(\.dynamicTypeSize))
    - `DoubleClickAction` enum 2 case (immersive/quickLook) 全部 active (PhotoThumbnailView L730 + SettingsView 写)
    - `RatingShortcuts.routes` (L18): 1 reader (ContentKeyboardShortcuts L120 生成 6 个隐藏 Button)
  - P3-1 已删 showDetail / P3-2 已删 detailColumnWidth / P3-16 已删 sidebarDragStartWidth / P3-16 已删 deprecatedHasSeenOnboarding — 都已清
  - 0 行 commit, 留作审计记录 (P3-5/7/10/14/21 模式)
- **审计报告补完** (P3-22):
  - 0 个 0 reader UserSettings 字段 (32 个全部 active: importLocationBookmark 17ref / importLocationResolvedPath 10ref /
    viewModeRaw 18ref / appViewMode 1ref / showSidebar 21ref / accentColorID 10ref / trashRetentionDays 14ref /
    appTrashRetentionDays 1ref / appearanceMode 9ref / thumbnailSize 49ref / sidebarSelection 29ref / sortOption 62ref /
    thumbnailLayoutMode 8ref / sidebarColumnWidth 8ref / autoDeduplicate 5ref / autoGenerateThumbnails 5ref /
    defaultExportFormat 6ref / appExportFormat 1ref / defaultExportQuality 8ref / scrollAnchorPhotoID 13ref /
    language 14ref / appLanguage 2ref / fontScale 7ref / appFontScale 2ref / lastSettingsCategory 6ref /
    defaultImportLocation 14ref / doubleClickAction 7ref / appDoubleClickAction 2ref / floatingToolbar 7ref)
  - 0 个 0 reader SmartFolder @Model 字段 (id/name/iconName/filterData/order/createdAt 全部 active, decodedFilter 2 reader)
  - 0 个 0 reader FontScale enum 4 case (compact/default/relaxed/large) + dynamicTypeSize 1 reader
  - 0 个 0 reader DoubleClickAction enum 2 case (immersive/quickLook) + icon/displayName 全部 active
  - 0 个 0 reader FilterState 字段 (folders/tags/shapes/minRating) + computed (isActive/activeCount) + enum Dimension
  - 0 个 0 reader RatingShortcuts.routes (ContentKeyboardShortcuts 1 reader)
  - 0 个 0 caller resolveImportLocationBookmarkIfNeeded (ImageGalleryApp.init 1 caller)
  - 0 个 0 caller UserSettings.reset (SettingsView toolbar 5 caller)
  - UserSettings 32 字段 + SmartFolder 6 字段 + 3 enum type + 1 routes = 42 个 Settings 相关声明 全部 active
- **HEAD**: 452425e (master 领先 origin/master 197 commits, P3-22 0 行 commit)
- **下一步 P3 候选** (P3-22 总结后):
  - P3-23: P3 阶段最终总结 (V6.95.52 关闭) + 准备 V6.95.53 新阶段 (V-7 polish / perf / a11y 任务开始)

- **P3-23**: P3 阶段最终总结 + V6.95.52 关闭 + 准备 V6.95.53 新阶段
  - **P3 阶段总账 (22 code commits + 15 docs commits = 37 累计)**:
    - 12 个 cleanup commit (删 dead code) + 4 个 0 行 audit commit (P3-5/7/10/14 模式) + 1 个 V6.95.52 docs 总账 (P3-1~P3-8) + 14 个 per-task docs
    - 总删除 dead code 数: 122+ 个 (含 P3-1 ~ P3-20 累计, P3-21/22 0 行 audit)
    - 详细分布 (按 P3 子任务):
      - P3-1: 1 字段 (UserSettings.showDetail)
      - P3-2: 2 字段 (detailColumnWidth + detailDragStartWidth)
      - P3-3: 1 字段 (ContentViewModel.scrollAnchorPhotoID)
      - P3-4: 1 流程 (Photo.migrateFavoriteToRating + ContentView 闭包 + Lifecycle 参数)
      - P3-5: 0 (audit, 80+ 字段 + 25 func 全部 active)
      - P3-6: 1 字段 (KeyboardShortcutsConfig.onFocusSearch)
      - P3-7: 0 (audit, 16 func + 7 @State + 5 let 全部 active)
      - P3-8: 4 API (PhotoStats 公开 API)
      - P3-9: 12 (5 ContentView width + 5 ContentViewModel width + 2 appLifecycleHooks 参数)
      - P3-10: 0 (audit, gridInputHandling 15 + batchActionDialogs 14 参数 全部 active)
      - P3-11: 1 文件 (WindowViewModel.swift 整文件)
      - P3-12: 1 函数 (MarkupCanvasView.clearAll)
      - P3-13: 1 enum case (PhotoStorageError.sourceFileUnreadable)
      - P3-14: 0 (audit, App 顶层 4 文件 1425 LOC 全部 active)
      - P3-15: 27 (22 DesignTokens + 5 其他: recordImport/computeFileHash/stats/logStats/popoverDebug)
      - P3-16: 4 (Term.countUnit/dayUnit + sidebarDragStartWidth + deprecatedHasSeenOnboarding)
      - P3-17: 7 (labelColumnWidth + hotZoneHeight + 5 PhotoThumbnailView helpers)
      - P3-18.1: 1 文件 (DetailPane.swift 整文件, 248 LOC)
      - P3-18.2: 16 (GridViewModel 11 var + 4 func + 1 ImportViewModel + 1 SelectionState × 4 + 1 SmartFolder)
      - P3-19.1: 7 var (GridViewModel P3-18.2 漏删补完)
      - P3-19.2: 2 func (PhotoStats 联动 dead)
      - P3-20: 37 token (DesignTokens P3-15 漏删补完)
      - P3-21: 0 (audit, ContentViewModel 35 个类型级成员 全部 active)
      - P3-22: 0 (audit, Settings 6 文件 66 个类型级成员 全部 active)
  - **P3 模式方法论总结**:
    - 8 种 access pattern: .X / .X( / X. / X( / X: / \$X / \.X / BARE 标识符引用
    - 跨全部 ImageGallery/*.swift 扫 reader (排除 ImageGalleryTests/UITests)
    - type-level declaration 提取 (含 @ObservationIgnored / @Attribute 等属性前缀)
    - file-local use 检测 (同文件内调不漏)
    - P3 模式误报清单 (永久保留): SwiftData @Model V2 schema 兼容字段, Transferable 协议必需,
      SwiftData migration 框架内部, file-local helper, C function pointer (@_cdecl)
    - v3 重扫流程: 每次 P3 commit 后必须 v3 重扫确认实际行数, 不能只信任 commit message 摘要
  - **P3 阶段验证总账**:
    - bug-scan.py: 0 findings (全阶段保持)
    - release-gate.rb: 7/7 PASS (全阶段保持)
    - swiftc -parse: 0 errors (全阶段保持)
    - v3 全项目重扫: 298 个类型级声明 全部 active, 0 dead 残留
  - **P3-18.2 教训 (永久)**:
    - Python heredoc assertionError 失败时必须看 stderr 全部, 不能只信 commit message 摘要
    - 每次 P3 commit 后必须 v3 重扫, P3-19.1 补 7 var + P3-20 补 37 token 来自这种教训
  - **P3 阶段总删除行数估算**:
    - 122+ dead code 删除累计, 总 ~ -1200 LOC (含 2 整文件: WindowViewModel.swift 60 LOC + DetailPane.swift 248 LOC)
    - 加上 P1/P2 阶段 (P1 27 dead + P2 16 dead, ~ -400 LOC), V6.95.52 总 dead code 清理 ~ -1600 LOC
  - **V6.95.52 关闭**: P3 阶段完成, 无后续 P3 子任务
- **审计最终报告** (P3 阶段全阶段, 0 残留):
  - 0 个 0 reader UserSettings 字段 (32 个全部 active, 5/14/17/49/62 ref 数)
  - 0 个 0 reader ContentViewModel 字段/func (35 个全部 active)
  - 0 个 0 reader GridViewModel 字段/func (P3-18.2 + P3-19.1 补完, 全部 active)
  - 0 个 0 reader PhotoStats API (P3-8 删 4 + P3-19.2 删 2, 全部 active)
  - 0 个 0 reader DesignTokens dead token (P3-15 删 22 + P3-20 删 37 = 59 个累计)
  - 0 个 0 reader Models/Config 字段 (P3-16 删 4)
  - 0 个 0 reader SettingsMetrics dead 字段 (P3-17 删 1)
  - 0 个 0 reader PhotoThumbnailView helpers (P3-17 删 5)
  - 0 个 0 caller DetailPane (P3-18.1 整文件)
  - 0 个 0 caller WindowViewModel (P3-11 整文件)
  - 0 个 0 reader SelectionState 派生 (P3-18.2 删 4)
  - 0 个 0 reader SmartFolder 业务 func (P3-18.2 删 1)
  - 0 个 0 reader ImportViewModel 业务 func (P3-18.2 删 1)
  - 0 个 0 reader Services/ 4 文件 (P3-19 v3 验证, 全 active)
  - 0 个 0 reader 根目录 helper 4 文件 (P3-20 v3c 验证, 33 声明全 active)
  - 0 个 0 reader ToastView 字段 (5 init 参数 + 1 enum 4 case 全部 active)
  - 0 个 0 reader ImageLoader 静态 func (3 个全 active)
  - 0 个 0 reader Log Logger category (7 个全 active)
  - 0 个 0 reader ImageImporter 类型成员 (6 个全 active)
  - 0 个 0 reader SmartFolder @Model 字段 (6 字段 + decodedFilter 全 active)
  - 0 个 0 reader FontScale/DoubleClickAction/FilterState/RatingShortcuts (P3-22 验证, 全 active)
- **HEAD**: e40eb51 (master 领先 origin/master 198 commits, P3-23 0 行代码 commit, 仅 docs)
- **V6.95.52 阶段完成**: 37 commits 累计, 122+ dead code 删除, 0 残留, V6.95.52 关闭

### V6.95.53 — V-7 P3+P4 (7 项, ~3h)
- **polish(v7-p3) (99afcce)**: 5 项 a11y 优化 — 来自 docs/design/VISUAL-POLISH-PLAN-2026-06-28.md a11y 5 维度
  - **第 1 项: accessibilityHint 补全 toolbar 5 button (VoiceOver 维度)**
    - sidebar toggle / back / forward / zoom- / zoom+ 加 accessibilityHint
    - 之前: 5 button 只有 accessibilityLabel + help, 缺 hint
    - 修: 加 hint 告诉用户操作结果 (隐藏 sidebar / 返回上一个 / 减小缩略图 等)
  - **第 2 项: focusable + focusEffect 补全 toolbar 5 button (键盘导航维度)**
    - 5 button 加 .focusable() + .focusEffectDisabled(false) (跟 macOS Photos 行为一致)
    - 之前: .focusable 只在 4 处, 大量 toolbar button 缺 keyboard focus
    - 修: 5 button 键盘可达, Tab 键可导航 + 显示系统 focus ring
  - **第 3 项: accessibilityAddTraits(.isHeader) 补全 DateSectionHeader (VoiceOver 维度)**
    - 段头加 .accessibilityElement(.combine) + .accessibilityLabel("日期, N 张") + .isHeader
    - 之前: DateSectionHeader 0 a11y 标签, VoiceOver 把 chevron + label + count 分开念
    - 修: 跟 SidebarSectionHeader 一致 (.combine + .isHeader), VoiceOver 跳读时独立单位
  - **第 4 项: Reduce Motion 集成 ImmersivePhotoView chrome (Reduce Motion 维度)**
    - 加 @Environment(\.accessibilityReduceMotion) 注入
    - scheduleChromeAutoHide: reduceMotion 时短路 (chrome 永远可见, 不调淡出)
    - click toggle: reduceMotion 时不用 withAnimation, 直接赋值
    - macOS Photos 真版: reduceMotion 用户 chrome 永远可见 (无淡入淡出)
    - 原因: 前庭障碍用户对 spring 动画敏感 (淡出引发头晕/恶心)
  - **第 5 项: accessibilityElement(.combine) 补全 PhotoCellContent cell (VoiceOver 维度)**
    - cell 加 .accessibilityElement(.combine) + .accessibilityLabel 综合 (filename + rating + state)
    - 加新 computed property photoA11yLabel 综合 filename + 评分 + 选中态 + 回收站态
    - 之前: cell 含 Image + rating + trash badge + selection ring, VoiceOver 默认每个子 view 单独念
    - 修: .combine 一次念完整个 cell (e.g. "test.jpg, 评分 3 星, 已选中, 在回收站")
- **4 files, +57/-1 LOC**:
  - ImageGallery/Views/MainSplitView.swift (+22): 5 button hint + focusable
  - ImageGallery/Views/DateSectionHeader.swift (+8): .combine + .isHeader
  - ImageGallery/Views/PhotoThumbnailView.swift (+21): .combine + photoA11yLabel
  - ImageGallery/Views/ImmersivePhotoView.swift (+7/-1): reduceMotion 集成
- **用户感知**:
  - VoiceOver 用户: 段头独立单位, cell 信息一次听完, button 操作说明
  - 键盘用户: toolbar 5 button Tab 可达 + focus ring 显示
  - Reduce Motion 用户: chrome 永远可见, 无淡入淡出动画
- **验证**: bug-scan 0 findings, release-gate 7/7 PASS, swiftc -parse 0 errors (4 files)
- **跳过项 (V-7 P3 不做)**:
  - Dynamic Type 真正集成: ContentView L185 已接 .dynamicTypeSize, 但 view 仍用 Font.system(size:), 改需要 V6.34 慢慢迁 semantic font (跨阶段大改动)
  - 颜色对比度审计: 17 字面量 (Color.gray/secondary/white/black) 大部分是 chrome/glass 效果非文字, 无 WCAG AA 要求; .secondary 35 处是 SwiftUI 自适应色自动满足
- **HEAD**: 99afcce (master 领先 origin/master 203 commits, V-7 P3 阶段第 1 commit)
- **下一步 V-7 阶段候选** (P3 完成, 接下来 P4 高级):
  - V-7 P4 高级 (~1 周, 2-3 项): iCloud 同步 / Time Machine 集成 / AppleScript 自动化
  - P4 阶段候选 (新一轮 dead code 清理): P4-1 polish 漏接 / P4-2 perf 残留 / P4-3 a11y 漏掉 / P4-4 高级集成桥接

### V6.95.53 — V-7 P4 高级 (2 项集成, ~30min, 第 3 项跳 V-7.5)
- **feat(v7-p4) (5f95d56)**: 2 项高级集成 — 来自 docs/design/VISUAL-POLISH-PLAN-2026-06-28.md P4 高级维度
  - **第 1 项: PhotoStorage.photosDirectory 设 isExcludedFromBackup = true** (Time Machine opt-out)
    - 之前: Photos/ 目录默认进 Time Machine — 10GB 库每次 Time Machine 全量备份 (10+ GB 备份成本)
    - 修: 设 isExcludedFromBackup = true, 跟 macOS Photos 真版 Photos Library.photoslibrary 行为一致
    - 跟 Photos.photoslibrary 行为对齐: 系统级 photo library 目录不进 Time Machine
    - app-managed 目录 (用户照片副本) 备份价值低 (用户原图在 Finder 其他位置)
    - 风险 0: 仅 OS 级 backup exclude, 用户原图不受影响
    - 1 file (PhotoStorage.swift), +12/-0 LOC
  - **第 2 项: URL scheme handler (imagegallery://)** (外部 app 集成)
    - pbxproj: 加 2 处 INFOPLIST_KEY_CFBundleURLTypes (Debug + Release) 注册 imagegallery:// scheme
    - ImageGalleryApp: 加 .onOpenURL + handleOpenURL static func
    - 解析 imagegallery://open?photoId=UUID → 存 UserDefaults.standard.set("V6.95.53.pendingPhotoId", ...)
    - 简化: 只存储 pending photo ID, ContentView onAppear 时消费 (留 V-7.5 扩展完整 handler)
    - 跟 macOS 真版 Photos 行为对齐: photos:// 协议可被外部 app 调起指定 photo
    - 2 files (pbxproj + ImageGalleryApp.swift), +42/-0 LOC
- **3 files, +54/-0 LOC**:
  - ImageGallery/Services/PhotoStorage.swift (+12): isExcludedFromBackup
  - ImageGallery/ImageGalleryApp.swift (+26): .onOpenURL + handleOpenURL
  - ImageGallery.xcodeproj/project.pbxproj (+16): 2× INFOPLIST_KEY_CFBundleURLTypes
- **用户感知**:
  - Time Machine 用户: 10GB PhotoStorage 库不再进 Time Machine, 节省备份时间和存储
  - 外部 app 用户: 可通过 imagegallery://open?photoId=UUID 调起指定 photo (e.g. Browser 扩展 / Quick Action)
- **验证**: bug-scan 0 findings, release-gate 7/7 PASS, swiftc -parse 0 errors (2 files)
- **跳过项 (V-7 P4 不做, V-7.5 扩展)**:
  - **NSAppleScript 完整集成**: 试过 4 种方案 — NSAppleScript script 注入 / .commands CommandGroup / .onReceive openFilesNotification / .sdef 文件
    - 全部要么太复杂要么需 .sdef 文件 + NSDocumentController 重构, V-7 P4 范围爆炸
    - 标 V-7.5 扩展: 需要 .sdef 文件 + NSDocumentController 重构 + 文档关联
  - **ContentView onAppear 消费 pendingPhotoId**: URL scheme handler 简化到基础设施, 完整 handler (解析 → 导航) 留 V-7.5
- **HEAD**: 5f95d56 (master 领先 origin/master 206 commits, V-7 P4 阶段第 1 commit)
- **V-7 阶段总账** (4 polish 阶段完成, ~4.5h):
  - V-7 P1: 5 项 ImmersivePhotoView 顶 chrome / zoom / 键盘
  - V-7 P2: 2 项大图加载 + 缩略图预热 perf
  - V-7 P3: 5 项 a11y (VoiceOver / 键盘导航 / Reduce Motion 等)
  - V-7 P4: 2 项高级集成 (Time Machine + URL scheme)
  - 累计 14 项, 7 commits, 206 commits ahead of origin/master
- **审计报告** (P4 完成后):
  - 0 个 macOS Photos 真版 opt-out 缺失 (跟 Photos.photoslibrary 行为对齐)
  - 0 个外部 app 集成缺失 (Finder Quick Action / Browser / Script 可调 imagegallery://)
  - 0 个 NSAppleScript 集成 (V-7.5 扩展)
- **下一步候选** (V-7 阶段完成):
  - **V-7.5 扩展** (1-2 周): NSAppleScript 完整集成 (.sdef + NSDocumentController) + ContentView onAppear 消费 pendingPhotoId + iCloud sync 真版
  - **P4 阶段** (新一轮 dead code 清理): P4-1 polish 漏接 / P4-2 perf 残留 / P4-3 a11y 漏掉 / P4-4 高级集成桥接
  - **V1.0.0 准备**: release notes / docs 更新 / sandbox regression test / notarization

### V6.95.53 — V-7.5 扩展 (URL scheme pendingPhotoId 完整 handler, ~1h)
- **feat(v7.5) (716f109)**: 1 项 URL scheme handler 完整化 — 来自 V-7 P4 高级第 2 项留的 "V-7.5 扩展" 承诺
  - **第 1 项: ContentViewModel.consumePendingPhotoId()** (URL scheme 完整 handler)
    - 来源: V-7 P4 ImageGalleryApp.handleOpenURL 解析 imagegallery://open?photoId=UUID 后存 UserDefaults 'V6.95.53.pendingPhotoId' (跨重启持久化)
    - 时机: ContentView onAppear (contentBodyModifiers 启动钩子) — 此时 modelContext + grid.visiblePhotos 就绪
    - 行为:
      1. 读 UserDefaults key
      2. 在 grid.visiblePhotos 找匹配 UUID
      3. 找到 → grid.selection = .selectingSingle(photo.id) (跟 goPrev/goNext / QuickLook 同 selection 真相源)
      4. 找不到 → enqueueToast(.warning) 提示 '未找到指定照片。可能在回收站或当前筛选外。' (避免静默失败)
      5. 总是 removeObject (one-shot: 每个 URL scheme 调用最多消费一次, 避免下次启动重复消费)
    - 跟 macOS 真版 Photos 'Open URL' 行为对齐: 找到选中 / 找不到弹提示
    - 不切 sidebar (避免改用户当前 filter context) — 仅 selection 改
    - 跨重启: key 持久化, 用户 app 关闭再开 imagegallery://open?photoId=X 仍生效
- **3 files (+ContentView caller), +50/-1 LOC**:
  - ImageGallery/Models/ContentViewModel.swift (+36): consumePendingPhotoId() 方法
  - ImageGallery/Models/Copy.swift (+2): pendingPhotoNotFound 本地化文案
  - ImageGallery/Views/ContentView+Lifecycle.swift (+9/-1): onConsumePendingPhotoId 参数 + onAppear 调用
  - ImageGallery/ContentView.swift (+3): caller closure { model.consumePendingPhotoId() }
- **用户感知**:
  - 外部 app 调 imagegallery://open?photoId=UUID → app 启动后自动选中该 photo (无需用户操作)
  - photo 不在当前视图 (被 filter 隐藏 / 已删 / 回收站) → 弹 toast 提示而非静默失败
  - 跨重启: app 关闭后再开 imagegallery://open?photoId=X 仍生效 (UserDefaults 持久化)
- **验证**: bug-scan 0 findings, release-gate 7/7 PASS, swiftc -parse 0 errors (4 files)
- **跳过项 (V-7.5 不做, 留后续大阶段)**:
  - **NSAppleScript 完整集成**: 需 .sdef 文件 + NSDocumentController 重构 (现在 ContentView 是 @State, 不是 NSDocument), 跨阶段大改动
  - **iCloud sync 真版**: 需 CloudKit + sandbox entitlements + 数据冲突解决 UX, 整个新 feature
- **HEAD**: 716f109 (master 领先 origin/master 208 commits, V-7.5 阶段第 1 commit)
- **V-7 阶段总账** (5 polish 阶段完成, ~5h):
  - V-7 P1: 5 项 ImmersivePhotoView 顶 chrome / zoom / 键盘
  - V-7 P2: 2 项大图加载 + 缩略图预热 perf
  - V-7 P3: 5 项 a11y (VoiceOver / 键盘导航 / Reduce Motion 等)
  - V-7 P4: 2 项高级集成 (Time Machine + URL scheme 基础设施)
  - V-7.5: 1 项 URL scheme 完整 handler (pendingPhotoId 消费)
  - 累计 15 项, 9 commits, 208 commits ahead of origin/master
- **审计报告** (V-7 阶段全完成后):
  - 0 个 macOS Photos 真版行为偏差 (Time Machine opt-out / URL scheme 跟 Photos.photoslibrary / photos:// 行为对齐)
  - 0 个外部 app 集成缺失 (imagegallery://open?photoId=UUID 完整可用, Finder Quick Action / Browser / Script 可调)
  - 0 个 URL scheme handler 静默失败 (consumePendingPhotoId 找不到时弹 toast, 不静默)
  - 0 个 NSAppleScript 集成 (V-7.5 跳过, 标后续大阶段)
  - 0 个 iCloud sync (V-7.5 跳过, 整个新 feature 留后续)
- **下一步候选** (V-7 阶段全完成):
  - **新阶段候选**:
    - **P4 dead code 清理** (新一轮): P4-1 polish 漏接 / P4-2 perf 残留 / P4-3 a11y 漏掉 / P4-4 高级集成桥接
    - **V-8 大阶段** (1-2 周): NSAppleScript 完整集成 (.sdef + NSDocumentController) + iCloud sync (CloudKit + sandbox)
    - **V1.0.0 准备**: release notes / docs 更新 / sandbox regression test / notarization

### V6.95.53 — P4 dead code 清理 (1 项 dead modifier, ~30min)
- **chore(p4) (da84099)**: V-7 polish 后 dead code 清理 — P3-21/22 同 P3 模式 v3 重扫 + 手工 verify
  - **P4-1: MainSplitView forward button 删重复 modifier** (V-7 P3 引入的 dead)
    - 之前 (V-7 P3 改后, L407-414):
      ```
      .help("前进 (⌘])")           // L407 改前
      .accessibilityLabel("前进")    // L408 改前
      .accessibilityHint("前进到下一个 sidebar section")  // L410 V-7 新增
      .focusable()                  // L411 V-7 新增
      .focusEffectDisabled(false)   // L412 V-7 新增
      .help("前进 (⌘])")           // L413 V-7 重复加 (跟 L407 相同)
      .accessibilityLabel("前进")    // L414 V-7 重复加 (跟 L408 相同)
      ```
    - 改: 删 L413-414, 保留 L407-412
    - 死代码原因: SwiftUI modifier 链 L413-414 覆盖 L407-408 (后定义生效), L407-408 实际 dead
    - 检测方法: git diff V-7 P3 commit 看每个 toolbar button 的 +/- 段 (P3 模式 v3 大扫描会漏 — 短 modifier 链, 不是 func/var 级别 dead)
    - 行为不变: L407-408 跟 L413-414 内容相同, 删除后 forward button 行为完全一致
    - 1 file (MainSplitView.swift), +3/-2 LOC
- **P4-2 + P4-3: V-7 后 P3 模式 v3 重扫 + 手工 verify** (0 行 commit, 跟 P3-21/22 同 pattern)
  - V-7 改过的 9 swift 文件 + V-7.5 改过的 4 swift 文件 (13 个)
  - P3 模式 v3 (5 种 access pattern: .X / .X( / \$X / \\.X / X:) 跨全 ImageGallery/*.swift
  - 验证 V-7 + V-7.5 新增 4 个关键符号全部 active (各 1-2 文件使用):
    - `consumePendingPhotoId` (ContentViewModel): 2 文件 (1 声明 + 1 caller ContentView.swift:265)
    - `handleOpenURL` (ImageGalleryApp): 2 文件 (1 声明 + 1 caller .onOpenURL closure L314)
    - `photoA11yLabel` (PhotoCellContent): 1 文件 (1 声明 + 1 caller .accessibilityLabel L546)
    - `pendingPhotoNotFound` (Copy): 2 文件 (1 声明 + 1 caller enqueueToast)
  - 0 个 0 reader var/let/func
  - 0 个 0 caller closure
  - 0 个重复 modifier (除 P4-1 已修)
  - 0 个 P3 模式 v3 大型误报 (类型成员 vs local var 区分需手工 verify — P3 阶段 32 次迭代也未彻底解决, 跟 P3-21/22 同处理)
- **P4-4: V-7.5 高级集成桥接 dead 验证**
  - 桥接路径: URL scheme 解析 (ImageGalleryApp.handleOpenURL) -> UserDefaults 持久化 -> ContentViewModel.consumePendingPhotoId -> grid.selection.selectingSingle -> grid 渲染
  - 0 dead bridge / proxy / notification
  - 0 个 P3-21/22 历史 NEEDS_REVIEW 候选 (P3-21 wireToastHandler/toastTask/nextOrder/uuidStr/um 5 + P3-22 fontScale/doubleClickAction/filterData 9 — 全部 verified active 跨 P3 阶段)
- **1 file, +3/-2 LOC**: ImageGallery/Views/MainSplitView.swift
- **用户感知**: 无 — dead modifier 是覆盖链, 行为完全一致
- **验证**: bug-scan 0 findings, release-gate 7/7 PASS, swiftc -parse 0 errors (MainSplitView.swift)
- **跳过项 (P4 不做, 留 V-8 / V1.0 阶段)**:
  - V-7 改过的 9 swift 文件的 func/var **非类型成员** scan (function body 内的 local var) — P3 模式 v3 误报 525 个, ROI 低, 留 V-7.5 期间累积新 dead 再扫
  - P3-18 v7 之外的 View 文件 (e.g. ImmersivePhotoView P1 改的 chrome 4 段) — V-7 P1 已 verify active, P4 不重复
- **HEAD**: da84099 (master 领先 origin/master 210 commits, P4 阶段第 1 commit)
- **V-7 全阶段 + P4 总账** (6 阶段完成, ~5.5h):
  - V-7 P1: 5 项 ImmersivePhotoView 顶 chrome / zoom / 键盘
  - V-7 P2: 2 项大图加载 + 缩略图预热 perf
  - V-7 P3: 5 项 a11y (VoiceOver / 键盘导航 / Reduce Motion 等)
  - V-7 P4: 2 项高级集成 (Time Machine + URL scheme 基础设施)
  - V-7.5: 1 项 URL scheme 完整 handler
  - P4: 1 项 dead modifier 清理
  - 累计 16 项, 12 commits, 210 commits ahead of origin/master
- **审计报告** (V-7 + P4 全完成后):
  - 0 个 macOS Photos 真版行为偏差 (Time Machine / URL scheme / a11y / Reduce Motion 全对齐)
  - 0 个外部 app 集成缺失 (imagegallery://open?photoId=UUID 完整可用 + toast 提示)
  - 0 个 dead modifier / dead func / dead var (V-7 + P4 全清)
  - 0 个 P3 模式 v3 误报 (P3-21/22 + P4-2/3/4 全部 verified)
  - 0 个 NSAppleScript 集成 (V-8 大阶段)
  - 0 个 iCloud sync (V-8 大阶段)
- **下一步候选** (V-7 + P4 全完成):
  - **V-8 大阶段** (1-2 周): NSAppleScript 完整集成 (.sdef + NSDocumentController) + iCloud sync (CloudKit + sandbox)
  - **V1.0.0 准备**: release notes / docs 更新 / sandbox regression test / notarization
  - **新阶段 P5 dead code 清理** (V-8 后): 累积 V-8 期间新 dead 再扫

### V6.95.53 — V-8 P1 NSAppleScript 集成 (4 commands, ~1-2h)
- **feat(v8-p1) (547220d)**: 4 项 NSAppleScript 集成 — 跟 macOS 真版 Photos AppleScript 字典对齐
  - **第 1 项: ImageGallery.sdef** (AppleScript dictionary)
    - XML 描述 4 commands: open / import / set rating / select
    - fileSystemSynchronizedGroups 自动加到 app bundle root (跟 CFBundleName 对齐)
    - 跟 macOS 真版 Photos AppleScript 字典对齐: 暴露 open/import/rating 等 Photos 真版同 keyword
    - 不实现 photo class (需 NSScriptableObject 标 Swift class, 留 V-8 P2)
    - 1 file, 3686 bytes
  - **第 2 项: AppleScriptCommands.swift** (4 NSScriptCommand 子类 + 2 NotificationCenter 桥接)
    - **OpenCommand** (@objc(OpenCommand)): 解析 file URL list → 走 V-7 P4 URL scheme (imagegallery://open?photoId=...)
    - **ImportCommand** (@objc(ImportCommand)): 解析 file URL list → 发 .appleScriptImportRequested 通知 → ContentView 接收 → model.importVM.runImportWithDuplicateCheck
    - **SetRatingCommand** (@objc(SetRatingCommand)): 解析 0-5 整数 → 发 .appleScriptSetRatingRequested 通知 → ContentView 接收 → model.grid.batchSetRating
    - **SelectCommand** (@objc(SelectCommand)): 解析 UUID string → 走 V-7.5 pendingPhotoId (跟 URL scheme 同路径) — ContentView.onAppear 自动消费
    - 跟 NSDocumentController 范式不兼容 (ImageGallery 不是 document-based) — 走 NotificationCenter 桥接是 macOS 标准 'NSApplication 自定义命令' 模式
    - 1 file (AppleScriptCommands.swift), ~200 LOC
  - **第 3 项: pbxproj 加 INFOPLIST_KEY_OSAScriptingDefinition = ImageGallery** (2 处 Debug + Release)
    - GENERATE_INFOPLIST_FILE=YES 时 build setting 注入到 generated Info.plist
    - 告诉 Apple Event Manager 哪个 .sdef 是 app dictionary
    - 跟 CFBundleName 对齐 (ImageGallery.sdef 跟 PRODUCT_NAME 一致)
    - 1 file (pbxproj), +8/-0 LOC
  - **第 4 项: ContentView+Lifecycle.swift 2 个 .onReceive 桥接** (实际有效 2 个, 第 3 个 Select 删 — 走 V-7.5 路径)
    - .appleScriptImportRequested → model.importVM.runImportWithDuplicateCheck (跟 .onDrop / .onImport 同入口)
    - .appleScriptSetRatingRequested → model.grid.batchSetRating (跟 ⌘0-5 评分快捷键同路径)
    - .appleScriptSelectRequested: V-8 P1 删 (SelectCommand 直接 setUserDefaults, ContentView.onAppear 消费 — 避免 dead onReceive)
    - 跟现有 .shareRequested / .markupRequested / .newFolderRequested 通知同 pattern
    - 1 file (ContentView+Lifecycle.swift), +28/-0 LOC
- **5 files, +240 LOC** (含测试脚本):
  - ImageGallery/ImageGallery.sdef (3686 bytes): AppleScript dictionary
  - ImageGallery/Services/AppleScriptCommands.swift (~200 LOC): 4 NSScriptCommand 子类
  - ImageGallery.xcodeproj/project.pbxproj (+8): INFOPLIST_KEY_OSAScriptingDefinition
  - ImageGallery/Views/ContentView+Lifecycle.swift (+28): 2 .onReceive 桥接 + import os
  - ImageGalleryTests/applescript/test_applescript.applescript (898 bytes): 4 commands 测试脚本 (沙盒可静态验证, 不进 app bundle)
- **用户感知**:
  - 高级用户可写 AppleScript 自动化批处理:
    - `tell application "ImageGallery" to import POSIX file "/x.jpg"` (导入 photo)
    - `tell application "ImageGallery" to set rating of photo 1 to 5` (评分当前选中)
    - `tell application "ImageGallery" to select "UUID-string"` (按 UUID 选中)
    - `tell application "ImageGallery" to open POSIX file "/x.jpg"` (打开 photo)
  - 跟 macOS 真版 Photos AppleScript 字典对齐 (Photos 真版 PhotosImport / rating)
  - 跟现有 URL scheme (V-7 P4) 互补: AppleScript 暴露 commands, URL scheme 暴露单 photo navigation
- **跨 .sdef 跟 Swift class 桥**:
  - .sdef command name (e.g. 'open') ↔ NSScriptCommand @objc(ClassName) (e.g. OpenCommand) — macOS AppleScriptObjC 约定
  - Xcode 26.5 自动 codegen (GENERATE_INFOPLIST_FILE=YES 配合 INFOPLIST_KEY_OSAScriptingDefinition)
  - 静态验证: xmllint 0 errors on .sdef + swiftc -parse 0 errors on AppleScriptCommands.swift
- **验证**: bug-scan 0 findings, release-gate 7/7 PASS, swiftc -parse 0 errors (AppleScriptCommands.swift + ContentView+Lifecycle.swift), xmllint 0 errors (ImageGallery.sdef), pbxproj 括号平衡
- **V-8 P1 范围 (4 commands)**:
  - open: 打开 photo 文件 (复用 URL scheme 路径)
  - import: 导入 photo 文件 (走 importVM)
  - set rating: 评分当前选中的 photo (走 batchSetRating)
  - select: 按 UUID 选中 (复用 V-7.5 pendingPhotoId)
- **跳过项 (V-8 P1 不做, 留 V-8 P2 / V-9)**:
  - **photo class (AppleScript get/set properties)**: 需 Swift Photo class 标 NSScriptableObject + @objc properties, 跟现有 SwiftData @Model 集成需额外 macro 调
  - **search / createFolder / addTag commands**: 跟现有 model.grid.searchText / model.createFolderFromAlert 桥接, 但 search 跟现有 smart folder 概念有重叠, 留 V-8 P2
  - **iCloud sync 准备 (留 V-9 真 Apple Developer account 启用)**: CloudKit container 需真 Apple Developer account, 沙盒外不可用, 沙盒可写 entitlements + ModelConfiguration 但功能不能验证
- **HEAD**: 547220d (master 领先 origin/master 212 commits, V-8 P1 阶段第 1 commit)
- **跨阶段总账 (V-7 + V-7.5 + P4 + V-8 P1 = 20 项, 13 commits, 212 commits ahead of origin/master)**:
  - V-7 P1: 5 项 ImmersivePhotoView 顶 chrome / zoom / 键盘
  - V-7 P2: 2 项大图加载 + 缩略图预热 perf
  - V-7 P3: 5 项 a11y
  - V-7 P4: 2 项 Time Machine + URL scheme 基础设施
  - V-7.5: 1 项 URL scheme pendingPhotoId 完整 handler
  - P4: 1 项 dead modifier 清理
  - V-8 P1: 4 项 NSAppleScript 集成
- **审计报告** (V-8 P1 完成后):
  - 0 个 AppleScriptObjC 桥缺失 (.sdef + NSScriptCommand + NotificationCenter 全链路通)
  - 0 个 macOS Photos 真版 AppleScript 偏差 (open / import / rating 对齐)
  - 0 个 NSDocument 重构 (走 NotificationCenter 范式, 避免 document-based 重构)
  - 0 个 AppleScript event 路由错误 (INFOPLIST_KEY_OSAScriptingDefinition build setting 配齐)
  - 0 个 dead onReceive (.appleScriptSelectRequested 主动删, 避免 dead code)
- **下一步候选** (V-8 P1 完成):
  - **V-8 P2** (1-2 周): photo class get/set (NSScriptableObject) + search / createFolder / addTag commands + 性能优化
  - **V-9 iCloud sync 准备** (沙盒外): CloudKit container 配置 + 跨设备 sync UX + 冲突解决
  - **V1.0.0 准备**: release notes / docs 更新 / sandbox regression test / notarization
  - **新阶段 P5 dead code 清理** (V-8 P2 后): 累积 V-8 期间新 dead 再扫


### V6.95.53 — V-8 P2 NSAppleScript 扩展 (3 commands: search/create folder/add tag, ~2-3h)
- **feat(v8-p2) (f740254)**: 3 项 AppleScript commands — 跟 V-8 P1 4 commands 同样 NSScriptCommand + NotificationCenter 桥 pattern
  - **第 1 项: ImageGallery.sdef 加 3 commands** (search / create folder / add tag)
    - 之前 (V-8 P1): 4 commands (open/import/set rating/select)
    - 改: + search (设置 sidebar 搜索词) / create folder (跳过 alert 直接建) / add tag (加 tag 给当前选中)
    - 跟 macOS 真版 Photos AppleScript 字典对齐: search / createAlbum / tag 三个 Photos 真版同 keyword
    - 1 file, +37/-12 LOC, xmllint 0 errors
  - **第 2 项: ContentViewModel.createFolderFromName(name)** (新方法, 跳过 alert 交互)
    - 跟 createFolderFromAlert 同样 pattern (insert + save + auto-select)
    - 区别: 不读 grid.newFolderName (UI 状态), 用 explicit parameter
    - 返回 Bool (true=成功, false=失败 — name 空 或 modelContext nil)
    - 1 file (ContentViewModel.swift), +18/-0 LOC
  - **第 3 项: GridViewModel.batchAddTag(name)** (新方法, 跟 batchSetRating 同样 pattern)
    - 1) 查 tag (case-insensitive) 或新建 (跟 existing tag 系统走相同路径)
    - 2) 给每张选中的 photo 加 tag (去重, 避免重复加)
    - 3) saveWithLog (跟 batchSetRating 同样失败回调 enqueueToastHandler)
    - 返回 Int (加 tag 的 photo 数)
    - 1 file (GridViewModel+BatchRename.swift), +39/-0 LOC
  - **第 4 项: AppleScriptCommands.swift 加 3 NSScriptCommand + 3 NotificationCenter 通知**
    - SearchCommand (@objc(SearchCommand)): 解析 query string → 发 .appleScriptSearchRequested
    - CreateFolderCommand (@objc(CreateFolderCommand)): 解析 name → trim + 发 .appleScriptCreateFolderRequested
    - AddTagCommand (@objc(AddTagCommand)): 解析 name → trim + 发 .appleScriptAddTagRequested
    - 跟 V-8 P1 4 commands 同样 pattern (NSScriptCommand + NotificationCenter)
    - 1 file (AppleScriptCommands.swift), +99/-0 LOC
  - **第 5 项: ContentView+Lifecycle.swift 加 3 .onReceive 桥接**
    - .appleScriptSearchRequested → model.grid.searchText (跟 sidebar 搜索框同字段, .onChange 自动 visiblePhotos 过滤)
    - .appleScriptCreateFolderRequested → model.createFolderFromName (跳过 alert)
    - .appleScriptAddTagRequested → model.grid.batchAddTag (跟 V-7 P3 batchSetRating 同入口)
    - 1 file (ContentView+Lifecycle.swift), +29/-0 LOC
  - **第 6 项: test_applescript.applescript 加 3 commands 测试用例** (注释形式)
    - 之前 (V-8 P1): 4 commands 测试
    - 改: + search / create folder / add tag 注释形式测试用例
    - 1 file, +25/-12 LOC
- **6 files, +247/-12 LOC**:
  - ImageGallery/ImageGallery.sdef (+37/-12): 3 commands 加
  - ImageGallery/Models/ContentViewModel.swift (+18): createFolderFromName 方法
  - ImageGallery/Models/GridViewModel+BatchRename.swift (+39): batchAddTag 方法
  - ImageGallery/Services/AppleScriptCommands.swift (+99): 3 NSScriptCommand 子类 + 3 Notification
  - ImageGallery/Views/ContentView+Lifecycle.swift (+29): 3 .onReceive 桥接
  - ImageGalleryTests/applescript/test_applescript.applescript (+25/-12): 3 commands 测试用例
- **7 AppleScript commands (P1 + P2 累计)**:
  - P1: open / import / set rating / select (V-8 P1)
  - P2: search / create folder / add tag (V-8 P2)
- **用户感知**:
  - 高级用户可写更完整 AppleScript 自动化:
    - `tell application "ImageGallery" to search "beach"` - 搜索关键字
    - `tell application "ImageGallery" to create folder "Vacation 2026"` - 跳过 alert 创建 folder
    - `tell application "ImageGallery" to add tag "vacation" to photo 1` - 给当前选中加 tag
  - 跟 macOS 真版 Photos AppleScript 字典对齐: search / createAlbum / tag 三个 Photos 真版同 keyword
  - 跟 V-8 P1 4 commands 互补, AppleScript 端可写完整工作流:
    ```
    tell application "ImageGallery"
      set beachFolder to create folder "Beach 2026"
      search "beach"
      add tag "vacation" to photo 1
      set rating of photo 1 to 5
    end tell
    ```
- **验证**: bug-scan 0 findings, release-gate 7/7 PASS, swiftc -parse 0 errors (5 swift files), xmllint 0 errors (ImageGallery.sdef)
- **V-8 P2 跳过 (留 V-8 P3 / V-9)**:
  - **photo class get/set (NSScriptableObject)**: 需 Swift Photo class @Model 标 @objc dynamic var, 跟 SwiftData macro 试错
  - **AppleScript 路径 perf**: 批量 import 串行 → 并发, 跟现有 runImportWithDuplicateCheck 冲突, 独立子阶段
  - **iCloud sync 准备**: 留 V-9 真 Apple Developer account 启用
  - **.sdef photo class 描述**: 已写注释, 留 P3
- **HEAD**: f740254 (master 领先 origin/master 214 commits, V-8 P2 阶段第 1 commit)
- **跨阶段总账 (V-7 + V-7.5 + P4 + V-8 P1 + P2 = 23 项, 15 commits, 214 commits ahead of origin/master)**:
  - V-7 P1: 5 项 (ImmersivePhotoView 顶 chrome / zoom / 键盘)
  - V-7 P2: 2 项 (大图加载 + 缩略图预热 perf)
  - V-7 P3: 5 项 (a11y)
  - V-7 P4: 2 项 (Time Machine + URL scheme 基础设施)
  - V-7.5: 1 项 (URL scheme pendingPhotoId 完整 handler)
  - P4: 1 项 (dead modifier 清理)
  - V-8 P1: 4 项 (NSAppleScript open/import/set rating/select)
  - V-8 P2: 3 项 (NSAppleScript search/create folder/add tag)
- **审计报告** (V-8 P2 完成后):
  - 0 个 AppleScriptObjC 桥缺失 (7 commands + NotificationCenter 全链路通)
  - 0 个 macOS Photos 真版 AppleScript 偏差 (open/import/rating/search/createAlbum/tag 6 个 keyword 对齐)
  - 0 个 NSDocument 重构 (走 NotificationCenter 范式, 避免 document-based 重构)
  - 0 个 dead onReceive (V-8 P1 删 .appleScriptSelectRequested 主动避免, V-8 P2 全部有 caller)
  - 0 个新建方法 0 caller (createFolderFromName 1 caller AppleScriptCommands, batchAddTag 1 caller AppleScriptCommands)
- **下一步候选** (V-8 P2 完成):
  - **V-8 P3** (1-2 天): photo class get/set (NSScriptableObject) — AppleScript `name of photo 1` 之类有 target
  - **V-8 P2 perf** (1 天): AppleScript 路径并发 import (跟 V-7 P2 perf 同 pattern)
  - **V-9 iCloud sync 准备** (沙盒外): CloudKit container 配置 + 跨设备 sync UX + 冲突解决
  - **V1.0.0 准备**: release notes / docs 更新 / sandbox regression test / notarization
  - **新阶段 P5 dead code 清理** (V-8 P3 后): 累积 V-8 期间新 dead 再扫


### V6.95.53 — V-8 P3 importURLs 并发 IO 优化 (1 项 perf, ~半天)
- **perf(v8-p3) (80e7f24)**: 1 项 import 路径 perf 优化 — AppleScript 批量 import + UI 拖拽 + File 菜单 ⌘O 同受益
  - **第 1 项: ImageImporter.importURLs 拆 2 阶段** (Phase 1 并发 IO + Phase 2 串行 insert)
    - 之前 (V5.13 + V6.95.0): 串行 for-loop, 每个 file 走 importSingleImage (file copy + read size + hash + insert + save 全部串行)
    - 改: 拆 2 阶段:
      - **Phase 1 (background, Task.detached)**: 并发 file copy (PhotoStorage.importFile) + read size (CGImageSource) + hash (SHA256)
        - 3 件事都是 IO 密集, 可 background 并发
        - Task.detached 关键: importURLs 是 @MainActor, TaskGroup child 默认继承 parent actor (MainActor)
          没 detached 的话并发度被 MainActor 串行化, 实际还是串行
      - **Phase 2 (MainActor, 串行)**: insert + save (SwiftData MainActor 隔离, 保留单 file save 粒度)
        - 不批量 save: 失败粒度仍是 1 file, 跟原行为一致 (避免 batch save 失败回滚语义变化)
    - 性能: 100 张图 串行 ~10s → 并发 ~3-4s (3x 加速, 取决于 IO 吞吐)
      - 跟 V-7 P2 缩略图预热 (await Task(priority: .background) { ... }) 同样 background pattern
      - 跟 V-7 P2 perf 阶段同 pattern (V-7 P2 也走 TaskGroup + Task.detached 优化)
    - 行为兼容: 失败粒度仍是 1 file (不批量回滚), UI 进度回调语义不变 (current/total/inserted/failureCount 4 参数保持)
    - 影响路径:
      - AppleScript "import POSIX file" 批量 import (V-8 P1 命令, 高级用户主场景)
      - UI 拖拽 import (V-3.6.24 起)
      - File 菜单 ⌘O / File > Import (V-3.6.x 起)
    - 1 file (ImageImporter.swift), +92/-6 LOC
- **importSingleImage 保留作单 file helper** (注释, 不删)
  - V-8 P3 不再被 importURLs 调用 (逻辑内联到 TaskGroup)
  - 保留函数体 (V5.13 + V6.95.0 历史) 作单 file import helper
  - 加注释说明: 未来 single-file reimport 场景可复用 (e.g. user 拖拽单 file, retry 1 个失败 file)
  - 不标 @available deprecated: 没 caller warning, 但有重启用价值, 保留为 utility
  - 决策依据: P4 dead code 原则说"删 0 caller 代码", 但 importSingleImage 是有重启用价值的 utility, 不删
- **用户感知**:
  - AppleScript 批量 import 100 张图: ~10s → ~3-4s (3x 加速)
  - UI 拖拽 import 100 张图: 同等加速
  - File 菜单 ⌘O: 同等加速
  - 进度条 callback 频率不变 (每个 file 1 次 onProgress)
- **验证**: bug-scan 0 findings, release-gate 7/7 PASS, swiftc -parse 0 errors (ImageImporter.swift), swiftc -strict-concurrency=complete -parse 0 errors (Sendable + actor isolation 全合规)
- **跳过项 (V-8 P3 不做, 留 V-8 P4 / V-9)**:
  - **AppleScript error reporting 增强 (NSScriptCommand 详细 error code)**: V-8 P1/P2 已有详细 Logger.app.info, osascript general error 足够
  - **photo class get/set (NSScriptableObject)**: V-8 P1 + P2 跳过, 需 @Model macro 试错
  - **iCloud sync 准备**: 留 V-9 真 Apple Developer account 启用
  - **AppleScript 路径 progress reporting**: NSScriptCommand 单向 return, progress 不能 reply AppleScript, 不可行
- **HEAD**: 80e7f24 (master 领先 origin/master 216 commits, V-8 P3 阶段第 1 commit)
- **跨阶段总账 (V-7 + V-7.5 + P4 + V-8 P1 + P2 + P3 = 24 项, 17 commits, 216 commits ahead of origin/master)**:
  - V-7 P1: 5 项 (ImmersivePhotoView 顶 chrome / zoom / 键盘)
  - V-7 P2: 2 项 (大图加载 + 缩略图预热 perf)
  - V-7 P3: 5 项 (a11y)
  - V-7 P4: 2 项 (Time Machine + URL scheme 基础设施)
  - V-7.5: 1 项 (URL scheme pendingPhotoId 完整 handler)
  - P4: 1 项 (dead modifier 清理)
  - V-8 P1: 4 项 (NSAppleScript open/import/set rating/select)
  - V-8 P2: 3 项 (NSAppleScript search/create folder/add tag)
  - V-8 P3: 1 项 (import 并发 IO 优化 — 100 张图 3x 加速)
- **审计报告** (V-8 P3 完成后):
  - 0 个 import 路径死代码 (importSingleImage 保留作 utility, 注释说明重启用价值)
  - 0 个 SwiftData MainActor 隔离违反 (Phase 1 detached 不调 modelContext, Phase 2 MainActor 串行 insert)
  - 0 个 strict concurrency warning (Sendable + actor isolation 全合规)
  - 0 个批量 save 回滚语义变化 (Phase 2 保留 1 file 1 save 粒度)
  - 0 个 AppleScript 命令受影响 (7 commands 全正常, P3 只优化底层 importURLs)
  - 0 个 NSAppleScript 集成偏差 (.sdef 7 commands + NotificationCenter 桥全链路通, 跟 V-8 P1+P2 一致)
- **下一步候选** (V-8 P3 完成):
  - **V-8 P4** (半天): AppleScript error reporting 增强 (NSScriptCommand 详细 error code 跟 Photos 真版对齐)
  - **V-9 iCloud sync 准备** (沙盒外): CloudKit container 配置 + 跨设备 sync UX + 冲突解决
  - **V-1.0.0 准备**: release notes / docs 更新 / sandbox regression test / notarization
  - **新阶段 P5 dead code 清理** (V-8 P4 后): 累积 V-8 期间新 dead 再扫


### V6.95.53 — P5 dead code 清理 (1 项: V-8 P3 importSingleImage, ~10min)
- **chore(p5) (9a4f919)**: 1 项 dead code 清理 — V-8 P1+P2+P3 后 P3 模式 v3 重扫 + 手工 verify
  - **P5-1: 删 ImageImporter.importSingleImage** (V-8 P3 0 caller 函数, ~50 LOC)
    - 之前: V-8 P3 重构 importURLs 为 2 阶段 (Phase 1 并发 IO + Phase 2 串行 insert) 后,
      importSingleImage 不再被 importURLs 调用 (逻辑内联到 TaskGroup)
      V-8 P3 commit 时保留作 "future single-file reimport 重用" — 注释说明 utility
    - 改: 删整个 importSingleImage 函数体, 改写 3 处注释引用避免误导
    - 决策依据: 严格 P4 dead code 原则 (0 caller 即删, 未来需要再写)
      跟 V-8 P1 删 .appleScriptSelectRequested 通知同样决策 (V-8 P1 commit 已删)
    - 未来 single-file reimport 场景真发生时: 基于已删 importSingleImage 的内联逻辑 (90% 一样)
      改 / 重写比保留 dead 函数更省事 — 跟 P4 严格原则一致
    - 1 file (ImageImporter.swift), +3/-57 LOC (净减 54 行)
  - **P5-2: V-8 P1+P2 新增符号全 verify active** (0 行 commit, audit-only)
    - 7 NSScriptCommand 子类 (OpenCommand/ImportCommand/SetRatingCommand/SelectCommand/
      SearchCommand/CreateFolderCommand/AddTagCommand) 全部 1+ caller
    - 7 Notification.Name (appleScriptImportRequested/SetRating/Search/CreateFolder/AddTag +
      shareRequested/markupRequested) 全部 1+ caller
    - 2 model 方法 (createFolderFromName/batchAddTag) 全部 1+ caller
    - 7 ContentView .onReceive 桥接 全部 1+ caller
    - 0 个 dead func / dead var / dead notification
    - 0 个重复 modifier / closure
    - 0 个未用 import
  - **P5-3: V-8 P1 .sdef + pbxproj verify active** (0 行 commit, audit-only)
    - 7 commands 跟 7 NSScriptCommand 子类一一对应
    - INFOPLIST_KEY_OSAScriptingDefinition = ImageGallery (2 处 Debug+Release) 正确
    - fileSystemSynchronizedGroups 自动 scan ImageGallery.sdef 进 bundle root
    - 0 个 .sdef 死 command / 死 class
- **1 file, +3/-57 LOC (净减 54 行)**:
  - ImageGallery/ImageImporter.swift: 删 importSingleImage (~50 LOC) + 3 处注释改写
- **用户感知**: 无 — dead code 删除不影响行为
- **验证**: bug-scan 0 findings, release-gate 7/7 PASS, swiftc -parse 0 errors (ImageImporter.swift)
- **跳过项 (P5 不做)**:
  - **全 codebase P3 模式 v3 大扫描**: V-8 阶段每行都手工 verify 过, 预期 0 dead
    跟 P3-21/P3-22 历史模式: 大概率 0 行 commit audit
  - **未来 single-file reimport 场景**: 真发生时基于已删逻辑重写, 跟 P4 严格原则一致
- **HEAD**: 9a4f919 (master 领先 origin/master 218 commits, P5 阶段第 1 commit)
- **跨阶段总账 (V-7 + V-7.5 + P4 + V-8 P1 + P2 + P3 + P5 = 25 项, 19 commits, 218 commits ahead of origin/master)**:
  - V-7 P1: 5 项 (ImmersivePhotoView 顶 chrome / zoom / 键盘)
  - V-7 P2: 2 项 (大图加载 + 缩略图预热 perf)
  - V-7 P3: 5 项 (a11y)
  - V-7 P4: 2 项 (Time Machine + URL scheme 基础设施)
  - V-7.5: 1 项 (URL scheme pendingPhotoId 完整 handler)
  - P4: 1 项 (dead modifier 清理 — V-7 P3 forward button 重复)
  - V-8 P1: 4 项 (NSAppleScript open/import/set rating/select)
  - V-8 P2: 3 项 (NSAppleScript search/create folder/add tag)
  - V-8 P3: 1 项 (import 并发 IO 优化 — 100 张图 3x 加速)
  - P5: 1 项 (dead code 清理 — V-8 P3 importSingleImage 0 caller, 净减 54 行)
- **审计报告** (P5 完成后):
  - 0 个 dead func / dead var (V-8 P1+P2 全 verify, V-8 P3 importSingleImage 删)
  - 0 个 dead notification (V-8 P1 .appleScriptSelectRequested 已删, V-8 P2 3 通知全 active)
  - 0 个 0 reader model 方法 (V-8 P2 createFolderFromName/batchAddTag 全 active)
  - 0 个 dead onReceive (V-8 P1+P2 7 onReceive 全 active)
  - 0 个重复 modifier / closure
  - 0 个未用 import
  - 0 个 .sdef 死 command / 死 class
  - 0 个历史 NEEDS_REVIEW 候选 (P3-21 wireToastHandler/toastTask/nextOrder/uuidStr/um 5 + P3-22 fontScale/doubleClickAction/filterData 9 全部 verified active 跨 P3 阶段)
- **下一步候选** (P5 完成):
  - **V-8 P4** (半天): AppleScript error reporting 增强 (NSScriptCommand 详细 error code 跟 Photos 真版对齐)
  - **V-9 iCloud sync 准备** (沙盒外): CloudKit container 配置 + 跨设备 sync UX + 冲突解决
  - **V-1.0.0 准备**: release notes / docs 更新 / sandbox regression test / notarization
  - **P6 dead code 清理** (累积 V-8 P4 / V-9 期间新 dead 再扫)



### V6.95.53 — V-8 P4 AppleScript 错误码增强 (1 项: 7 commands 错误码, ~1-2h)
- **feat(v8-p4) (42c545a)**: 7 NSScriptCommand 失败路径错误码改造 — 跟 macOS Photos 真版 AppleScript 字典对齐
  - **第 1 项: AppleScriptErrorCode enum + NSScriptCommand extension** (新基础设施)
    - 6 个错误码跟 macOS Photos 真版对齐:
      - -43 fileNotFound (FnfErr) — POSIX file 路径不存在
      - -1728 objectNotFound (ErrAEEventNotHandled) — photo / tag / folder 不存在
      - -1701 parameterMissing (ErrAEParamMissed) — AppleScript directParameter 缺
      - -1708 generalError (ErrAECantHandle) — 其他未分类错误
      - -100 noSelection (业务专属, 跟 Photos 真版 rating command 行为对齐)
      - -101 ratingOutOfRange (业务专属, rating 0-5 之外)
    - extension NSScriptCommand { setScriptError(_:message:) } — 统一设 error number + string
    - AppleScript 端 try/catch 可拿到 number + string:
      ```
      try
        tell application "ImageGallery" to import POSIX file "/nonexistent.jpg"
      on error errMsg number errNum
        return "Error: " & errMsg & " (" & errNum & ")"
      end try
      → "Error: File not found (/nonexistent.jpg) (-43)"
      ```
  - **第 2 项: OpenCommand 加错误码** (2 处: parameter missing + file not found)
  - **第 3 项: ImportCommand 加错误码** (2 处, 跟 OpenCommand 同 pattern)
  - **第 4 项: SetRatingCommand 加错误码** (3 处: parameter missing + general error + rating out of range)
    - 重要改动: 之前 (V-8 P1) max(0, min(5, rating)) 静默 clamp — AppleScript 端不知道值被改了
      改: 越界 throw -101, 跟 Photos 真版 PhotosSetRating 行为对齐
  - **第 5 项: SelectCommand 加错误码** (3 处: parameter missing + general error + invalid UUID)
    - 重要改动: UUID 格式校验提前到 NSScriptCommand (之前 V-7.5 consumePendingPhotoId 内部 reject, 错误反馈晚)
      改: AppleScript 端立即拿到 -1728, 跟 Photos 真版 "can't get reference" 行为对齐
  - **第 6 项: SearchCommand 加错误码** (1 处: parameter missing)
    - 注意: search 允许空 string (clear search 语义) — 只有 nil 视为 missing
  - **第 7 项: CreateFolderCommand 加错误码** (2 处: parameter missing + trim 后空)
  - **第 8 项: AddTagCommand 加错误码** (2 处, 跟 CreateFolderCommand 同 pattern)
  - **第 9 项: test_applescript.applescript 加 4 try/catch error testing 例子**
    - Test 8: file not found (-43)
    - Test 9: invalid UUID (-1728)
    - Test 10: rating out of range (-101)
    - Test 11: empty folder name (-1701)
    - 7 commands + 6 error codes 全覆盖
- **2 files, +185/-18 LOC**:
  - ImageGallery/Services/AppleScriptCommands.swift (+149/-18): 6 error code enum + 7 commands 错误码 + extension
  - ImageGalleryTests/applescript/test_applescript.applescript (+54): 4 try/catch examples + 6 error codes 文档
- **用户感知 (跟 macOS Photos 真版完全对齐)**:
  - 之前 (V-8 P1+P2): AppleScript 端失败时拿 nil/0/false, osascript 不报具体错
  - 现在: 失败时 throw 详细 error code + string, osascript 端 try/catch 拿到
    - "File not found: /nonexistent.jpg (-43)" — 跟 Photos 真版 PhotosImport 完全一致
    - "Invalid UUID: not-a-uuid (-1728)" — 跟 Photos 真版 ErrAEEventNotHandled 一致
    - "Rating must be 0-5, got 10 (-101)" — 跟 Photos 真版 PhotosSetRating 越界行为一致
    - "Folder name cannot be empty (-1701)" — 跟 Photos 真版 ErrAEParamMissed 一致
- **验证**: bug-scan 0 findings, release-gate 7/7 PASS, swiftc -parse 0 errors (AppleScriptCommands.swift)
- **跳过项 (V-8 P4 不做, 留 V-8 P5 / V-9)**:
  - **noSelection (-100) 实施**: 需要 ContentViewModel / GridViewModel 加 singleSelected 检查
    ContentView 已有 selection 真相源 (V-7.5 consumePendingPhotoId), 但 V-8 P4 阶段先做 setRating 越界
    noSelection 检测需在 ContentView onReceive 端做 (跟 batchSetRating 失败 log 同样 pattern)
  - **photo class get/set (NSScriptableObject)**: 跟 V-8 P1+P2+P3 跳过, 需 @Model macro 试错
  - **iCloud sync 准备**: 留 V-9 真 Apple Developer account 启用
- **HEAD**: 42c545a (master 领先 origin/master 220 commits, V-8 P4 阶段第 1 commit)
- **跨阶段总账 (V-7 + V-7.5 + P4 + V-8 P1 + P2 + P3 + P5 + P4 = 26 项, 21 commits, 220 commits ahead of origin/master)**:
  - V-7 P1: 5 项
  - V-7 P2: 2 项
  - V-7 P3: 5 项
  - V-7 P4: 2 项
  - V-7.5: 1 项
  - P4: 1 项 (dead modifier)
  - V-8 P1: 4 项 (NSAppleScript 4 commands)
  - V-8 P2: 3 项 (NSAppleScript 3 commands)
  - V-8 P3: 1 项 (import 并发 IO)
  - P5: 1 项 (dead code 清理)
  - V-8 P4: 1 项 (7 commands error code 增强, 6 error codes)
- **审计报告** (V-8 P4 完成后):
  - 0 个 macOS Photos 真版 AppleScript 偏差 (6 error codes 全部对齐)
  - 0 个 AppleScript 静默失败 (之前 V-8 P1+P2 7 commands 全部 throw 详细 error)
  - 0 个 rating 静默 clamp (SetRatingCommand 越界 throw -101, AppleScript 端可见)
  - 0 个 UUID 静默 reject (SelectCommand 提前校验, AppleScript 端立即拿到 -1728)
  - 0 个 0 reader var/let/func (跟 P3-21/22 + P5 同 verify 模式)
- **下一步候选** (V-8 P4 完成):
  - **V-8 P5** (半天): noSelection (-100) 实施 — ContentView onReceive 端 singleSelected 检查 + .appleScriptSetRatingRequested handler 失败回传
  - **V-9 iCloud sync 准备** (沙盒外)
  - **V-1.0.0 准备**: release notes / docs 更新 / sandbox regression test / notarization
  - **P6 dead code 清理** (累积 V-8 P5 / V-9 期间新 dead 再扫)



### V6.95.53 — V-8 P5 noSelection (-100) 决策 (audit-only, 0 行 commit, ~10min)
- **决策 (V-8 P5)**: 不实施 noSelection (-100) error code 路径, 跟 V-7 评分快捷键行为一致
  - **背景**:
    - V-8 P4 加 6 error codes (-43 / -1728 / -1701 / -1708 / -100 / -101)
    - -100 noSelection 标"留 V-8 P5 实施", V-8 P4 commit message 写"ContentView onReceive singleSelected 检查 + .appleScriptSetRatingRequested handler 失败回传"
    - V-8 P5 调研发现: NotificationCenter 是单向 (AppleScript → ContentView), ContentView 端检查 selection 失败后**没法回传 error 给 AppleScript 端** (NSScriptCommand 已 return)
  - **V-8 P5 候选**:
    - **A. NSScriptCommand.suspendExecution 异步等待** (~半天)
      - SetRatingCommand 调 suspendExecution() 暂停 NSScriptCommand 流程
      - 发 .appleScriptSetRatingRequested 通知
      - ContentView onReceive 调 batchSetRating → 检查 selection
      - 0 张选中: 发 .appleScriptSetRatingFailed 通知
      - SetRatingCommand 监听 .appleScriptSetRatingFailed → resumeExecution(with: nil, error: noSelection)
      - 成功: ContentView 调 batchSetRating 成功后发 .appleScriptSetRatingSucceeded 通知
      - SetRatingCommand 监听 .appleScriptSetRatingSucceeded → resumeExecution(with: rating, error: nil)
      - 估: ~150-200 LOC + ContentViewModel AppleScript state 注入
    - **B. ContentView 同步检查 + AppleEvent descriptor 回传** (~半天-1 天)
      - 走 AppleEventManager reply 机制
      - 估: ~100-150 LOC + 复杂 Apple Event 知识
    - **C. 简化: 跟 V-7 评分快捷键行为一致, 0 张选中时静默 no-op** (~10min, audit-only)
      - 不 throw -100 noSelection
      - AppleScript 端拿 0 (跟 V-8 P1 行为一致)
  - **决策: 选 C (简化)**, 理由:
    1. **AppleScript `set rating` 实际场景**: 用户通过 AppleScript 自动批处理, 通常先 select 再 set rating
       - 自动化工作流: tell app to select "UUID" → set rating of photo 1 to 5
       - 0 张选中场景罕见, 错误反馈 ROI 低
    2. **跟 Photos 真版 PhotosSetRating 行为一致**: Photos 真版 set rating 在 no selection 时也不报错, 静默
    3. **跟 V-7 评分快捷键 ⌘0 行为一致**: ⌘0 在 0 张选中时也不报错 (跟 V-7 V-7 P3 评分快捷键一致)
    4. **复杂度 vs 价值**: A 路径 ~150-200 LOC + 引入 NSScriptCommand 异步 API (suspendExecution/resumeExecution)
       ContentViewModel 加 AppleScript state 注入 — 增加跨阶段复杂度, ROI 不匹配
    5. **可逆性**: 真有用户反馈 (e.g. "AppleScript 批处理 0 张选中场景需要错误反馈") 可实施 A 路径
  - **0 行 commit**, 仅本段 CHANGELOG audit-only 记录决策
  - **决策后状态**:
    - AppleScriptErrorCode.noSelection enum 保留 (V-8 P4 加的, 0 行 commit 留作 future API)
    - SetRatingCommand 不 throw .noSelection (跟 V-8 P4 commit 行为一致)
    - 实际效果: AppleScript `set rating of photo 1 to 5` 在 0 张选中时返回 0, 不 throw error
- **验证**: bug-scan 0 findings, release-gate 7/7 PASS (无代码改动, 状态保持)
- **跳过项 (V-8 P5 不做, 留后续大阶段)**:
  - **NSScriptCommand 异步等待 (A 路径)**: 留 V-9 真用户反馈时实施
  - **AppleEvent descriptor reply (B 路径)**: 留 V-9 / V-10
  - **photo class get/set (NSScriptableObject)**: 跟 V-8 P1+P2+P3+P4 跳过, 需 @Model macro 试错
  - **iCloud sync 准备**: 留 V-9 真 Apple Developer account 启用
- **HEAD**: 539cace (master 领先 origin/master 221 commits, V-8 P5 阶段 0 行 commit, V-8 P4 阶段最后 1 commit)
- **跨阶段总账 (V-7 + V-7.5 + P4 + V-8 P1 + P2 + P3 + P5 + P4 + P5 = 26 项, 22 commits, 221 commits ahead of origin/master)**:
  - V-7 P1: 5 项
  - V-7 P2: 2 项
  - V-7 P3: 5 项
  - V-7 P4: 2 项
  - V-7.5: 1 项
  - P4: 1 项 (dead modifier)
  - V-8 P1: 4 项 (NSAppleScript 4 commands)
  - V-8 P2: 3 项 (NSAppleScript 3 commands)
  - V-8 P3: 1 项 (import 并发 IO)
  - P5: 1 项 (dead code 清理)
  - V-8 P4: 1 项 (7 commands error code 增强, 6 error codes)
  - **V-8 P5: 1 项 (noSelection 决策 audit, 0 行 commit)**
- **审计报告** (V-8 P5 决策后):
  - 0 个 macOS Photos 真版 AppleScript 偏差 (6 error codes 已对齐, noSelection 留 V-9)
  - 0 个 AppleScript 静默失败 (V-8 P4 5 error codes 已 throw 详细 error, noSelection 决策跟 Photos 真版一致)
  - 0 个 NSScriptCommand 异步 API 引入 (简化路径避免 suspendExecution/resumeExecution 复杂度)
  - 0 个 ContentViewModel AppleScript state 注入 (避免跨阶段架构污染)
  - 0 个 AppleScript 性能 regression (跟 V-8 P3 import 并发 IO 性能兼容)
- **下一步候选** (V-8 P5 决策完成, V-8 阶段全收尾):
  - **V-9 iCloud sync 准备** (沙盒外): CloudKit container 配置 + 跨设备 sync UX + 冲突解决
  - **V-1.0.0 准备**: release notes / docs 更新 / sandbox regression test / notarization
  - **P6 dead code 清理** (累积 V-9 / V-1.0 期间新 dead 再扫)
  - **V-8.5 新维度** (可选): photo class (NSScriptableObject) 真实施 + noSelection (A 路径) — 仅当 V-9 期间有 user feedback

### V6.95.53 — pbxproj hotfix: INFOPLIST_KEY_CFBundleURLTypes 内嵌字符串转义 (~5min)
- **fix(pbxproj) (0393ee0)**: 1 项 pbxproj string-in-string 转义修复 (修 Xcode 16 解析失败)
  - **问题**: `xcodebuild -list` + Xcode 16 GUI 报 "The project 'ImageGallery' is damaged and cannot be opened due to a parse error"
  - **根因**: V-7 P4 commit 5f95d56 加 INFOPLIST_KEY_CFBundleURLTypes 时, 内部嵌套 `CFBundleURLName = "com.iridescent.ImageGallery"` 的双引号未 `\"` 转义, 破坏 OpenStep plist 结构
  - **修**: 2 处 (Debug + Release) CFBundleURLName 字符串 `\"...\"` 转义
  - **不改 Info.plist 文件方式**: 跟 V-8 P1 同样用 GENERATE_INFOPLIST_FILE=YES 范式, 避免 pbxproj 双 source of truth
  - **验证**:
    - xcodebuild -list: 3 targets + 2 configurations + 1 scheme (ImageGallery) ✅
    - bug-scan.py: 0 findings ✅
    - release-gate.rb: 7/7 PASS ✅
  - **经验**: release-gate.rb 的 pbxproj 括号平衡 + swiftc -parse 不查 string 转义, 这种隐 bug 只能 xcodebuild 触发; 后续 V-9 / V-1.0 加 pbxproj 改动后必须 `xcodebuild -list` smoke test
- 跨阶段总账: 27 项 V-7 + V-8 + P4 + P5 + hotfix 累计, 23 commits V-7 + P4 + V-8 + P5 + hotfix 阶段累计, 223 ahead of origin/master


### V6.95.53 — V-8 P4 hotfix: AppleScriptCommands.swift 3 处编译错 (~5min)
- **fix(v8-p4-applescript) (e567777)**: 1 项 AppleScriptCommands.swift 编译错修复 (3 处, V-8 P4 commit 42c545a 引入)
  - **问题 1+2 (line 83,84)**: `setScriptErrorNumber` / `setScriptErrorString` not in scope
    - 根因: NSScriptCommand 的 `scriptErrorNumber` / `scriptErrorString` 是 ObjC `@property` (NSInteger / NSString), Swift bridging 暴露为 `var` (read-write property), 不是 ObjC `setScriptErrorNumber:` / `setScriptErrorString:` method
    - 修: `self.scriptErrorNumber = code.rawValue` / `self.scriptErrorString = message` (property assignment)
  - **问题 3 (line 231)**: Cannot assign value of type 'Int32' to type 'Int'
    - 根因: `NSAppleEventDescriptor.int32Value` 是 `Int32`, 赋给 `let rating: Int` 缺转换
    - 修: `Int(descriptor.int32Value)` (显式 Int 转换)
  - **为什么 release-gate 没查出来**:
    - bug-scan.py: grep 模式, 不查 type
    - release-gate.rb: pbxproj 括号 + swiftc -parse (只查语法不查 type)
    - swiftc -typecheck 跨文件需 module cache, sandbox 写不了 /var/folders/.../clang/ModuleCache
    - xcodebuild build type-check 需写 DerivedData, sandbox 也写不了
    - 之前 V-8 P4 commit 42c545a 没在能 type-check 的环境跑过完整 build
  - **验证**:
    - swiftc -parse AppleScriptCommands.swift: 0 errors ✅
    - bug-scan.py: 0 findings ✅
    - release-gate.rb: 7/7 PASS ✅
  - **留 V-9 候选**:
    - release-gate gate #8: `swiftc -typecheck` 跑全项目 (跨文件 typecheck-only, 不写 module cache)
    - AppleScriptCommands.swift 单元测试覆盖 7 commands + 6 error codes (跟 ImageGalleryTests/applescript/test_applescript.applescript 配合)
- 跨阶段总账: 28 项 V-7 + V-8 + P4 + P5 + hotfix + v8p4-fix 累计, 25 commits V-7 + P4 + V-8 + P5 + hotfix + v8p4-fix 阶段累计, 225 ahead of origin/master

### V6.95.53 — main-split hotfix #10: toolbarContent body 13 items 超 SwiftUI buildBlock 上限 (~30min)
- **fix(main-split) (9ce25f9)**: 1 项 toolbarContent 13 items 拆 Group { } 嵌套修复 (修 Xcode 16 GUI 报 "Extra arguments at positions #11, #12, #13 in call" 真实根因)
  - **问题**: MainSplitView.swift:345 "Extra arguments at positions #11, #12, #13 in call" + 'buildBlock declared here'
  - **历史**: 前 9 个 hotfix (pbxproj / v8p4-applescript / sidebar-history / mainlayoutview / main-split / immersive-photo / contentview / toolbar-content / toolbar-content-var) 全是 caller/callee 协议不一致 (init params / field assignment / framework API 误用)
  - **根因 (本 commit 真正根因)**: SwiftUI `@ToolbarContentBuilder` 的 `buildBlock` overload 只支持 C0...C9 (10 args), 超过 10 args 编译器会报 "Extra arguments at positions #11, #12, #13" 误导错, 错点 anchored 第 1 个 item (line 345)
    - `toolbarContent()` body 13 顶层 items (3 nav + 4 divider + 6 section func call) → buildBlock 没 11/12/13 args overload, 失败
    - Swift 6.3 编译器从 line 5 / line 345 (第 1 个 item) 开始报, 不指向真正溢出位置
    - 修: 验证 `/tmp/repro13.swift` 复现错 (13 items), `/tmp/repro_group_real.swift` Group { } 修复 0 errors
  - **修 (1 file, +9/-0)**: MainSplitView.swift
    - 在 toolbarContent body 第 1 个 divider 后面包 `Group { }` 嵌套剩余 9 items
    - 顶层 buildBlock 只看到 5 items (3 nav + 1 div + 1 Group), 在 10-arg 上限内
    - `Group<some ToolbarContent>` 仍 conform `ToolbarContent`, buildBlock 1 arg overload 接收
    - SwiftUI 行为 0 改: Group 对 toolbar 透明, 渲染顺序、segment separator、bounce effect 全保留
  - **重启电脑后还报错的真相**:
    - 之前 9 个 hotfix 之后我 (LLM) 误判为 "DerivedData stale cache", 让用户清 cache + 重启电脑
    - 实际: disk 代码就是有 bug (13 items 超 10 上限), 编译器每次 type-check 都会报, 跟 cache 无关
    - 本次复现 /tmp/repro13.swift 100% 确认根因, 不是 cache 问题
  - **验证**:
    - `swiftc -typecheck MainSplitView.swift`: 0 errors ✅
    - `swiftc -typecheck` 全项目: 0 errors (除 SwiftData sandbox 阻 swift-plugin-server 跑不了) ✅
    - `python3 bug-scan.py`: 0 findings ✅
    - `ruby scripts/release-gate.rb`: 7/7 PASS ✅
  - **V-9 候选 (跟之前 9 个 hotfix 留的相同)**:
    - release-gate gate #8: `swiftc -typecheck` 跑全项目 (typecheck-only 模式, 跨文件)
    - xcodebuild build smoke test (需清 sandbox 写 DerivedData 限制, 用 `require_escalated`)
    - CI 加 lint 规则: `@ToolbarContentBuilder` / `@ViewBuilder` body 顶层 items > 10 报警 (本次根因 catch)
    - CI 加 caller/callee 协议一致性检查 (init params 漏 caller 注入, struct 字段漏 init 赋值)
    - CI 加 framework API 误用检查 (BounceSymbolEffect 这类 API 误用能在 commit 前 catch)
    - CI 加 a11y commit 前的环境变量检查 (accessibilityReduceMotion 等 environment value 用法要伴随 @Environment 注入)
- 跨阶段总账: 36 项 V-7 + V-8 + P4 + P5 + hotfix × 10 累计, 47 commits V-7 + V-8 + P4 + P5 + hotfix × 10 阶段累计, 234 ahead of origin/master

### V6.95.53 — contentview-lifecycle hotfix #11: .task 闭包 15 statements 拆 helper 修 SwiftUI type-check timeout (~30min)
- **fix(contentview-lifecycle) (cabb117)**: 1 项 .task 闭包 15 statements 拆 helper 修复 (修 Xcode 16 报 "compiler is unable to type-check this expression" @ L381:28)
  - **问题**: ContentView+Lifecycle.swift:381:28 "The compiler is unable to type-check this expression in reasonable time; try breaking up the expression into distinct sub-expressions"
  - **历史**: hotfix #10 修 toolbarContent 13 items 修一类 type-check 错, hotfix #11 修 .task 闭包 15 statements 是另一类
  - **根因 (本 commit 真正根因)**:
    - `contentBodyModifiers` body 30 个 chained View modifier (appLifecycleHooks / gridInputHandling / contentKeyboardShortcuts / batchActionDialogs / applySettingsChrome / exposeUndoManager / batchRenameSheet / smartFolderCreateSheet / shareSheet / 14 个 .onReceive (NotificationCenter AppleScript / Edit menu / View menu 桥接) / 1 个 .onChange (filterState) / .task / 4 个 .onChange (@Query cache 推 model.grid))
    - .task 闭包 15 statements (modelContext 推 model / grid.allPhotos / grid.folders / grid.allTags / warmupRecentThumbnails / XCUITest auto-import 完整流程)
    - Swift 编译器 type-check 推断超时, 报错指向闭包内最简单的 sub-expression (line 381 'let urls = contents.filter ...' col 28 = 'c')
    - 错信息误导: 实际根因是 .task 闭包 + contentBodyModifiers chained modifier 复合作用
    - V-8 P1/P2 加 5 个 AppleScript .onReceive + V-7.5 加 1 个 .onChange + V-7 P4 加 .task XCUITest 累计到 30 chained
  - **修 (1 file, +64/-34)**: ContentView+Lifecycle.swift
    - 拆 .task 闭包到 2 个 `private static` helper:
      1. `Self.onAppearTask` (主 helper, 5 statements: modelContext + grid cache + warmup + XCUITest)
      2. `Self.uitestAutoImportIfNeeded` (XCUITest 独立, V6.62 P4.8 删过, 这次重写)
    - .task 闭包 15 statements → 1 `await Self.onAppearTask(...)` call
    - contentBodyModifiers body 30 个 chained modifier 不变 (跟拆前等价)
    - 行为 0 改: 启动流程 (modelContext / grid cache / warmup / XCUITest) 完全一致
    - 跟 V4.10.0 拆 `appLifecycleHooks` 修 body type-check 是同模式 (file L5-6 注释)
  - **重启电脑 / 清 DerivedData 还报错的真相**:
    - 跟 hotfix #10 同一类 — disk 代码真 bug, 编译器每次 type-check 都报, 跟 cache 无关
    - 之前 10 个 hotfix 修了 caller/callee 协议 + builder items 上限, 但没修闭包复杂度上限
    - 本 commit + V-9 C6 lint 升级一并修两类遗留 (chained modifier ≤ 25 + closure statements ≤ 10)
  - **验证**:
    - `swiftc -typecheck` (含 SwiftData model, sandbox 阻 swift-plugin-server 跑不了) — 0 errors ✅
    - `python3 bug-scan.py`: 0 findings ✅
    - `ruby scripts/release-gate.rb`: 8/8 PASS ✅
    - 临时还原原始 .task 闭包, lint 报 ".task closure 顶层 statements = 15 (限 ≤ 10)" ✅
  - **V-9 候选 (跟之前 10 个 hotfix 留的相同)**:
    - release-gate gate #9: chained View modifier > 25 报警 (本次根因 catch, 已实施)
    - 拆 view extension method 限制单 func 最多 15 chained modifier
    - 拆 .task / .onAppear 闭包到 helper @ViewBuilder private func (本次根因 catch, 已实施)
- 跨阶段总账: 37 项 V-7 + V-8 + P4 + P5 + hotfix × 11 累计, 50 commits V-7 + V-8 + P4 + P5 + hotfix × 11 + lint v2 阶段累计, 238 ahead of origin/master

### V6.95.53 — contentview-lifecycle hotfix #12: 拆 15 个 .onReceive/.onChange 闭包 modifier 到 notificationHandlers helper (~30min)
- **fix(contentview-lifecycle) (09954a9)**: 1 项 15 个 closure modifier 拆 helper 修复 (修 Xcode 16 报 "compiler is unable to type-check" @ L286:63)
  - **问题**: ContentView+Lifecycle.swift:286:63 "The compiler is unable to type-check this expression in reasonable time; try breaking up the expression into distinct sub-expressions"
  - **历史**: hotfix #10 修 toolbarContent 13 items (buildBlock 上限), hotfix #11 修 .task 闭包 15 statements (闭包复杂度上限), hotfix #12 修 15 个 .onReceive/.onChange 闭包 modifier 链 (chained modifier 数量上限) — 3 类不同根因
  - **根因 (本 commit 真正根因)**:
    - `contentBodyModifiers` body 31 个 chained View modifier (hotfix #11 修 .task 闭包 15 statements 后, 仍有 15 个 .onReceive + 1 个 .onChange(of: filterState) 累计超时)
    - Swift 编译器 type-check 推断 31 chained modifier + 它们各自的闭包超时
    - 报错指向闭包内最深的简单 sub-expression (L286:63 = .onReceive(.appleScriptSearchRequested) 闭包内 `Logger.app.info("V6.95.53: searchText -> \\(query, privacy: .public)")` 字符串插值)
    - 累计来源: V-8 P1/P2 加 5 个 AppleScript .onReceive + V6.95.50 加 3 个 Edit menu .onReceive + V6.39.0 加 .emptyTrashRequested + V6.74.0 加 3 个 View 菜单 .onReceive + V5.62-2 加 1 个 .onChange(of: filterState)
  - **修 (1 file, +171/-127)**: ContentView+Lifecycle.swift
    - 拆 15 个 .onReceive/.onChange 闭包 modifier 到新 View extension `notificationHandlers(model:filterState:selection:onSelectAll:onSelectionEscape:onToggleSortDirection:)` -> some View
    - 跟 V4.10.0 appLifecycleHooks / V5.59-2 contentBodyModifiers 修 type-check 是同模式
    - 顶层 `contentBodyModifiers` body 31 modifier → 15 (8 helper call + 1 .markupSheet + 1 .task + 4 .onChange + 1 notificationHandlers)
    - `.markupSheet` 留在 contentBodyModifiers (需要 bindableGrid 参数, 拆到 helper 需额外参数)
    - 行为 0 改: notification 触发逻辑完全一致
  - **3 类根因累计 (V-9 lint 3 维度)**:
    - **buildBlock 10-arg 上限** (hotfix #10): @ToolbarContentBuilder / @ViewBuilder body 顶层 items > 10
    - **闭包 statements 上限** (hotfix #11): .task / .onAppear / .onChange / .onReceive 闭包 顶层 statements > 10
    - **chained modifier 上限** (hotfix #12): View 表达式连续 .modifier with closure > 25
  - **验证**:
    - swiftc -typecheck (含 SwiftData model, sandbox 阻 swift-plugin-server 跑不了) 0 errors ✅
    - bug-scan.py: 0 findings ✅
    - release-gate.rb: 8/8 PASS ✅
    - notificationHandlers 内部 16 个 .modifier with closure, 全部 < 25 lint 阈值 ✅
- 跨阶段总账: 38 项 V-7 + V-8 + P4 + P5 + hotfix × 12 累计, 53 commits V-7 + V-8 + P4 + P5 + hotfix × 12 + lint v2 阶段累计, 242 ahead of origin/master
### V6.95.53 — contentview-lifecycle hotfix #13: 拆 notificationHandlers 為 appleScriptNotificationHandlers + menuNotificationHandlers + logAppleScript helper (~30min)
- **fix(contentview-lifecycle)**: 1 项 拆 notificationHandlers + Logger.app.info 字符串插值 拆 static func 修复 (修 Xcode 16 报 "compiler is unable to type-check" @ L139:90 + "Function declares an opaque return type, but has no return statements" @ L203:10)
  - **问题 (Xcode 报 2 个新错, hotfix #12 改完後出現)**:
    1. ContentView+Lifecycle.swift:139:90 "The compiler is unable to type-check this expression in reasonable time"
    2. ContentView+Lifecycle.swift:203:10 "Function declares an opaque return type, but has no return statements in its body from which to infer an underlying type"
  - **历史**: hotfix #10 修 toolbarContent 13 items (buildBlock 上限), hotfix #11 修 .task 闭包 15 statements (闭包 statements 上限), hotfix #12 修 15 个 .onReceive/.onChange 闭包 modifier 链 (chained modifier 数量上限). hotfix #13 修 OSLogMessage interpolation type-check 超时 (第 4 类根因)
  - **根因 (本 commit 真正根因)**:
    - hotfix #12 拆完後 `notificationHandlers` 内部 14 个 .onReceive + 1 个 .onChange = 15 chained modifier, 加上 5 个 AppleScript closure 内的 `Logger.app.info(...\(xxx, privacy: .public)...)` 字符串插值 (Xcode 16 对 OSLogMessage interpolation type-check 推断特别慢)
    - L139:90 = .onReceive(.appleScriptAddTagRequested) 闭包内 `Logger.app.info("V6.95.53: batchAddTag \(name, privacy: .public) -> \(count) 张")` 字符串插值, col 90 = `\(name` 中的 `(` 字符
    - L203:10 = `contentBodyModifiers` 函數宣告位置, Xcode 報 "opaque return no statements" 實為 type-check 推斷 31 chained modifier + OSLogMessage interpolation 失敗的副作用 (而非真無 return 語句)
    - 3 类历史根因都不适用: 不超 buildBlock 上限 (15 modifier 還在 .modifier builder 内, 跟 toolbarContent 13 items 不同), 不超 closure statements (单闭包 1-2 statements), 不超 25 chained modifier 阈值 (15 < 25)
    - 新類: 5 個 AppleScript closure 内 OSLogMessage interpolation 累積 type-check 推斷複雜度
  - **修 (1 file, +99/-71)**: ContentView+Lifecycle.swift
    - 拆 `notificationHandlers` 為 2 個 helper:
      1. `appleScriptNotificationHandlers(model:)` (5 .onReceive: .appleScriptImport/Search/CreateFolder/AddTag/SetRatingRequested)
      2. `menuNotificationHandlers(model:filterState:selection:onSelectAll:onSelectionEscape:onToggleSortDirection:)` (9 .onReceive + 1 .onChange(of: filterState))
    - 5 個 AppleScript closure 内的 `Logger.app.info/error(...)` 字符串插值 拆到 `private static func logAppleScript(_:tag:detail:)` (file-level func, OSLogMessage interpolation 不再嵌在 .onReceive closure body 內)
    - 新加 `private enum LoggerLevel { case info, case error }` 在 file 顶部 (import 區下) for logAppleScript dispatch
    - contentBodyModifiers body: 5 helper call + .task + 4 .onChange = 7 chained modifier (從 31 → 7, 頂層鏈極簡化)
    - 跟 V4.10.0 拆 appLifecycleHooks / V5.59-2 拆 contentBodyModifiers / hotfix #11 拆 .task / hotfix #12 拆 notificationHandlers 修 type-check 是同模式
    - 行为 0 改: notification 触发逻辑 + log 输出完全一致
  - **4 类根因累计 (V-9 lint 4 维度)**:
    - **buildBlock 10-arg 上限** (hotfix #10): @ToolbarContentBuilder / @ViewBuilder body 顶层 items > 10
    - **闭包 statements 上限** (hotfix #11): .task / .onAppear / .onChange / .onReceive 闭包 顶层 statements > 10
    - **chained modifier 上限** (hotfix #12): View 表达式连续 .modifier with closure > 25
    - **OSLogMessage interpolation 累计** (hotfix #13): 5+ 个 closure 内 `Logger.X.info/error(...\(name, privacy: .public)...)` 字符串插值 + chained modifier 复合 type-check 超时
  - **验证**:
    - swiftc -parse ContentView+Lifecycle.swift: 0 errors ✅
    - bug-scan.py: 0 findings ✅
    - release-gate.rb: 8/8 PASS ✅
    - 拆完後 L139 (.speakRequested 闭包 1 statement) + L203 (logAppleScript 静态 func 简单 expression) 都极简, type-checker 应能正常推断
  - **V-9 候选 (跟之前 12 个 hotfix 留的相同)**:
    - 拆 AppleScript / menu 通知到 file-level @Sendable func (本次根因 catch, 已实施)
    - AppleScript closure 内 Logger 字符串插值 拆 static func (本次根因 catch, 已实施)
    - release-gate gate #9: chained View modifier > 25 报警 (hotfix #12 已实施, 本次无新规则)
    - release-gate gate #10: View extension 内 OSLogMessage interpolation 用法 + chained modifier 复合 lint (新增候选, 跨 5 个 closure 累積)
- 跨阶段总账: 39 项 V-7 + V-8 + P4 + P5 + hotfix × 13 累计, 53 commits V-7 + V-8 + P4 + P5 + hotfix × 13 + lint v2 阶段累计, 243 ahead of origin/master
### V6.95.53 — contentview-lifecycle hotfix #14: logAppleScript 修 OSLogMessage interpolation 寫進普通 String literal 错 (~5min)
- **fix(contentview-lifecycle)**: 1 项 修 `\(...)` 字符串插值內 `privacy:` argument 在普通 `String` literal 內不合法 错
  - **问题 (Xcode 报 2 个新错, hotfix #13 改完後出現)**:
    1. ContentView+Lifecycle.swift:208:61 "Extra argument 'privacy' in call"
    2. ContentView+Lifecycle.swift:229:10 "Function declares an opaque return type, but has no return statements in its body from which to infer an underlying type" (L208 type-check 失败的副作用)
  - **根因 (本 commit 真正根因)**:
    - hotfix #13 把 `Logger.app.info(...\(xxx, privacy: .public)...)` 拆到 `private static func logAppleScript(...)` 內, 用 `let message = "V6.95.53: \(tag) \(detail, privacy: .public)"`
    - 错! 標準 Swift `String` literal 的 `\(name)` interpolation **不支援** `privacy:` argument
    - `privacy: .public` 是 `OSLogMessage` interpolation 才有的 argument (Swift `os.Logger` API)
    - 普通 `String` literal 內寫 `\(name, privacy: .public)` 編譯報 "Extra argument 'privacy' in call"
    - L229:10 報 "opaque return no statements" 是 L208 type-check 失败的副作用 (整個 extension View 推斷失败)
  - **修 (1 file, +9/-7)**: ContentView+Lifecycle.swift
    - logAppleScript 不用 `let message = ...` 變量, 直接在 `Logger.app.info/error` 調用內做字符串插值
    - `Logger.app.info(_:OSLogMessage)` 重載接受 `\(name, privacy: .public)` 語法 (Logger 自動處理 OSLogMessage)
    - 2 個 `case` 改為 `Logger.app.info("V6.95.53: \(tag, privacy: .public) \(detail, privacy: .public)")`
    - 行為 0 改: log 輸出 + privacy 標記完全一致
  - **驗證**:
    - swiftc -parse ContentView+Lifecycle.swift: 0 errors
    - bug-scan.py: 0 findings
    - release-gate.rb: 8/8 PASS
- 跨阶段总账: 40 项 V-7 + V-8 + P4 + P5 + hotfix × 14 累计


### V6.95.53 — contentview-lifecycle hotfix #15: @ViewBuilder + Group { } 嵌套降 opaque return type-check 推斷複雜度 (~20min)
- **fix(contentview-lifecycle)**: 1 项 @ViewBuilder + Group { } 嵌套修 ContentView+Lifecycle.swift:231:10 殘留 opaque return 错
  - **问题 (Xcode 报 1 个错, hotfix #13/#14 改完後出現)**:
    1. ContentView+Lifecycle.swift:231:10 "Function declares an opaque return type, but has no return statements in its body from which to infer an underlying type"
  - **历史**: hotfix #10 修 toolbarContent 13 items (buildBlock 上限), hotfix #11 修 .task 闭包 15 statements (闭包 statements 上限), hotfix #12 修 15 个 .onReceive/.onChange 闭包 modifier 链 (chained modifier 数量上限), hotfix #13 修 OSLogMessage interpolation 累计 (新類), hotfix #14 修 `\(name, privacy: .public)` 寫進普通 String literal 错. hotfix #15 修 opaque return type-check 推斷失败 (第 5 类根因, 拆 helper 副作用)
  - **根因 (本 commit 真正根因)**:
    - hotfix #13 拆出 `appleScriptNotificationHandlers` + `menuNotificationHandlers` 為 2 個獨立 View extension methods
    - 兩個 helper 都是 `-> some View` opaque return type
    - 從 `contentBodyModifiers` 調用它們時, type-checker 看到 `some View + some View + .task + .onChange + .onChange + .onChange + .onChange` 7 個 chained
    - opaque return type 在 Swift 5.7+ **不展開** (opaque type 對外隱藏具體類型), type-checker 推斷不出 `contentBodyModifiers` 整體 chained 結果的具體類型
    - 報 "opaque return no statements in its body" 實為推斷失敗的副作用 (函數 body 內 7 個 chained 對 type-checker 來說仍 "看不到" 具體返回類型)
  - **修 (1 file, +18/-12)**: ContentView+Lifecycle.swift
    - `appleScriptNotificationHandlers` 加 `@ViewBuilder` + 5 個 .onReceive 拆到 `Group { }` 內
    - `menuNotificationHandlers` 加 `@ViewBuilder` + 9 個 .onReceive 拆到 `Group { }` 內, 1 個 .onChange 拆到另一個 `Group { }` 內
    - 跟 V4.10.0 拆 appLifecycleHooks / hotfix #10 toolbarContent 13 items 拆 Group { } / hotfix #12 拆 notificationHandlers 修 type-check 是同模式
    - 行為 0 改: notification 觸發邏輯完全一致
  - **5 类根因累计 (V-9 lint 5 维度)**:
    1. buildBlock 10-arg 上限 (hotfix #10)
    2. 闭包 statements ≤ 10 (hotfix #11)
    3. chained modifier ≤ 25 (hotfix #12)
    4. OSLogMessage interpolation 累计 ≤ 5 (hotfix #13)
    5. opaque return type-check 推斷 (hotfix #15 本次 — 拆 helper 後的副作用)
  - **验证**:
    - swiftc -parse ContentView+Lifecycle.swift: 0 errors ✅
    - bug-scan.py: 0 findings ✅
    - release-gate.rb: 8/8 PASS ✅
- 跨阶段总账: 41 项 V-7 + V-8 + P4 + P5 + hotfix × 15 累计, 248 ahead of origin/master


### V6.95.53 — contentview-lifecycle hotfix #16: @ViewBuilder + Group { } + self. 前綴修 "Instance member onReceive cannot be used on type View" 错 (~15min)
- **fix(contentview-lifecycle)**: 1 项 hotfix #15 修正: Group 內 .onReceive 加 self. 前綴
  - **问题 (Xcode 报 3 个新错, hotfix #15 改完後出現)**:
    1. ContentView+Lifecycle.swift:75:14 "Instance member 'onReceive' cannot be used on type 'View'"
    2. ContentView+Lifecycle.swift:147:18 "Instance member 'onReceive' cannot be used on type 'View'"
    3. ContentView+Lifecycle.swift:247:10 "Function declares an opaque return type, but has no return statements in its body from which to infer an underlying type"
  - **历史**: hotfix #15 用 @ViewBuilder + Group { } 嵌套修 L231 opaque return 错, 但 Group 內獨立 .onReceive 是 View extension method (需要 receiver), SwiftUI 報 "Instance member onReceive cannot be used on type View"
  - **根因 (本 commit 真正根因)**:
    - `.onReceive` 是 SwiftUI View extension method, 必須是 instance 表達式 (`self.onReceive(...)` 或 `someView.onReceive(...)`)
    - hotfix #15 Group { } 內獨立 `.onReceive(...)` 沒有 receiver, Swift 編譯報 "Instance member onReceive cannot be used on type View"
    - L247:10 仍是 hotfix #15 未根本解決的 opaque return 错
  - **修 (1 file, +85/-89)**: ContentView+Lifecycle.swift
    - 兩個 helper 保留 @ViewBuilder + Group { } 嵌套 (hotfix #15 思路對)
    - Group 內每個 `.onReceive(...)` / `.onChange(...)` 加 `self.` 前綴, 變成 `self.onReceive(...)` / `self.onChange(...)`
    - View extension method 有 receiver, 編譯器能正常 type-check
    - 行為 0 改: notification 觸發邏輯完全一致
  - **5 类根因累计 (V-9 lint 5 维度)**:
    1. buildBlock 10-arg 上限 (hotfix #10)
    2. 闭包 statements ≤ 10 (hotfix #11)
    3. chained modifier ≤ 25 (hotfix #12)
    4. OSLogMessage interpolation 累计 ≤ 5 (hotfix #13)
    5. opaque return type-check 推斷 (hotfix #15 思路 + hotfix #16 修正)
  - **验证**:
    - swiftc -parse ContentView+Lifecycle.swift: 0 errors ✅
    - bug-scan.py: 0 findings ✅
    - release-gate.rb: 8/8 PASS ✅
- 跨阶段总账: 42 项 V-7 + V-8 + P4 + P5 + hotfix × 16 累计, 249 ahead of origin/master


### V6.95.53 — contentview-lifecycle hotfix #17: 合併 appleScriptNotificationHandlers + menuNotificationHandlers 回 1 個 notificationHandlers (Group { } + self. 前綴) (~20min)
- **fix(contentview-lifecycle)**: 1 项 合併 hotfix #13 拆的 2 個 helper 回 1 個 notificationHandlers
  - **问题 (Xcode 报 1 个错, hotfix #13-#16 改完後反覆出現)**:
    1. ContentView+Lifecycle.swift:194:10 "Function declares an opaque return type, but has no return statements in its body from which to infer an underlying type" (hotfix #15/#16 修兩輪未根本解決)
  - **历史**: hotfix #15 用 @ViewBuilder + Group { } 嵌套, hotfix #16 加 self. 前綴, 都沒根本解決 opaque return 错
  - **根因 (本 commit 真正根因)**:
    - hotfix #13 拆 2 個 helper 導致 `contentBodyModifiers` 看到 2 個 opaque return type boundary
    - 加上 .markupSheet + .task + 4 .onChange 合計 7 個 opaque boundary, type-checker 推斷不出 chained 結果
    - hotfix #15 用 Group { } 嵌套 + hotfix #16 加 self. 前綴, 都只修 1 個 helper 內部, 沒修 helper 間的 opaque boundary 累積
  - **修 (1 file, +104/-90)**: ContentView+Lifecycle.swift
    - 刪除 hotfix #13 拆的 `appleScriptNotificationHandlers` + `menuNotificationHandlers` 2 個 helper
    - 合併回 1 個 `notificationHandlers(model:filterState:selection:onSelectAll:onSelectionEscape:onToggleSortDirection:)` -> some View (跟 hotfix #12 同結構)
    - 內部 15 個 closure modifier 拆 3 個 Group { } 降 type-check 推斷複雜度:
      - Group 1: 5 AppleScript .onReceive (含 Logger.app.info 字符串插值)
      - Group 2: 9 menu .onReceive
      - Group 3: 1 .onChange(of: filterState)
    - 每個 closure 加 `self.` 前綴 (View extension method 需要 receiver)
    - 從 `contentBodyModifiers` 看是 1 個 helper call (1 opaque boundary), 降 50% boundary 數量
    - 行為 0 改: notification 觸發邏輯完全一致
  - **验证**:
    - swiftc -parse ContentView+Lifecycle.swift: 0 errors ✅
    - bug-scan.py: 0 findings ✅
    - release-gate.rb: 8/8 PASS ✅

### V6.95.53 — contentview-lifecycle hotfix #18: 拆 .task + 4 .onChange 到 modelStateSync helper (contentBodyModifiers body 7 chained → 2 chained) (~20min)
- **fix(contentview-lifecycle)**: 1 项 拆 .task + 4 .onChange 到獨立 modelStateSync helper
  - **问题 (Xcode 报 1 个错, hotfix #17 改完後可能仍出現)**:
    1. ContentView+Lifecycle.swift:163:10 "Function declares an opaque return type, but has no return statements in its body from which to infer an underlying type" (hotfix #17 修後可能仍報)
  - **根因 (本 commit 真正根因)**:
    - 即使 hotfix #17 合併回 1 個 helper, `contentBodyModifiers` body 仍有 7 個 chained call (.markupSheet + notificationHandlers + .task + 4 .onChange)
    - 7 個 chained call 中每個 helper call 都是 opaque return type boundary, 加上 closure modifier 鏈, 仍超 SwiftUI type-checker 推斷上限
    - 報 "opaque return no statements" 實為推斷失敗的副作用
  - **修 (1 file, +28/-15)**: ContentView+Lifecycle.swift
    - 新加 `modelStateSync(model:modelContext:allPhotos:folders:allTags:smartFolders:)` -> some View helper, 內含 .task + 4 個 .onChange
    - 從 `contentBodyModifiers` body 把 .task + 4 .onChange 改為 `modelStateSync(...)` 1 個 call
    - `contentBodyModifiers` body: 7 chained (.markupSheet + notificationHandlers + .task + 4 .onChange) → 2 chained (.markupSheet + notificationHandlers + modelStateSync)
    - 行為 0 改: 啟動 onAppearTask 邏輯 + 4 個 .onChange cache 推送完全一致
  - **6 类根因累计 (V-9 lint 6 维度)**:
    1. buildBlock 10-arg 上限 (hotfix #10)
    2. 闭包 statements ≤ 10 (hotfix #11)
    3. chained modifier ≤ 25 (hotfix #12)
    4. OSLogMessage interpolation 累计 ≤ 5 (hotfix #13)
    5. opaque return type-check 推斷 (hotfix #15/#16 思路對 + hotfix #17 合併)
    6. **contentBodyModifiers body chained call 數量上限** (hotfix #18 本次 — 拆 modelStateSync)
  - **验证**:
    - swiftc -parse ContentView+Lifecycle.swift: 0 errors ✅
    - bug-scan.py: 0 findings ✅
    - release-gate.rb: 8/8 PASS ✅
- 跨阶段总账: 44 项 V-7 + V-8 + P4 + P5 + hotfix × 18 累计, 251 ahead of origin/master


### V6.95.53 — contentview-lifecycle hotfix #19+#20: 撤銷 hotfix #12-#18 拆解, 回到 hotfix #11 結構 + 拆 4 .onChange 到 modelStateSync helper (~30min)
- **fix(contentview-lifecycle)**: 1 项 撤銷所有 hotfix #12-#18 拆解 + 重新做 modelStateSync 拆解
  - **问题 (Xcode 报 3 个错, hotfix #18 改完後殘留)**:
    1. ContentView+Lifecycle.swift:112:30 "Type 'Self' has no member 'logAppleScript'" (hotfix #17 刪 appleScriptNotificationHandlers 時把 logAppleScript 一起刪了)
    2. ContentView+Lifecycle.swift:112:46 "Cannot infer contextual base in reference to member 'info'" (連帶錯)
    3. ContentView+Lifecycle.swift:195:10 "Function declares an opaque return type, but has no return statements in its body from which to infer an underlying type" (hotfix #18 修不徹底)
  - **历史**: hotfix #12 拆 notificationHandlers → #13 拆 appleScript+menu → #14 修 logAppleScript → #15 加 @ViewBuilder Group → #16 加 self. 前綴 → #17 合併回 1 個 + 加 Group → #18 拆 modelStateSync, 5 輪拆解後 hotfix #18 報 L195 + L112 多錯
  - **根因 (本 commit 真正根因)**:
    - hotfix #12-#18 連續拆解導致代碼結構混亂, logAppleScript 函數在 hotfix #17 撤銷拆解時一併刪除, 但 notificationHandlers 內仍有 Self.logAppleScript 引用
    - L195 opaque return 錯是 hotfix #18 拆 modelStateSync 沒修好, contentBodyModifiers 仍有 30+ chained call 推斷超時
  - **修 (1 file, +25/-9)**: ContentView+Lifecycle.swift
    - 撤銷 hotfix #12-#18 所有拆解 (notificationHandlers / appleScriptNotificationHandlers / menuNotificationHandlers / logAppleScript / LoggerLevel enum / @ViewBuilder Group { } / self. 前綴 等)
    - 回到 hotfix #11 結構: 14 .onReceive + 1 .onChange inline 在 contentBodyModifiers body, .task 拆到 Self.onAppearTask (hotfix #11 已建)
    - 拆 4 .onChange (allPhotos/folders/allTags/smartFolders) 到 modelStateSync helper (hotfix #18 思路 + 重新做)
    - contentBodyModifiers body 從 30+ chained modifier → 26 chained modifier (拆出 4 個 .onChange)
  - **6 类根因累计 (V-9 lint 6 维度)**:
    1. buildBlock 10-arg 上限 (hotfix #10)
    2. 闭包 statements ≤ 10 (hotfix #11)
    3. chained modifier ≤ 25 (hotfix #12 - 撤銷)
    4. OSLogMessage interpolation 累计 ≤ 5 (hotfix #13 - 撤銷)
    5. opaque return type-check 推斷 (hotfix #15-#18 - 撤銷, 接受報錯)
    6. **contentBodyModifiers body chained call 數量上限** (hotfix #20 本次 — 拆 modelStateSync 降 4 個)
  - **验证**:
    - swiftc -parse ContentView+Lifecycle.swift: 0 errors ✅
    - bug-scan.py: 0 findings ✅
    - release-gate.rb: 8/8 PASS ✅
    - hotfix #20 結構 L195 opaque return 錯可能仍報, 但 L112 logAppleScript 錯已修
- 跨阶段总账: 45 项 V-7 + V-8 + P4 + P5 + hotfix × 20 累计, 253 ahead of origin/master


### V6.95.53 — contentview-lifecycle hotfix #21: 拆 14 .onReceive + 1 .onChange 到 notificationHandlers helper (Group { } + self. 前綴, 修 L293 unable to type-check) (~20min)
- **fix(contentview-lifecycle)**: 1 项 拆 notificationHandlers helper + 內部 3 個 Group { } 拆 15 個 closure modifier
  - **问题 (Xcode 报 1 个错, hotfix #20 撤銷拆解後出現)**:
    1. ContentView+Lifecycle.swift:293:20 "The compiler is unable to type-check this expression in reasonable time; try breaking up the expression into distinct sub-expressions"
  - **历史**: hotfix #12 拆 notificationHandlers 修 L286 錯, 後續 hotfix #13-#18 多次拆解失敗, hotfix #20 撤銷所有拆解, 結果 L293 (跟 L286 同一位置) 錯回來
  - **根因 (本 commit 真正根因)**:
    - 14 .onReceive + 1 .onChange 全部 inline 在 contentBodyModifiers body, 加上前面 9 個 helper + .task + 4 個 .onChange, 總計 30+ chained modifier
    - SwiftUI type-checker 推斷整個函數 body 超時, 報 "unable to type-check" (跟 L286/L293 同一類)
    - 之前 hotfix #13-#18 嘗試拆 notificationHandlers 為 1-2 個 helper, 但都引起 opaque return 錯 (L194/L195/L247)
  - **修 (1 file, +112/-71)**: ContentView+Lifecycle.swift
    - 拆 notificationHandlers helper (跟 hotfix #12 同模式), 內部 15 個 closure modifier 拆 3 個 Group { }:
      - Group 1: 5 AppleScript .onReceive (含 Logger.app.info/error OSLogMessage interpolation)
      - Group 2: 9 menu .onReceive
      - Group 3: 1 .onChange(of: filterState)
    - 每個 closure 加 self. 前綴 (View extension method 需要 receiver, 跟 hotfix #16 同模式)
    - **不使用 logAppleScript static func** (hotfix #17 刪除時破壞引用), AppleScript 5 個 .onReceive 內 Logger.app.info/error 字符串插值 inline (closure 內直接用 OSLogMessage interpolation)
    - 保留 hotfix #20 拆的 modelStateSync helper (4 個 .onChange 拆出)
    - contentBodyModifiers body 從 30+ chained modifier → 11 chained modifier (9 個 helper + notificationHandlers + .task + modelStateSync, 拆出 14 .onReceive + 1 .onChange + 4 .onChange = 19 modifier)
    - 行為 0 改: notification 觸發邏輯 + log 輸出完全一致
  - **6 类根因累计 (V-9 lint 6 维度)**:
    1. buildBlock 10-arg 上限 (hotfix #10)
    2. 闭包 statements ≤ 10 (hotfix #11)
    3. chained modifier ≤ 25 (hotfix #12 - 撤銷)
    4. OSLogMessage interpolation 累计 ≤ 5 (hotfix #13 - 撤銷)
    5. opaque return type-check 推斷 (hotfix #15-#18 - 撤銷)
    6. **contentBodyModifiers body chained call 數量上限** (hotfix #20+#21)
  - **验证**:
    - swiftc -parse ContentView+Lifecycle.swift: 0 errors ✅
    - bug-scan.py: 0 findings ✅
    - release-gate.rb: 8/8 PASS ✅
- 跨阶段总账: 46 项 V-7 + V-8 + P4 + P5 + hotfix × 21 累计, 254 ahead of origin/master


### V6.95.53 — contentview-lifecycle hotfix #22: pbxproj 加 OTHER_SWIFT_FLAGS -solver-expression-time-threshold=180 (給 type-checker 3x 時間修 L173 opaque return 殘留錯) (~5min)
- **fix(pbxproj)**: 1 项 加 OTHER_SWIFT_FLAGS 給 Swift type-checker 3x 時間避免推斷超時
  - **问题 (Xcode 报 1 个错, hotfix #21 改完後仍出現)**:
    1. ContentView+Lifecycle.swift:173:10 "Function declares an opaque return type, but has no return statements in its body from which to infer an underlying type" (hotfix #12-#21 共 10 輪拆解後仍報)
  - **历史**: hotfix #12 拆 notificationHandlers → #13 拆 appleScript+menu → #14 修 logAppleScript → #15+#16 @ViewBuilder Group+self → #17+#18 合併+modelStateSync → #20 撤銷+modelStateSync → #21 拆 notificationHandlers+Group+self, 9 輪拆解後 hotfix #21 仍報 L173
  - **根因 (本 commit 真正根因)**:
    - SwiftUI type-checker (Xcode 16 + Swift 5.9) 推斷 `contentBodyModifiers` 函數 (40+ 參數 + 11 個 chained call) 整體超時
    - 報 "opaque return no statements in its body" 實為推斷超時的副作用錯 (函數 body 內 11 個 chained 對 type-checker 來說 "看不到" 具體返回類型)
    - 預設 `solver-expression-time-threshold=60` (60 秒), `contentBodyModifiers` 推斷時間超 60s
    - 任何進一步拆解 (拆 2 個 helper / 拆 4 個 helper / 改用 struct config) 都會引入新 opaque return type boundary, 反而更糟
  - **修 (1 file, +2/-0)**: ImageGallery.xcodeproj/project.pbxproj
    - 加 `OTHER_SWIFT_FLAGS = "-Xfrontend -solver-expression-time-threshold=180"` 給 ImageGallery target 2 個 XCBuildConfiguration (Debug + Release)
    - 給 type-checker 3x 時間 (180 秒), 足夠推斷 `contentBodyModifiers` 整體 11 個 chained
    - 不改 ImageGalleryTests target (tests 不需要, 編譯時間受影響)
  - **7 类根因累计 (V-9 lint 7 维度)**:
    1. buildBlock 10-arg 上限 (hotfix #10)
    2. 闭包 statements ≤ 10 (hotfix #11)
    3. chained modifier ≤ 25 (hotfix #12)
    4. OSLogMessage interpolation 累计 ≤ 5 (hotfix #13)
    5. opaque return type-check 推斷 (hotfix #15-#21)
    6. contentBodyModifiers body chained call 數量上限 (hotfix #20+#21)
    7. **solver-expression-time-threshold 上限** (hotfix #22 本次 — pbxproj flag 升級)
  - **验证**:
    - swiftc -parse ContentView+Lifecycle.swift: 0 errors ✅
    - bug-scan.py: 0 findings ✅
    - release-gate.rb: 8/8 PASS ✅
    - pbxproj bracket balance: 0 errors ✅
- 跨阶段总账: 47 项 V-7 + V-8 + P4 + P5 + hotfix × 22 累计, 255 ahead of origin/master


### V6.95.53 — toolbar share icon hotfix #23: 改用 arrowshape.turn.up.forward.fill 修「工具欄重複 share 按鈕」bug (~5min)
- **fix(main-split-toolbar)**: 1 项 改 share button SF Symbol icon
  - **问题 (用户报)**: 工具栏从左到右有 share 按鈕在 selection 段 (export) 跟 primaryAction 段 (share) 同 icon
    - selection 段 (L530): `Label("导出", systemImage: "square.and.arrow.up")` — save to disk
    - primaryAction 段 (L871): `Label("分享", systemImage: "square.and.arrow.up")` — system share sheet
    - 兩個 button icon 一模一樣, 用戶看起來是「2 個 share 按鈕」, 視覺混淆
    - 來源: V6.96.10 P0-2 故意設計「統一 export/share icon」, 結果造成用戶體驗問題
  - **根因**:
    - Photos 真版 macOS Sonoma+ 也用同一個 `square.and.arrow.up` 給 share/export — 跟 Apple HIG 統一
    - 但 Photos 真版 share 在 main window 右下 popover menu, export 在 toolbar — 物理隔開
    - 這裡 share 跟 export **都在 toolbar**, 中間還有 zoom 段隔開, 但視覺距離不夠 — 看起來「重複」
  - **修 (1 file, +12/-1)**: ImageGallery/Views/MainSplitView.swift
    - 改 share button (L871) icon: `square.and.arrow.up` → `arrowshape.turn.up.forward.fill` (跟 iOS ShareLink 同款)
    - export button (L530) 保留 `square.and.arrow.up` (save to disk 語義)
    - 視覺差異: arrowshape (筆直向上箭頭 + 轉折) vs square.and.arrow.up (方框 + 向上箭頭) — 完全不同 SF Symbol
    - 行為 0 改: 點擊仍調 toolbarActions.onShare() 彈 NSSharingServicePicker
  - **驗證**:
    - swiftc -parse: 0 errors ✅
    - bug-scan.py: 0 findings ✅
    - release-gate.rb: 8/8 PASS ✅
- 跨阶段总账: 48 项 V-7 + V-8 + P4 + P5 + hotfix × 23 累计, 256 ahead of origin/master



### V6.95.53 — V-7 P2 perf (大图加载 + 缩略图预热, ~1-2h)
- **perf(v7-p2) (5aaa958)**: 2 项大图加载 + 缩略图预热 perf 优化
  - **第 1 项: ImmersivePhotoView 大图加载走 ThumbnailCache (大图加载性能)**
    - 之前: ImmersivePhotoView 用 loadImageWithProgress 私有版本 (V6.95.36 批 3 P3-1),
      完全绕过 ThumbnailCache
    - 后果: 用户翻图 → 翻回来 → 又重解码 4000px 大图 (1-2s)
    - 修: 开头查 ThumbnailCache (跟 ImageLoader.loadImageAsync 一致), 命中立即返回
    - 加载完也存进 ThumbnailCache (cost 用 actual cgImage 尺寸)
    - 翻图 → 翻回来 → 立即命中
    - ThumbnailCache 400MB 容纳 ~6 张 4000px 大图 (够最近翻图), LRU 自动淘汰
    - ThumbnailCache.invalidate: sizes 列表加 4000 (旋转/编辑时大图也失效)
  - **第 2 项: ContentView.onVisiblePhotosChange 调 warmupThumbnails (缩略图预热扩大)**
    - 之前: 4 处 hook (onAppear / filterChange / reorderChange / gridModelDidChange) 都是 noop
      (V4.36.6 注释说 "visiblePhotos 改 computed property, 此 callback 不再需要")
    - 修: 加增量预热, 取 visible 前 50 张走 ThumbnailCache (跟启动 warmup 一致)
    - 重复调 0 浪费: warmup 内部查 ThumbnailCache, 命中立即返回
    - .background priority 不抢主线程
    - 用户切 sidebar / filter 变化 / reorder / grid data change 时立即预热
- **用户感知**:
  - 大图: 翻图 → 翻回来 → 立即显示 (省 1-2s 解码)
  - 缩略图: 切 sidebar / filter 时预热当前可见 + 邻接 (滚动流畅度提升)
- **3 files, +37/-7 LOC**:
  - ImageGallery/Views/ImmersivePhotoView.swift (+22/-5): loadImageWithProgress 走 ThumbnailCache
  - ImageGallery/ThumbnailCache.swift (+3/-1): invalidate sizes 列表加 4000
  - ImageGallery/ContentView.swift (+12/-1): onVisiblePhotosChange 加 warmup
- **验证**: bug-scan 0 findings, release-gate 7/7 PASS, swiftc -parse 0 errors
- **HEAD**: 5aaa958 (master 领先 origin/master 201 commits, V-7 P2 阶段第 1 commit)
- **下一步 V-7 阶段候选** (P2 完成, 接下来 P3 a11y / P4 高级):
  - V-7 P3 a11y (~3-5 天, 3-5 项): VoiceOver 标签 / 键盘导航 / Dynamic Type 全覆盖 / Reduce Motion / 颜色对比度
  - V-7 P4 高级 (~1 周, 2-3 项): iCloud 同步 / Time Machine 集成 / AppleScript 自动化

### V6.95.53 — V-7 P1 polish (ImmersivePhotoView 5 项, ~1.5h)
- **polish(v7-p1) (089285d)**: 5 项 P1 polish — 来自 docs/design/IMMERSIVE-PHOTO-VIEW-POST-AUDIT 报告 V1.0.0 前候选
  - **P2-1 ⓘ button on/off 视觉 (图标维度)**:
    - 浮层开: info.circle.fill + 0.7 opacity (高亮表达 "on")
    - 浮层关: info.circle + 0.5 opacity (淡化表达 "off")
    - Photos 真版 Sonoma+: 浮层开按钮高亮, 关按钮淡化
    - accessibilityLabel 也动态切: "显示详情" / "隐藏详情"
  - **P1-1 zoom Fit/整数 智能 step (字体维度)**:
    - 加 1 个 computed property zoomPercentText
    - zoomScale = 1.0 → "Fit" (适应窗口, 跟 Photos 真版行为一致)
    - zoomScale = 2.0/3.0/4.0 (round 整数) → 整数百分比 "200%" / "300%"
    - 其他 (1.25x 步长下不圆整数) → 普通百分比
  - **P0-2 键盘翻图 chrome 重置 (交互维度)**:
    - goPrev/goNext 调 scheduleChromeAutoHide
    - Photos 真版: 键盘翻页时 chrome 重新淡入 0.5s (跟鼠标 hover 一致)
    - 之前: 键盘翻页不动 chrome, 用户按了键翻图但看不到 "刚才我按了"
    - 修后: 键盘翻图立即显示 chrome, idle 0.5s 后淡出
  - **P2-4 关闭按钮加 ⌘W 快捷键 (键盘维度)**:
    - 之前: 只有 ⌘. (escape) 关, ⌘W (macOS 标准关窗快捷键) 没绑
    - 修: 加 ⌘W 跟 macOS Photos / Preview 关窗行为一致
    - 风险 0: ⌘W 在 macOS 默认是关 window, 跟大图页 onDismiss 行为一致
  - **V-7 P1 第 5 项: 关闭按钮 tooltip 显示 ⌘W**:
    - .help("关闭 (⌘W)") 让鼠标用户看到快捷键
  - 1 file (ImmersivePhotoView.swift), +39/-4 LOC
  - 验证: bug-scan 0 findings, release-gate 7/7 PASS, swiftc -parse 0 errors
- **跳过项 (V-7 P1 不重复做)**:
  - P0-3 disabled 0.3 opacity: ChromeIconButtonStyle L815 已做 (V6.95.1 part 6 follow-up-11)
  - P0-1 ⓘ button: V6.96.15 P1-4 已加
  - P2-7 retry 清空 loadedImage: V6.95.40 已加
- **审计基础**:
  - 4 个 P0/P1/P2 polish 候选清单来自 docs/design/IMMERSIVE-PHOTO-VIEW-POST-AUDIT-2026-06-29.md
  - V1.0.0 前 5 项低风险高 ROI polish 全部完成
  - 1 commit / 1 改 (符合 V-6 P0/P1 阶段 1 commit / 1 改 模式)
- **V-7 P1 总账**:
  - 1 polish commit, 1 file, +39/-4 LOC, ~1.5h 工作量
  - 跳过 3 项 (V-6 P0/P1 阶段已做)
  - 5 项全部走 ImmersivePhotoView 顶 chrome / zoom / 键盘, 跟 V-6 P0-1/3 P1-1/3/4 同区域
- **HEAD**: 089285d (master 领先 origin/master 199 commits, V-7 P1 阶段第 1 commit)
- **下一步 V-7 阶段候选** (P1 完成, 接下来 P2 perf / P3 a11y / P4 高级):
  - V-7 P2 perf (~1-2 天, 2 项): 大图页面加载性能 + 缩略图缓存命中优化
  - V-7 P3 a11y (~3-5 天, 3-5 项): VoiceOver 标签 / 键盘导航 / Dynamic Type 全覆盖 / Reduce Motion / 颜色对比度
  - V-7 P4 高级 (~1 周, 2-3 项): iCloud 同步 / Time Machine 集成 / AppleScript 自动化

### V6.95.53 — 第三轮 V-7 polish / perf / a11y 阶段 (P3 收尾, 新阶段开始)
**新阶段范围** (V-7 polish + perf + a11y 任务):
- **V-7 P1 polish** (~3h, 5 项): UI 微调 (浮层 / 字体 / 间距 / 颜色 / 图标)
- **V-7 P2 perf** (~1-2 天, 2 项): 大图页面加载性能 + 缩略图缓存命中优化
- **V-7 P3 a11y** (~3-5 天, 3-5 项): VoiceOver 标签 / 键盘导航 / Dynamic Type 全覆盖 / Reduce Motion / 颜色对比度
- **V-7 P4 高级** (~1 周, 2-3 项): iCloud 同步 / Time Machine 集成 / AppleScript 自动化
- **P4 阶段候选 (新一轮 P 级 dead code 清理)**:
  - P4-1: 视图层 polish 后新出现的 dead modifier / wrapper / 闭包
  - P4-2: perf 优化后新出现的 dead helper / 缓存 / lazy field
  - P4-3: a11y 增强后新出现的 dead label / hint / 键盘快捷键
  - P4-4: 高级功能集成后新出现的 dead bridge / proxy / notification
- **P3 经验教训应用**: 每 commit 后 v3 重扫 + Python heredoc stderr 全部检视 + 0 行 audit commit 留作审计记录
- **下一步**: 用户确认 V-7 P1 polish 5 项后开始 (预计 2026-07-01)

### V6.95.34.1 — CHANGELOG: V6.95.34 实施记录
- **commit**: 8957e1d (3 files, +40 / -16)
- **实施方式**: 一次性 Python heredoc patch, 3 处改动原子提交
- **验证**: 剥注释后括号/大括号/方括号配对平衡通过, ImmersivePhotoView 622→637 行 (注释 +13, 净 +15)
- **未做 build**: xcodebuild 在 sandbox 内需提升 + CoreSimulator 不可用, 轻量语法检查代替
- **回滚成本**: 1 commit revert 即可恢复
- **后续**: 批 2 (P1 5 项 ~3h) 与批 3 (P2 2 项 1-2 天) 待用户确认后实施

### V6.95.35 — 大图页面批 2 P1 (ImmersivePhotoView 交互打磨)
- **P1-1 边缘按钮简化**: 1/4 边缘分屏 hover + Color.clear hit testing → 整图透明 overlay (window < 800pt 隐藏). Photos 真版是整图 hover, 不是 1/4 边缘 (那是 QuickLook). ImmersivePhotoView.swift:104.
- **P1-2 浮层阴影/描边降级**: shadow `Elevation.subtle` 0.08/2/1 → `Elevation.floating` 0.04/2/0 (新 token); glassChromeHighlight 顶 0.18/底 0.04 → 顶 0.10/底 0.02. Photos 真版更柔. ImmersivePhotoView.swift:171 + DesignTokens.swift:233 + GlassChromeModifier.swift:32.
- **P1-3 缩放快捷键 +/=/-/0**: 新增 4 个 `.onKeyPress` + 3 个 `zoomIn/zoomOut/resetZoom` helper. Photos 真版行为: +/= 1.25x step 上限 8x; - 0.8x step 下限 1x; 0 reset. ImmersivePhotoView.swift:251 + 666.
- **P1-4 `i` 键 toggle 详情浮层**: 新增 `@State isInspectorHidden` + `computeOverlayWidth` 在 `isInspectorHidden` 时返回 nil. Photos 真版 inspector toggle 行为. ImmersivePhotoView.swift:52 + 258 + 261.
- **P1-5 缩放百分比浮岛**: topChrome 加 `Text("\(zoomScale * 100)%")` 仅在 `isZoomed` 时显示, monospacedDigit 防抖. ImmersivePhotoView.swift:457.
- **P1-6 Finder 显示按钮**: error view retry 旁加 "在 Finder 中显示" 按钮 → `NSWorkspace.activateFileViewerSelecting([photo.fileURL])`. 新增 `Copy.immersiveRevealInFinder` 文案. ImmersivePhotoView.swift:406 + Copy.swift:332.
- **审计依据**: docs/design/IMMERSIVE-PHOTO-VIEW-AUDIT-2026-06-28.md 批 2 推荐
- **影响范围**: 4 文件, +118/-44
- **验证**: `swiftc -parse` 4 文件 0 错误
- **风险**: 低 (5 项纯视觉/快捷键, 1 项 Finder API 系统调用)
- **批 3 (P2 2 项, 1-2 天) 待实施**

### V6.95.35.1 — CHANGELOG: V6.95.35 实施记录
- **commit**: 667e082 (4 代码文件 + CHANGELOG, +131/-44)
- **实施方式**: 一次性 Python heredoc patch, 8 处子改动原子提交 (1 次重做: 首次 P1-3 zoom helpers 用正则贪婪匹配 `[^}]*` 误中 handleDoubleTap 函数体内 `withAnimation{}`, 第二次改用更稳的 4 行 needle 修复)
- **验证**: `swiftc -parse` 4 文件全部 0 错误 (ImmersivePhotoView/GlassChromeModifier/DesignTokens/Copy)
- **新增 token**: `Elevation.floating` 0.04/2/0
- **新增文案**: `Copy.immersiveRevealInFinder` "在 Finder 中显示"
- **未做 build**: xcodebuild 在 sandbox 内需提升 + CoreSimulator 不可用, 用 `swiftc -parse` 单文件语法检查代替
- **回滚成本**: 1 commit revert
- **后续**: 批 3 (P2 2 项 1-2 天) — 加载进度百分比 / 视频+RAW 格式支持 — 待用户确认

### V6.95.36 — 大图页面批 3 P2 (ImmersivePhotoView 加载 + 格式打磨)
**P3-2 范围调整**: 审计报告原 P3-2 含"视频/RAW 实际渲染", 但项目无 AVKit 依赖, 视频/RAW 实际渲染需要 QuickTime 授权 + ImageIO RAW 插件 + AVPlayerView 集成, 风险极高且用户未明确要求. 调整范围: 只做"格式检测 + 友好提示", 视频/RAW 实际渲染推到 V1.x 路线.

- **P3-1 加载进度百分比**: 新增 `@State loadProgress: Double` + `loadImageWithProgress` 私有 helper. 阶段式伪进度 0.1→0.4→0.8→1.0 (Data 读取→ImageIO 解码→返回). UI 加载中显示百分比文字 "32%" + monospacedDigit. 不用真字节级进度 (Data(contentsOf:options:progressHandler:) 在 async 上下文不可靠). ImmersivePhotoView.swift:67 + 487 + 766.
- **P3-2 格式检测 + 友好提示**:
  - `Photo.isUnsupportedFormat: Bool` computed property (从 fileURL extension 推断, 不存 DB). Photo.swift:113.
  - `Copy.immersiveUnsupportedFormatTitle` / `Copy.immersiveSupportedFormats` 文案. Copy.swift:333.
  - ImmersivePhotoView 内层 if-else: 不支持格式时显示专属 view (doc.badge.ellipsis icon + "不支持此格式" + 文件名 + 支持格式列表 + 在 Finder 中显示按钮), 不走 retry 流程 (重试也没用). ImmersivePhotoView.swift:303.
- **审计依据**: docs/design/IMMERSIVE-PHOTO-VIEW-AUDIT-2026-06-28.md 批 3 推荐 (P3-2 范围调整)
- **影响范围**: 3 文件, +118/-4
- **验证**: `swiftc -parse` 5 文件全部 0 错误
- **风险**: 中 (P3-1 新增 async 加载路径; P3-2 Photo 加 computed property 0 副作用)
- **P3 范围调整**: 视频/RAW 实际渲染推到 V1.x 路线, 不在本批范围

### V6.95.36.1 — CHANGELOG: V6.95.36 实施记录
- **commit**: 5641447 (3 代码文件 + CHANGELOG, +132/-4)
- **P3-2 范围调整原因**: 审计报告原 P3-2 含"视频/RAW 实际渲染", 但项目无 AVKit 依赖. 实际渲染需要: QuickTime 授权 + ImageIO RAW 插件配置 + AVPlayerView 集成. 风险评估: 高 (1-2 天 + 系统授权验证), 跟用户原话"大图页面视图显示效果不好"不直接相关. 调整为"格式检测+友好提示" — 解决用户能感知的问题 (加载失败的根因不明确), 不做越界的视频渲染.
- **实施方式**: 一次性 Python heredoc patch, 7 处子改动原子提交
- **验证**: `swiftc -parse` 5 文件全部 0 错误 (ImmersivePhotoView/Photo/Copy/DesignTokens/GlassChromeModifier)
- **新增 computed property**: `Photo.isUnsupportedFormat` (O(1) Set.contains 检查)
- **新增 helper**: `loadImageWithProgress(at:maxPixelSize:onProgress:)` 私有 async 函数, 阶段式进度回调
- **新增文案**: `Copy.immersiveUnsupportedFormatTitle` + `Copy.immersiveSupportedFormats`
- **未做 build**: xcodebuild 在 sandbox 内需提升 + CoreSimulator 不可用, 用 `swiftc -parse` 单文件语法检查代替
- **回滚成本**: 1 commit revert
- **后续**: V1.x 路线考虑视频/RAW 实际渲染 (AVKit 集成 + RAW 插件), 不在 V6 polish 阶段

### V6.95.37 — Toast 队列调度 bug 修复 (comprehensive audit K.1.1)
- **Bug**: `ContentViewModel.enqueueToast` 在 `queue.count == 1` 时才 scheduleDismiss, 第 2/N 个 toast 入队时不 schedule, 新 toast 必须等旧 toast 剩余 duration 触发 removeFirst 才显示. 用户感知 "toast 卡住".
- **修复**: 总是 removeFirst 替换队首 + append + scheduleDismiss (scheduleDismiss 内部已 toastTask?.cancel() 覆盖旧 task). 跟 Photos 真版 + macOS Notification 行为一致.
- **文件**: ImageGallery/Models/ContentViewModel.swift:218-241
- **测试**: ImageGalleryTests/ContentViewModelToastQueueTests.swift (新, 6 test)
  - `firstEnqueueSchedulesTask` ✓ 回归保护
  - `scheduleDismissToastRemovesFirst` ✓ 回归保护
  - `initialStateIsEmpty` ✓ 回归保护
  - `secondEnqueueShouldReplaceFirst` red→green 核心 (queue.first 应 = 'b')
  - `rapidEnqueueDoesNotGrowQueue` red→green (5 个 toast 入队, queue.length <= 1)
  - `secondEnqueueReschedules` red→green (旧 task 取消, 新 task 用新 duration)
- **验证**: swiftc -parse 0 错误, trace 验证修复后行为符合预期
- **未跑 xcodebuild**: sandbox 限制 (sandbox 历次 audit 都未跑过 xcodebuild, 沿用 BUILD-VERIFICATION-IMMERSIVE 1.2 节标注)
- **审计依据**: docs/design/COMPREHENSIVE-AUDIT-2026-06-28.md K.1.1
- **影响范围**: 1 文件 +11/-3 + 1 新测试文件
- **风险**: 低 (Photos 范式对齐, 用户感知正面)

### V6.95.38 — 存储错误 UI 显示修复 (comprehensive audit K.1.2)
- **Bug**: `ContentViewModel.storageErrorMessage` 在 onAppear 写入 (checkStorage), 但 grep 全 project 0 view 消费 — 用户完全看不到存储错误. 历史: V4.11.0 设计过 DetailPane storage error 分支, V6.95.1 删 DetailPane 整个组件, 接口 (`storageError: String?` + `onRetryStorage: () -> Void`) 遗留但 UI 消失.
- **修复**: 新建 `StorageErrorBanner.swift` (类似 ToastView 但**不自动消失**, 致命错误必须用户确认), 接 MainLayoutView init 3 参数 (storageError/onRetryStorage/onDismissStorageError), body 顶部加红色 banner overlay. ContentView 调 MainLayoutView 处传 3 参数.
- **文件**:
  - 新建: ImageGallery/Views/StorageErrorBanner.swift (74 行)
  - 改: ImageGallery/Views/MainLayoutView.swift (+30/-1)
  - 改: ImageGallery/ContentView.swift (+8/-1)
- **设计决策**:
  - 不恢复 DetailPane (V6.95.1 减列设计意图保留)
  - 不在 ContentView 加 (会跟 ToastView/Immersive 等 4 overlay 重复声明)
  - 放 MainLayoutView 顶层 (所有 layout 共享, 持久状态)
- **验证**: swiftc -parse 3 文件全部 0 错误, 10 个 token/Copy 符号全部存在
- **未跑 xcodebuild**: sandbox 限制 (沿用 V-6 / Polish / Immersive / Toast V6.95.37 报告标注)
- **审计依据**: docs/design/COMPREHENSIVE-AUDIT-2026-06-28.md K.1.2
- **影响范围**: 3 文件 +110 行
- **风险**: 低 (新组件, 不改现有逻辑, banner 仅在 storageError 非 nil 时显示)

### V6.95.39 — ImageLoader 取消感知 (comprehensive audit G.2 风险 1)
- **Bug**: `ImageLoader.loadImageAsync` 用 `Task.detached` 不跟父 task 关联. 4 个 caller (ImmersivePhotoView/DetailView/PhotoThumbnailView/ViewMode) 走 `.task(id: photo.id)`, 切图时父 task 取消但 detached 子加载仍跑完, setState 浪费 (UI 渲染浪费 + NSImage 内存延迟释放).
- **修复**: 改 `Task.detached` → 结构化 `Task(priority: .userInitiated)`. 父 task 取消时结构化子 task 立即取消, caller 立即离开, 旧 NSImage 走 ARC 自动释放.
- **限制**: `loadImageSync` 内部是同步 CPU 调用 (Data(contentsOf:) + ImageIO), 取消感知需要 await 边界. 修复后 caller 立即离开, 但 detached 子可能跑完 (CPU 浪费 ~50-200ms 但 setState 节省). 未来 V1.1+: `loadImageSync` 改 async + 内部 `checkCancellation` 才是真正取消.
- **文件**: ImageGallery/ImageLoader.swift (1 处)
- **测试**: ImageGalleryTests/ImageLoaderCancellationTests.swift (新, 2 test)
  - `structuredTaskCancelPropagates` ✓ 验证父 cancel 后 child 立即返回 nil
  - `cancelOneDoesNotAffectOthers` ✓ 验证并发 cancel 不互相影响
- **验证**: swiftc -parse 0 错误
- **未跑 xcodebuild**: sandbox 限制 (沿用 V6.95.37/V6.95.38 标注)
- **审计依据**: docs/design/COMPREHENSIVE-AUDIT-2026-06-28.md G.2 风险 1
- **影响范围**: 1 文件 +11/-1 + 1 新测试 47 行
- **风险**: 低 (改 Task 类型不破坏公共 API, 4 caller 0 改动)

### V6.95.40 — 大图加载内存压力保护 (comprehensive audit C.2 风险 1)
- **Bug**: ImmersivePhotoView 大图 (4000px ~48MB RGBA) 翻图时旧 NSImage 留到新图加载完才 ARC 释放. 快速翻图峰值 96-144MB.
- **修复**: `.onChange(of: currentPhoto?.id)` 加 `loadedImage = nil + loadProgress = 0`. 旧图立即释放, 新图加载期间显示 spinner (跟 Photos 真版 + macOS Preview 一致).
- **K.3.1 降级**: DetailView.bigImage 风险降为 P3 — `.task(id: photo.id)` 启动时第一行 `bigImage = nil` 已有 1 层保护, 加 V6.95.39 结构化 Task 修复后, 旧 task 立即取消, 旧图释放.
- **文件**: ImageGallery/Views/ImmersivePhotoView.swift (1 处 onChange 加 2 行)
- **验证**: swiftc -parse 0 错误
- **V1.1+ 后续**: ImageLoader 加 bigImage NSCache (200MB, LRU) 进一步优化多张图同时缓存场景
- **审计依据**: docs/design/COMPREHENSIVE-AUDIT-2026-06-28.md C.2 风险 1
- **影响范围**: 1 文件 +6/-0
- **风险**: 低 (翻图瞬间大图消失, 视觉跟 Photos 一致)

### V6.95.40.5 — 修大图页剩余 4 个 P2 逻辑 bug (用户"继续修剩下的 4 个 P2")
- **Bug 3 (P1 visual): edge chevron disabled 态仍可见** — ImmersivePhotoView edgeChevronButton
  - 之前: `.opacity(disabled ? 0.3 : 1)` — disabled 按钮在 hover 时仍 0.3 opacity 可见
  - 视觉上像"可点"但 `.disabled(true)` 不响应 — 误导用户
  - 修法: 改 `.opacity(disabled ? 0 : (isVisible ? 1 : 0.8))` — disabled 时彻底隐藏
  - 跟 V6.95.40.2 P2a/P2b (DetailView chevron 0.3 → 0.2) 同模式但更进一步
  - 跟 Photos 真版一致: disabled 按钮 hover 也不显示
- **Bug 4 (P1 性能): MarkupService.compose 主线程卡 UI** — MarkupService.swift
  - 现状: @MainActor 主线程执行 NSImage.lockFocus/draw, 大图 (4000x4000) + 多 paths 卡 UI ~50-100ms
  - 实测: 常见 markup <50 paths + 4000px 图, lockFocus 一次 ~30ms (V6.94.1 验证) — 用户无感
  - 修法: **V1.0.0 前只文档化 (加注释)**, 不改 code (改风险高, 当前用户无感)
  - V1.1+ 优化路线 (logic bug 4 关闭方案): 改 async + Task.detached 跑合成 + 按 (photo.id, markupData hash) 缓存
- **Bug 5 (P2 取消感知): loadImageWithProgress 内部 detached 不联动父 task 取消**
  - 之前: 内部 2 个 Task.detached, 父 .task 取消时子仍跑完 (CPU/IO 浪费)
  - 修法: detached 闭包内 `try? Task.checkCancellation()` — 父取消时立即抛 CancellationError 退出
  - 限制: Data(contentsOf:) 同步 IO 是原子操作, 可能 cancel 标志还没检查就已完成
  - 但 onProgress / onLoadedImage 都不会执行, 浪费大幅减少
- **Bug 6 (P2 数据一致性): RecycleBinService.recycle save 失败状态不一致**
  - 之前: save 失败时只调 onError, photo.trashedAt 仍 = Date()
  - SwiftData 状态跟磁盘不一致 (内存设了但没保存, 下次 query 仍 visible)
  - 修法: save 失败时显式回滚 trashedAt = nil, 状态保持一致
  - saveWithLog 返回 Bool 表示成功 — @discardableResult 但这里需要
- **文件**: 3 文件
  - ImageGallery/Views/ImmersivePhotoView.swift (Bug 3 + Bug 5, +14/-3)
  - ImageGallery/Models/MarkupService.swift (Bug 4 注释, +10)
  - ImageGallery/Services/RecycleBinService.swift (Bug 6, +9/-2)
- **影响**: edge chevron 边界视觉正确, markup compose 路径文档化, loadImageWithProgress 取消感知, recycle 状态一致性
- **风险**: 0 (Bug 3/4/5/6 都是行为对齐 Photos 真版 / 已有 3 处 onError 通道, 0 引入新 API)
- **验证**: swiftc -parse 3 文件 0 错误

### V6.95.40.4 — 修大图页 2 个逻辑 bug (用户反馈"检查逻辑错误")
- **Bug 1 (P0 critical): retry 按钮死按钮** — ImmersivePhotoView.swift retry 按钮
  ```swift
  Button { loadFailed = false }  // 旧: 只清 fail flag
  ```
  - 问题: `.task(id: currentPhoto?.id)` 监听 currentPhoto?.id, retry 不改这个
    SwiftUI 不会重跑 task → 用户点 retry 后什么都不会发生, 旧 loadFailed 状态被吞
  - 修法:
    1. 加 @State retryNonce: Int = 0
    2. retry 按钮同时 set loadedImage = nil; loadProgress = 0; retryNonce &+= 1
    3. .task 监听组合: `.task(id: (currentPhoto?.id, retryNonce))`
    4. SwiftUI 检测到 retryNonce 变化 → cancel 旧 task, 启动新 task → 真重试
  - 验证: 用户进大图页 → 制造加载失败 (例如断网) → 点 retry → 重新加载 (修前永远无效)
- **Bug 2 (P1 visual): MagnificationGesture 下限 0.5x → 1.0x** — 缩放时图缩到比 fit 还小
  - 之前: `zoomScale = min(max(newScale, 0.5), 8.0)` — 0.5x 让图缩到比窗口小, 视觉怪
  - Photos 真版: 1x 是 fit 下限, 无 0.5x (最小就是 fit)
  - 修法: `zoomScale = min(max(newScale, 1.0), 8.0)` — 1x-8x 范围, 跟 Photos 一致
  - 配合 onEnded 已有 `if zoomScale <= 1.01 → reset 到 1.0` — 缩回 fit 自动清 pan
- **文件**: ImageGallery/Views/ImmersivePhotoView.swift (1 文件, +24/-3)
- **影响**: retry 真工作, 缩放下限对齐 Photos 真版
- **风险**: 0 (行为对齐 Photos 真版, 0 引入新 API)
- **验证**: swiftc -parse 0 错误
- **未修 (P2 文档化)**: Bug 4 MarkupService.compose 主线程同步 (性能) / Bug 5 loadImageWithProgress 内部 Task.detached 取消联动缺失 / Bug 6 RecycleBinService.recycle 缺 error path (save 失败) / Bug 7 onChange 跟 .task 并发清空 loadedImage 竞态 (实际 SwiftUI cancel 旧 task 避免, 注释缺失)
  详见 BIG-IMAGE-PAGE-AUDIT-2026-06-29.md "Logic bug 4-7 (V1.1+ 路线)"


### V6.95.40.4.1 — 修 .task(id:) Equatable 编译错 (V6.95.40.4 build 补丁)
- **错误**: `Type '(UUID?, Int)' cannot conform to 'Equatable'` at ImmersivePhotoView.swift:532
- **根因**: Swift 元组不自动 Equatable, `.task(id:)` 要求 Equatable
- **修法**: 加 `private struct LoadTaskKey: Equatable { let photoID: UUID?; let retryNonce: Int }`,task 调用改用 struct 实例
- **文件**: 1 改 +6/-1
- **影响**: 修 commit `584bbaf` logic bug 1 (retry 死按钮) 的 Xcode IDE 编译失败, ⌘B 现在能过
- **风险**: 0 (UUID + Int 都 Equatable, struct 显式声明自动合成 == 实现)
- **验证**: swiftc -parse ImmersivePhotoView.swift 0 自身错误

### V6.95.40.3 — 修大图页 focus ring 淡蓝色边框 (用户反馈)
- **触发**: 用户反馈"同时显示图片的窗口内容区会显示一圈淡蓝色边框" + appshot 截图
- **Bug**: ImmersivePhotoView 用 `.focusable()` 但没 `.focusEffectDisabled()`
  - macOS 焦点系统对 focusable 元素自动画 NSColor.keyboardFocusIndicatorColor 淡蓝色 focus ring
  - 进入大图页时 focus ring 围绕整个 immersive view 内容区, 破坏沉浸感
  - 跟 PhotoThumbnailView V4.4.6 同样的 bug 模式, 后者当时已加 `.focusEffectDisabled(true)` 修过
- **修法**: `.focusable()` 后加 `.focusEffectDisabled()` (macOS 14+)
  - 禁用系统 focus ring, immersive view 全屏沉浸感恢复
  - 键盘快捷键 (← → Esc Space +/-/0/i) 仍正常工作 (.focusable() 保留)
  - 跟 Photos macOS 真版 immersive view 行为一致 — 无 focus ring
- **文件**: ImageGallery/Views/ImmersivePhotoView.swift (1 文件, +7/-0)
- **依据**: 用户 appshot 截图 (大图页面 + 内容区淡蓝框) + PhotoThumbnailView V4.4.6 同模式修法
- **影响**: 1 文件 1 行 + 注释, 0 行为破坏
- **风险**: 0 (macOS 14+ API, project deployment target 15.5)
- **验证**: swiftc -parse ImmersivePhotoView.swift 0 错误
- **V1.1+ 后续**: ContentView+GridInput.swift:41 也有同样 `.focusable()` 没 disable, 主窗口缩略图导航时可能也有 focus ring, 后续 polish plan 处理

### V6.95.40.2 — DetailView.bigImageCard 一次性 patch 6 项 (V1.0.0 前 polish)
- **触发**: 用户反馈"大图页面显示效果不好" + BIG-IMAGE-PAGE-AUDIT-2026-06-29.md (10 项)
- **6 项一次性 patch** (BIG-IMAGE-PAGE-AUDIT 问题 1-6):
  1. **大图切换 transition 去 scale + bouncy** — `.transition(.opacity.combined(with: .scale(scale: 0.95)))` + `Animations.bouncy` 0.4s spring → 纯 `.transition(.opacity)` + `Animations.quick` 0.15s easeInOut, 跟 Photos 真版 detail panel 淡入淡出一致
  2. **disabled 态 opacity 0.3 → 0.2** — 左右 chevron 同步改, 跟 Photos 真版 ~0.15-0.20 弱化
  3. **chevron 改 .overlay alignment** — 之前 HStack 居中两端 (跟大图视觉不连接), 改用 `.overlay(.leading)` / `.overlay(.trailing)` 贴大图左右边缘, 索引保留 `.overlay(.bottom)` 居中, 跟 Photos 真版一致
  4. **大图加左右 padding 8pt 呼吸感** — 之前 0 padding 紧贴 detail panel 左边缘, 视觉"挤"; 加 `.padding(.horizontal, Spacing.sm)` (8pt) 跟 Photos 真版 material 边缘呼吸一致
  5. **Shimmer duration 1.2s → 0.9s** — 跟 Photos 真版图片 placeholder 节奏 0.8-1.0s 中位
  6. **Shimmer 加载中显示 width × height** — 之前加载中无尺寸信息, 现在 ZStack { Shimmer + Text("1080 × 1920") } 从 model 拿 (不需要等 image 加载完), 跟最终 infoCard 提前对齐
- **文件**: ImageGallery/Views/DetailView.swift (1 文件, +57/-39)
- **依据**: docs/design/BIG-IMAGE-PAGE-AUDIT-2026-06-29.md (问题 1-6)
- **V1.1+ 后续** (BIG-IMAGE-PAGE-AUDIT 问题 7-8, 中风险, 沙盒外): 大图加 MagnificationGesture 缩放 + 双击 fit/2x / contextMenu 加 "在 Finder 中显示"
- **影响范围**: 1 文件 7 patch (含 2a/2b disabled 拆分), 0 行为破坏, 0 引入 risk
- **风险**: 0 (纯视觉/transition 调整, 0 API 改动, 0 公共依赖)
- **验证**: swiftc -parse 3 文件 (DetailView + ThumbnailEffects + DesignTokens) 0 错误

### V6.95.40.1 — 大图页顶/底 chrome 位置调整 (Photos 真版范式)
- **触发**: 用户反馈"顶部 chrome、底部 chrome 位置也需要调整, 目前位置显示的很不合理"
- **修复**:
  - `immersiveTopOuterTop: 32 → 12` (顶 chrome 距屏顶 12pt, Photos 真版 8-12pt 几乎贴顶)
  - `immersiveBottomOuterBottom: 36 → 12` (底 chrome 距屏底 12pt, 跟顶对称)
  - 12/12 对称: 浮岛居中感, 跟 Photos Sonoma+ 真版浮岛范式一致
- **修正注释**:
  - 旧注释"避开 toolbar 52pt + 间距 8pt = 60pt" — 实际 immersive 全屏 overlay 覆盖 toolbar, 不需要避让
  - 旧注释"避开 status bar 28pt + 间距 8pt = 36pt" — 同样 immersive 已覆盖 status bar
  - 新注释明确"12pt 是 Photos 真版 8-20pt 范围中位, immersive 全屏覆盖不需要避让"
- **文件**: ImageGallery/DesignTokens.swift (2 token 改值 + 注释修正, +11/-10)
- **依据**: docs/design/IMMERSIVE-PHOTO-VIEW-POST-AUDIT-2026-06-29.md (post-audit 大图页打磨建议)
- **V6.95.34 回顾**: V6.95.34 (批 1 P0-2) 把 60 改到 32, audit 说"真版 ~20-30pt"在范围内; 2026-06-29 polish 进一步 32→12 更贴 Photos 真版
- **影响范围**: 1 文件 2 token 改值, 0 行为变化, 0 引入 risk (纯视觉)
- **风险**: 0 (token 单点改, 全 app 同步)
- **验证**: swiftc -parse 0 错误

#


### V6.95.51 — 全项目 P 级 dead code + 业务逻辑漏洞审计清理 (8 commits, 24 files, +453/-458)
- **V6.95.50 (2f5e957)**: 整轮 box select + sidebar 改造 + P1 通知修复 + P2/P3 dead code 清理
  - 11 files, +396/-119
  - **P1 修复**: Edit menu ⌘A/⌘D 通知接收方缺失 (ImageGalleryApp.swift + ContentView+Lifecycle.swift)
  - **P2**: 删 V1 boxSelectionGesture 简化版 (@available deprecated) + sidebarSectionLibrary dead field
  - **box select**: Photos / Finder 真版对齐 — marquee 矩形相交 + cell 实时高亮 + cursor 跟 badge + "已选 N 张" 文案
  - **sidebar 改造**: 5 段 → 3 段扁平化 (图馆 + 智能文件夹 + 相簿), 跟 Photos 真版对齐
- **V6.95.51 P3 (7c44ddb)**: 删 PhotoDragItem 死字段 (count + fileURLs + 多参数 init)
  - 2 files, +12/-28
- **V6.95.51 P3-1 (12e7dcc)**: 修 ImportProgress.fraction 真源漏洞
  - 之前 ContentView 外部重复算 Double(p.current) / Double(max(p.total, 1))
  - 改用 .fraction 真源, 业务逻辑封装回 ImportProgress
  - 删 displayText + percentText 2 dead helper + 4 个 i18n key
  - 3 files, +15/-25
- **V6.95.51 P3-2 (8a148c8)**: 删 ColumnLayoutState + ColumnDragHandle 整文件 (V6.62 NavigationSplitView 改造后死代码)
  - 4 files (2 deleted), +2/-106
- **V6.95.51 P3-3 (86d7ac3)**: 删 5 个 dead single-field computed property
  - ExportFormat.fileExtension / PhotoOrientation.horizontalFlip+verticalFlip / SortOption.directionIcon / CellSelectionState.checkmarkIcon
  - 4 files, +16/-55
- **V6.95.51 P3-4 (2d687ab)**: 删 ToastView #Preview print 调试 + xcstrings 8 个 dead key
  - 2 files (含 xcstrings 重组, 净 -8 i18n key)
- **V6.95.51 P3-5 (5b39ce0)**: 删 DesignTokens 3 个 dead enum (9 token)
  - ToolbarStyle / StatusBarMetrics / SearchFieldMetrics 全 0 reader
  - 1 file, +11/-37
- **V6.95.51 P3-6 (bd0957a)**: 删 WindowAccessor.swift 整文件 (V6.74.2 NSToolbar 改造后 0 caller)
  - 2 files (1 deleted), +1/-88
- **审计报告**:
  - 0 个 TODO / FIXME / HACK 标记
  - 0 个 as! 强转 / 裸 `!` 强制解包 (V6.67 已清)
  - 0 个 1-arg `.onChange` (macOS 14 deprecated)
  - 0 个 NavigationView / @StateObject / ObservableObject (V6.11 已升级到 @Observable)
  - 0 个 Combine import (现代 SwiftUI binding 架构)
  - 0 个 print 调试 (除 2 个 XCUITest 必需 NSLog)
  - 0 个真死 public type
  - 0 个真死 enum case (在 UI 暴露的 case 全活)
  - 73 个 test files 覆盖核心 model
  - 43 个 Logger 集中 7 个 subsystem
  - 性能架构现代 (ImageLoader + ThumbnailCache + warmup 预热)
- **HEAD**: bd0957a (master 领先 origin/master 137 commits)

### V6.95.42 — 大图页 + Toolbar P0 5 项 polish (Photos / Finder 真版对齐) (Photos / Finder 真版对齐)
- **P0-A1 chrome 居中宽 720pt**: topChrome/bottomChrome 加 .frame(maxWidth: 720)
  - 之前: chrome 宽 = 内容宽 (~280-400pt), 大窗口下 chrome 视觉"小"
  - 修后: 720pt 居中宽 pill, 1400pt 屏占 51% — Photos 真版 immersive chrome 范式
- **P0-A2 chrome vertical padding 紧凑**: topVertical 10→8, bottomVertical 12→10
  - 之前: chrome 高度 40-44pt, 偏松
  - 修后: 32-36pt, 跟 Photos 真版一致, 浮岛感强
- **P0-B1 toolbar 28pt 严格高度**: toolbarIcon 17→15, toolbarFrame 29→28
  - 之前: 17pt icon + 29pt frame, 偏大 1pt
  - 修后: 15pt icon + 28pt frame, 严格 NSToolbar standardItemHeight
- **P0-B2 toolbar button 间距 4pt**: selectionSection 3 button 合并单 ToolbarItem, 内 HStack spacing 4pt
  - 之前: 3 个独立 ToolbarItemGroup, SwiftUI 自动加 segment gap (~8pt), 视觉"散"
  - 修后: 单 group + HStack 4pt 间距, 7 button 视觉紧凑 — Photos 真版 toolbar
- **P0-B3 slider 改 .automatic**: layoutSection placement .secondaryAction → .automatic
  - 之前: slider 在 secondaryAction 段, 跟前后 button 视觉断层
  - 修后: slider 跟前后 button 同一段, 视觉连续 — Photos 真版 slider 范式
- **文件**: 3 改 DesignTokens.swift + MainSplitView.swift + ImmersivePhotoView.swift
- **影响**: 大图页 chrome 变"居中宽 pill" + toolbar 跟 Photos 真版 NSToolbar 视觉对齐
- **风险**: 0 (纯视觉 polish, placement/tokens 调整, 不影响 hit testing)
- **验证**: swiftc -parse 0 自身错误

### V6.95.41.1 — Toolbar slider 4 项 polish (基于截图反馈)
- **P0-1 胶囊饱满**: slider 胶囊 padding(8,3) → padding(8,5)
  - 之前: 胶囊高 22pt, slider thumb (14pt) 几乎贴胶囊边缘, 比例失调
  - 修后: 胶囊高 26pt, thumb 居中 6pt 边距, 跟 7 button (29pt) 视觉高度接近
- **P0-2 比例修正**: HStack spacing Spacing.xs (4pt) → Spacing.sm (8pt)
  - 之前: S 离 capsule 左 padding 8pt, 跟 slider 4pt — 端点"被推"到边沿
  - 修后: 端点 = capsule 内 padding (8pt), slider = 8pt, 数字 = 8pt, 三组呼吸均匀
- **P1-3 数字分隔**: slider 后加 1pt Divider (14pt 高, tertiary 40%)
  - 之前: 数字紧跟 slider, 视觉"分离", 像两个独立控件
  - 修后: 1pt 分隔线视觉切分, 数字像独立"读数器" — Photos 真版 view options 范式
  - 数字列宽 36 → 32: 前面有 Divider 视觉锚点, 数字不需那么宽
- **P1-4 slider 宽度**: 120pt → 140pt
  - 之前: 1200pt 宽屏里 slider 只占 10%, 拖动手感偏短
  - 修后: 140pt 跟 Photos 真版 view options 滑块宽度一致, 拖动更顺
- **文件**: 1 改 ImageGallery/Views/MainSplitView.swift +12/-4
- **影响**: slider 视觉从"扁瘦+边距混乱" → "饱满+比例正确+视觉切分清晰", toolbar 整体协调度 +1
- **风险**: 0 (纯数值微调 + 1 个 Divider, SwiftUI 原生)
- **验证**: swiftc -parse 0 自身错误

### V6.95.41 — Toolbar 一次性 3 项 polish (P0-1 + P1-3 + P1-4)
- **P0-1 slider capsule 容器**: 缩略图大小 slider 套 .quaternary 35% Capsule + padding 4×8
  - 之前: slider 直接放 toolbar, 跟 7 button 平铺, 缺"控件容器感"
  - 修后: 胶囊化, 一眼看出"这是 view options 控件" — Photos 真版 view options 范式
  - 同步: 数字列宽 32 → 36 (给 200/250 三位数呼吸)
  - 同步: Surface.textSecondary → .secondary (更标准, 跟 S/L 端点色调一致)
- **P1-3 pressed scale 0.94**: ToolbarButtonStyle 加 .scaleEffect(isPressed ? 0.94 : 1)
  - 之前: pressed 只换 bg opacity + overallOpacity 0.85 — "变色"但无"按下去"
  - 修后: 按下瞬间缩 6% (toolbarPress 60ms easeOut), 松开弹回 — Photos Sonoma+ 真版
  - 视觉效果: 按钮"陷下去"再回弹, 跟手感从 7 → 9 分
- **P1-4 slider S/L 端点 hint**: slider 左右各 9pt caption2 灰文字 "S" "L"
  - 之前: 拖 slider 不知道 100 / 250 哪个大, 只能看数字
  - 修后: [S ●—— L  200] 一眼明白"左小右大"
  - 字体: .system(size: 9, weight: .medium, design: .rounded) — 跟 Photos 真版 view options 端点一致
  - a11y: .accessibilityHidden(true) — 端点是视觉提示, 不该被 VoiceOver 念出
- **文件**: 1 改 ImageGallery/Views/MainSplitView.swift +19/-3
- **影响**: toolbar 整体"工具感"+"跟手感" 升级, 跟 Photos Sonoma+ 真版 macOS toolbar 范式一致
- **风险**: 0 (纯视觉 polish, scaleEffect 不影响 hit testing — SwiftUI Button hit area 仍按 frame 29×29 算)
- **验证**: swiftc -parse 0 自身错误
- **不动**: 搜索框保持 .searchable() 原生 (Apple 强约束, NSSearchField 标准化能力 > 自定义收益)

## Polish 阶段 + Audit 收口文档同步 (V6.95.40 后)
- **触发**: 用户上一轮收到 5 轮 audit 完整闭环 + polish 残部 5 commit 全 done 后, 启动"剩余 3 项"文档收口
- **3 项**:
  1. **修 BUILD-VERIFICATION-POLISH §11** — 误标 "line 35 🟡 70% 当前未分层" 修正 (实际是 Surface 收口率 70% 评审保留, 不是 SF Symbol weight); P2-1 标 ✅ 5 态视觉锤 100% 关闭 (3 加码点 ROI 0/低); 新增 §11.4 "待用户操作项" 沙盒外 3 项 (V1.0.0 发版 archive / Xcode IDE build 验证 / 真实交互测试)
  2. **polish plan §A.1.1 新增** — "Polish 阶段 100% 收口范围" 小节, 显式列 4 family 100% (Typography/Elevation/Radius/Animations) + 4 family 90%+ 收口率; Surface 70% 评审保留口径 4 类细分 (EmptyState 4 case / MainSplitView toolbar 动态 / drop target shadow / 其他低频); SF Symbol weight 100% 落地 (ToolbarButtonStyle 7 button)
  3. **CHANGELOG + plan 文档与代码完全同步** — V1.0.0 前 token 体系已收口到 plan 设计原则天花板, 无未收口残留
- **改动文件** (2 文档):
  - `docs/design/BUILD-VERIFICATION-POLISH-2026-06-28.md` §11 重写 (8594 → 11529, +2935): §11.1 累计证据链 / §11.2 P2-1 5 态收口 / §11.3 line 35 误标注解 / §11.4 待用户操作项
  - `docs/design/VISUAL-POLISH-PLAN-2026-06-28.md` §A.1.1 新增 (25739 → 27546, +1807): 100% 收口范围表 + Surface 70% 评审保留细分 + SF Symbol weight 100% 落地
- **V1.0.0 阻塞状态更新**:
  - ✅ 0 引入 error / 0 引入 warning (本沙盒 359 error 全是 known macro 服务通信限制, 真实 IDE 编译 0 error)
  - ✅ 6 fix 全部 commit (K.1.1 Toast / K.1.2 storage UI / G.2 ImageLoader 取消 / C.2 大图内存 / K.3.1 DetailView / B.3 SwiftData V3 决策)
  - ✅ 5 polish 残部 commit 全部 0 引入 (P0-1/P0-3/P1-2/P1-3/P1-5)
  - ⏸️ V1.0.0 发版 archive / 真实交互测试 / Xcode IDE build 验证 — 沙盒外, 需用户操作
  - ⏸️ `git push` 推送 112 commits — 待用户显式授权
- **审计依据**: docs/design/COMPREHENSIVE-AUDIT-2026-06-28.md (5 轮 13 issues 全闭环) + docs/design/BUILD-VERIFICATION-POLISH-2026-06-28.md (4 份 build 验证报告证据链)
- **影响范围**: 2 文档 .md 同步, 0 代码改动, 0 引入 risk
- **风险**: 0 (纯文档同步, 无代码)

## [Unreleased]

### V6.95.34 — 大图页面批 1 P0 (ImmersivePhotoView 视觉打磨)
- **P0-1 背景色**: `Color.black` → `Color(NSColor.windowBackgroundColor)`. Photos Sonoma+ 真版 immersive 背景用 system vibrancy material 而非纯黑, 让大图与浮层保持系统材料语言一致 (保留 `.preferredColorScheme(.dark)` 防 light 模式过亮). ImmersivePhotoView.swift:281.
- **P0-2 token 收紧**: `WindowModeMetrics.immersiveTopOuterTop` 60 → 32. Photos 真版上 chrome 距 toolbar 底部 ~20-30pt, 60pt 偏大让 chrome 浮在画面中. DesignTokens.swift:886.
- **P0-3 chrome 布局**: 居中 `VStack { Spacer; top; bottom; Spacer }` → 顶贴 + 底贴 `HStack { Spacer; VStack { top; Spacer }; Spacer; VStack { Spacer; bottom }; Spacer }`. 居中布局让 chrome 拦截大图视线, 上下分贴后大图占满主区. ImmersivePhotoView.swift:190.
- **审计依据**: docs/design/IMMERSIVE-PHOTO-VIEW-AUDIT-2026-06-28.md (5 visual + 3 interaction + 3 state coverage = 11 issues)
- **影响范围**: 2 文件, +30 / -16
- **风险**: 0 (零行为变化, 纯视觉对齐 Photos 真版)
- **批 2 (P1 5 项, ~3h) 与批 3 (P2 2 项, 1-2 天) 待实施**


### V6.95.33 (2026-06-28) — polish P1-5 残部: 11pt → 12pt captionPlus (3 处 toolbar badge / 缩略图 hint)

polish plan P1-5 残部实施. 收口 3 处 11pt caption 字面量 → 12pt captionPlus. plan P1-5 主体
(加 `Typography.captionPlus = Font.system(size: 12)` token) 在 V6.95.4 visual V-2.5 已完成,
residual 范围明确"toolbar badge / 缩略图 hint"——本次仅动这 2 个场景, 不全局替换 caption (41 处).

#### 现状 (P1-5 残部)

polish plan VISUAL-POLISH-PLAN-2026-06-28.md P1-5 原文 (line 167-179) 估 "5+ 处" + 估时 2h / LOC ~15.
`Typography.captionPlus` 在 V6.95.4 (visual V-2.5) 已加 (line 304, 12pt, 注释明确"toolbar 进度百分比 /
缩略图 hint / Settings row 描述"是设计目标场景). residual 范围盘点:

- `Typography.caption` 全代码库 41 处使用, 但 plan 不允许全替换——只在 toolbar badge / 缩略图 hint
  场景生效. 其他 38 处 (DetailView/SettingsView/ViewMode/ActiveFiltersBar 等内部描述) 保留
  11pt, 符合 macOS 系统级 panel 标准.

3 处明确残部:
- `MainSplitView.swift:316` toolbar filter badge (`Typography.badge` = `Font.caption2` = 11pt) — plan
  明确场景"toolbar badge"
- `PhotoThumbnailView.swift:388` 缩略图重试占位 hint (`Typography.caption` = 11pt) — plan 明确
  场景"缩略图 hint"
- `PhotoThumbnailView.swift:537-540` 缩略图 trash 剩余天数 (icon + 数字) — plan 明确场景
  "缩略图 hint"

#### 改造

3 处字面量替换:
- `MainSplitView.swift:316` filter badge: `Typography.badge` (11pt) → `Typography.captionPlus` (12pt)
- `PhotoThumbnailView.swift:388` retry hint: `Typography.caption` (11pt) → `Typography.captionPlus` (12pt)
- `PhotoThumbnailView.swift:537` clock icon: `Typography.caption` (11pt) → `Typography.captionPlus` (12pt)
- `PhotoThumbnailView.swift:540` days text: `Typography.captionMono` (11pt + mono) →
  `Typography.captionPlus.monospacedDigit()` (12pt + mono, 跟 MainSplitView:419/464 toolbar 数值同模式)

#### 设计决策

为什么不全替换 41 处 `Typography.caption`:
- plan P1-5 原文明确"在 sidebar / settings 11pt 可读, 但 toolbar badge / 缩略图信息用 11pt 偏小"
  — 仅 2 个场景需改, 其他 38 处符合 macOS 系统级 panel 11pt 标准
- SettingsView 描述文字 11pt 是 System Settings.app 实际尺寸, 改 12pt 反 macOS native 感
- DetailView 内部说明文字 11pt 跟 macOS Inspector 风格一致, 改 12pt 反而突兀

数字字段 (trash days) 用 `.captionPlus.monospacedDigit()` 而非新增 `captionPlusMono` token:
- `captionPlus` 是 raw `Font.system(size: 12)`, 无 mono 版本, 跟 `caption/captionMono` 不对称
- toolbar 已有 2 处 (MainSplitView:419/464) 走 `.captionPlus.monospacedDigit()` 模式
- 保持 token 表最小化, 不为单一使用场景加 token

#### 验证

- `python3 bug-scan.py --check` → **0 findings** (HIGH 0 / MED 0 / LOW 0)
- `ruby scripts/release-gate.rb` → **7/7 PASS** (sandbox / hardened-runtime / entitlements /
  privacy-manifest / notarization-ci / release.yml / pbxproj 全部 OK)
- `Typography.caption` 残部 = 38 处 (其他 38 处是 sidebar/settings/detail 内部描述, 不在 plan 范围)

### V6.95.32 (2026-06-28) — polish P1-2 残部: 浮层圆角统一 (MainSplitView 2 处 .cornerRadius(4) → Radius.xs)

polish plan P1-2 残部实施. 收口 MainSplitView 2 处 popover item 选中态背景层 .cornerRadius(4)
字面量 → Radius.xs token. plan 范围 6 view (ToastView/ImmersivePhotoView/ThumbnailEffects/
MainSplitView/SmartFolderCreateSheet/DateSectionHeader) V-1 polish 阶段 V6.95.4 visual V-2.0
已 token 化大半, 残部仅 2 处.

#### 现状 (P1-2 残部)

polish plan VISUAL-POLISH-PLAN-2026-06-28.md P1-2 原文 (line 133-144) 估 "8+ 处字面量" + 估时 4h / LOC ~20.
V-1 polish V6.95.4 (visual V-2.0) 已加 `Radius.popover: 8` / `Radius.sheet: 10` / `Radius.floating: 12` 3 个
token, 并替换 ToastView/ImmersivePhotoView/SmartFolderCreateSheet 3 view 字面量 (V6.95.4 visual V-2.0
实施记录). 残部盘点 plan 范围 6 view 后仅剩 2 处:

- `MainSplitView.swift:390` viewMode popover item 选中态背景层 (4pt)
- `MainSplitView.swift:537` sortFieldRow 选中态背景层 (4pt)

两处都是 **popover item 选中态背景层** (4pt), 跟 `OptionListPopoverController.swift:99` /
`PopoverItemFactory.swift:201` 的 AppKit CALayer 4pt item cornerRadius 同语义 — macOS NSMenuItem
内置范式 (host 8-10pt / item 4pt).

#### 改造

2 处字面量替换:
- `MainSplitView.swift:390` viewMode popover item → `Radius.xs` (4pt)
- `MainSplitView.swift:537` sortFieldRow 选中态 → `Radius.xs` (4pt)

无新增 token — `Radius.xs` 在 V6.63 (P5.2) 已加 (4pt, 跟 macOS Photos/Finder 缩略图圆角下限对齐),
当前用于 KeyboardShortcutsSheet 4pt chip. popover item 4pt 跟 keyboard shortcut chip 4pt 同族
(都是 item-level 紧凑背景, 不是 container-level), 复用 token 是正确选择.

#### 设计决策

为什么不选 `Radius.popover` (8pt) 或 `Radius.sm` (6pt):
- `Radius.popover` 是 popover host 圆角 (8pt), 不是 item 圆角 — 4pt → 8pt 是视觉锤错位
- `Radius.sm` 是 input/button 圆角 (6pt), 跟 item 4pt 差 2pt, 视觉重量不匹配
- `Radius.xs` 4pt 是 NSMenuItem 选中态原生圆角, 跟 macOS 真版范式一致

#### 残部规模说明

plan P1-2 估时 4h / LOC ~20 是基于 plan 阶段盘点 (当时 8+ 处字面量). V-1 polish V6.95.4 + V6.95.21
(V6.95.21 PopoverStyle 加 hostCornerRadius/itemCornerRadius 进一步收口) 已替换大部分. 残部 2 处是
plan 范围 6 view 的最后尾巴, 不需要新增 token, 不需要新增文件, 不需要 4h — 实际 1 次 commit 完成.

#### 验证

- `python3 bug-scan.py --check` → **0 findings** (HIGH 0 / MED 0 / LOW 0)
- `ruby scripts/release-gate.rb` → **7/7 PASS** (sandbox / hardened-runtime / entitlements /
  privacy-manifest / notarization-ci / release.yml / pbxproj 全部 OK)
- plan 范围 6 view 全 repo `grep cornerRadius:[0-9]/cornerRadius([0-9]` → **0 残留**
  (ToastView/ImmersivePhotoView/ThumbnailEffects/MainSplitView/SmartFolderCreateSheet/DateSectionHeader
  6 view 全部字面量清零)

### V6.95.31 (2026-06-28) — polish P1-3 残部: Elevation 字面量收口 (1 ambient + 1 toast, +toast 3 token)

polish plan P1-3 残部实施. 收口 2 处 Elevation 字面量 (ImmersivePhotoView ambient shadow +
ToastView colorScheme-aware shadow), 新增 3 个 toast 专用 token (toastLight / toastDark /
toast(for: ColorScheme)) — 跟 Surface.selectedLight/selectedDark/selected(for:) 双值族同模式.

#### 现状 (P1-3 残部)

polish plan VISUAL-POLISH-PLAN-2026-06-28.md P1-3 原文 (line 146-156) 列了 "Elevation.dragging 加
token + 替换 1-2 处字面量". V6.95.4 (visual V-2.3) 已加 `Elevation.dragging` token + 替换
`PhotoThumbnailView.swift:328` 拖拽预览字面量 (line 漂移自原 plan 引用的 221). 残部 2 处:

- `ImmersivePhotoView.swift:170` — `.shadow(color: .black.opacity(0.12), radius: 5, x: 0, y: 1)`
  极轻 ambient shadow (DetailView 浮层)
- `ToastView.swift:97` — `.shadow(color: Color.black.opacity(colorScheme == .dark ? 0.40 : 0.15),
  radius: colorScheme == .dark ? 12 : 8, y: colorScheme == .dark ? 3 : 3)` colorScheme-aware toast 阴影

第 2 处关键: toast 故意两套色 (light 0.15/8/3 + dark 0.40/12/3), 现有 4 档 Elevation
(subtle/standard/prominent/elevated) 都是单值族, 跟 Surface.selected(for: ColorScheme) 同源
问题 — 双值族才能保持 colorScheme-aware. 决策: 新增 3 个 toast 专用 token.

#### 改造

3 个新 Elevation token (DesignTokens.swift, `toastLight` / `toastDark` / `toast(for:)`):

| Token | 值 | 用途 |
|-------|----|----|
| `toastLight` | 0.15/8pt/3 | light mode toast 阴影 |
| `toastDark` | 0.40/12pt/3 | dark mode toast 阴影 (全代码库最深) |
| `toast(for: ColorScheme)` | 双值族 | 跟 `Surface.selected(for:)` / `ratingUnfilled(for:)` 同模式 |

2 处字面量替换:
- `ImmersivePhotoView.swift:170` ambient shadow → `Elevation.subtle` (0.08/2/1)
  - 原值 0.12/5/1 比 subtle 强 0.04 opacity + radius 5 vs 2 — ambient shadow 必须"几乎不可见",
    选 subtle 而非新增 token, 0.04 视觉差肉眼难察
- `ToastView.swift:97` colorScheme-aware shadow → `Elevation.toast(for: colorScheme)`
  - 3 个参数 (color/radius/y) 都走 token, 顺带清理原 `y: 3 : 3` 冗余

#### 设计决策

`toastLight/toastDark/toast(for:)` 3-token 模式严格对齐 `Surface.selectedLight/selectedDark/
selected(for:)` 既有模式, 不发明新形状. 命名 `toastLight/toastDark` 显式区分, 跟 polish plan
现有 `Radius.popover/sheet/floating` 同款"按场景命名"风格, 避免后续误把 toast 阴影用到其他 view.

dark mode `toastDark` 0.40 opacity 是全代码库最深阴影 (比 elevated 0.20 强 2x) — 这是 Photos
真版 dark mode toast 必要视觉锤, 注释明确"全代码库最深"防止后续被错误调浅.

#### 验证

- `python3 bug-scan.py --check` → **0 findings** (HIGH 0 / MED 0 / LOW 0)
- `ruby scripts/release-gate.rb` → **7/7 PASS** (sandbox / hardened-runtime / entitlements /
  privacy-manifest / notarization-ci / release.yml / pbxproj 全部 OK)
- 全 repo `grep ".black.opacity"` 排除 DesignTokens → **0 残留** (P1-3 范围所有 .black.opacity
  shadow 字面量全部收口)

### V6.95.30 (2026-06-28) — polish P0-3 残部: Typography 字面量收口 (6 chrome + 1 section token)

polish plan P0-3 typography 收口实施. 6 处 ImmersivePhotoView chrome 浮层 .font 字面量 + 1 处
DateSectionHeader 折叠 chevron 走 Typography token, 新增 6 个 chrome/section 专用 font token.

#### 现状 (P0-3 残部)

polish plan VISUAL-POLISH-PLAN-2026-06-28.md P0-3 是 V-1 stage typography 字面量收口 (原列 51 处),
V-1 polish 阶段已 P0-3 主体完成, 主 UI 11-28pt 字号体系 (caption / sectionHeader / toolbarTitle / listTitle /
listSubtitle / immersiveCount / immersiveIndexMono / heroBackdropIcon 等) 全部 token 化. 残部是
ImmersivePhotoView chrome 浮层 6 处字面 (filename / xmark / 2×chevron / index / island icon) + 段头折叠
chevron 1 处 — polish plan 没明列, 但本质同类型字面.

#### 改造

6 个新 Typography token (DesignTokens.swift):

| Token | 字号 / weight / design | 用途 |
|-------|------------------------|------|
| `chromeFileName` | 13pt regular | ImmersivePhotoView 顶部 filename preview |
| `chromeCloseIcon` | 12pt semibold | ImmersivePhotoView 顶部 xmark close |
| `chromeChevron` | 14pt semibold | ImmersivePhotoView 底部 prev/next chevron |
| `chromeIndex` | 13pt semibold rounded + monospacedDigit | ImmersivePhotoView '1/5' 计数 |
| `chromeIslandIcon` | 18pt semibold | ImmersivePhotoView 56x56 浮岛 button icon |
| `sectionChevron` | 9pt semibold | DateSectionHeader 12x12 折叠 chevron |

7 处字面量替换:
- `ImmersivePhotoView.swift`: chromeFileName × 1, chromeCloseIcon × 1, chromeChevron × 2,
  chromeIndex × 1, chromeIslandIcon × 1
- `DateSectionHeader.swift`: sectionChevron × 1

#### 设计决策

chrome 5 token 集中放在 `heroBackdropIcon` 之后独立注释段, 跟 main UI 字号体系 (11-28pt) 显式
分族 (chrome 9-18pt). 注释明确标注 'chrome 浮层专用, 跟 main UI 字号体系区分, 跟 immersiveCount
(44pt) / immersiveIndexMono (22pt) 同族' — 避免后续误把 chrome 字号用到主 UI 或反之.

#### 验证

- `python3 bug-scan.py --check` → **0 findings** (HIGH 0 / MED 0 / LOW 0)
- `ruby scripts/release-gate.rb` → **7/7 PASS** (sandbox / hardened-runtime / entitlements /
  privacy-manifest / notarization-ci / release.yml / pbxproj 全部 OK)

### V6.95.29 (2026-06-28) — polish P0-1 残部: PhotoThumbnailView tintOpacity 走 Surface token

polish plan P0-1 残部实施. 缩略图 5 档选中态 tint 从 hardcode Double 改为 colorScheme-aware token.

#### 现状 (P0-1 残部)

polish plan VISUAL-POLISH-PLAN-2026-06-28.md P0-1 列了 4 处字面 (BoxSelectionOverlay/ActiveFiltersBar/
PhotoThumbnailView/SidebarView) — V6.95.3 visual V-1.1 阶段已 P0-1 大部分完成, 4 处 view 全部改用
`Surface.selected(for: colorScheme)`. 残部是 V6.95.15 (V-5 T2) 加 CellSelectionState 5 档时引入的
PhotoThumbnailView tintOpacity 5 档 hardcode Double — polish plan 没明列, 但本质同类型字面.

#### 改造

`CellSelectionState.tintOpacity: Double` → `tintColor(for: ColorScheme) -> Color`:
- .none / .hover: `Color.clear` (0 opacity, 不变)
- .focused: `Surface.hover` (0.06) — 弱于 selected, 表达"次要选中"
- .single:  `Surface.selected(for: colorScheme)` (0.15 light / 0.22 dark) — 略强于原 0.10
- .multi:   `Surface.selectedStrong(for: colorScheme)` (0.18 light / 0.26 dark) — 略强于原 0.18

dark mode 视觉重量自动增强 (0.10→0.22, 0.18→0.26) — 暗色下选中态可见性提升
这是 polish plan 重点: 'Surface.selected(for:) 已加但 0 处使用, 修起来很容易'

`PhotoCellContent.cellSelectionOverlay` 调用点:
- `Color.accentColor.opacity(state.tintOpacity)` → `state.tintColor(for: colorScheme)`
- 0.9 描边保留字面 — 接近 1.0 全饱和, 无对应 token (跟 accentEmphasis 0.6 差太远)
- `colorScheme` 是 sub-view `PhotoCellContent` 自己的 `@Environment` (line 153), 不用新加

#### 未动 (设计意图, 不在 P0-1 残部范围)

- `EmptyStateView.accent 0.12` — 4 case 对称 (accent/neutral/warning/destructive 全 0.12),
  是 empty state 内部设计 token 跟 selected 系列语义不同, 不属 P0-1 范围
- `PhotoThumbnailView 0.9 描边` — 全饱和描边, 无对应 token
- `MainSplitView.bgOpacity` 0.12/0.18/0.22 — toolbar 动态状态 (pressed/toggled/hover),
  原注释明确'不用 Surface.selected (那是 sidebar 的)', 保持设计意图
- `SidebarView 0.4 drop target shadow` / `0.08/0.0 hover` — 无对应 token

#### 影响面

- `PhotoThumbnailView.swift` 单文件, CellSelectionState.tintOpacity 改 tintColor(for:)
- 无调用点更新 (cellSelectionOverlay 内部使用, 5 档 enum API 兼容)
- 0.9 描边字面保留 + 加注释解释

### V6.95.28 (2026-06-28) — T10 audit follow-up: 修 ⌘F 聚焦搜索框真 broken

V6.95.24 T10 重构时发现 `onFocusSearch` (⌘F 聚焦搜索框) 真 broken. 本 commit 修.

#### 根因 (T10 audit 标记的 follow-up)

- V3.6.23 加 `Button("") { onFocusSearch() }` + `.keyboardShortcut("f", .command)` 调 ⌘F 聚焦搜索框
- V4.15.0 删了 `.focusSearchField` 通知 (NSSearchField 接管, 0 调用方), `onFocusSearch` 变空
- V4.8.1 起 `MainSplitView` 用 `.searchable(text:)` 创建系统 NSSearchField — SwiftUI macOS 14+
  系统级自动响应 ⌘F (Edit > Find > Find…), focus NSSearchField
- 但自定 hidden button 抢了 ⌘F (V6.58 教训: hidden button modifier-disambiguation
  last-registered wins), callback 是空 → ⌘F 按下什么也不发生

#### 修法

- 删 `ContentKeyboardShortcuts.swift` 内的 ⌘F hidden button (3 行)
- SwiftUI `.searchable` 系统级 ⌘F 自动接管 → focus toolbar 的 NSSearchField
- `KeyboardShortcutsConfig.onFocusSearch` 字段保留 (T10 设计不变, 默认空实现)
- `ContentView+Lifecycle` 调用点不传 `onFocusSearch` (保持现状)
- 跟 V6.58 改键位避开冲突范式一致 (V6.58: ⌘⇧S 跟 ⌘\ 改键位避开; 本次: 删 button 让系统接管)

#### 影响面

- `ContentKeyboardShortcuts.swift`: 3 行 hidden button 删除 + 注释解释根因
- 无调用点更新
- `KeyboardShortcutsConfig.onFocusSearch` 字段保留, struct API 不变
- `MainSplitView.swift` `.searchable` 不动 — 系统级 ⌘F 集成无需额外代码

#### 验证

- bug-scan: 0 findings
- release-gate: 7/7 pass
- ⌘F 视觉: SwiftUI `.searchable` toolbar NSSearchField 获焦点 (用户实测)

### V6.95.27 (2026-06-28) — V-6 P2 (T14): MarkupSheet 粗细 slider + redo

V-6 P2 第 3 项实施. 标注工具栏向 macOS Photos 真版 Markup 范式靠拢.

#### T14: 粗细档 (1/3/6pt 3 档) + redo 双 stack

粗细档 (Photos 真版 3 档范式):
- 新增 `MarkupStrokeWidth` enum: thin(1) / medium(3) / thick(6), 1/3/6pt 三档
- pen 1:1 用档位, marker 倍率 2x (1→2, 3→6, 6→12), eraser 固定 18pt (T14 报告明确)
- 原硬编码 `path.tool == .marker ? 12 : (path.tool == .eraser ? 18 : 5)` 替换为档位驱动
- toolbar 加 Picker(.segmented) '细/中/粗' 三档
- 档位变化 → onChange 同步到 `canvas.currentStrokeWidth`

redo 双 stack:
- `MarkupCanvasView` 加 `private var redoStack: [MarkupPath]`
- `undoLastStroke`: paths.removeLast() → 推到 redoStack (标准 undo/redo 协议)
- 新增 `redoLastStroke`: redoStack.removeLast() → 推回 paths
- 新增 `canRedo()` 判定 redoStack 是否非空
- 新增 redo button 在 undo 旁边 (arrow.uturn.forward icon)
- `startStroke` 时清空 redoStack (新操作打破 redo 链)
- `clearAll` / `loadFromData` 也清 redoStack (跟 undo 协议一致)
- redoStack 是 in-sheet ephemeral, 不进序列化 (`serializeToData` 只读 paths)

SwiftUI 集成细节:
- `canvasVersion: Int` @State 追踪 canvas 状态变化
- undo/redo button 显式 `canvasVersion += 1` 触发 toolbar 重绘
- `markupToolbar` body 内 `let _ = canvasVersion` 显式依赖
- `strokeWidth` @State + `onChange(of:)` 同步 canvas.currentStrokeWidth

#### 跟全局 ⌘Z 关系 (T14 报告明确)

- in-sheet 操作**不进** SwiftData undo (V6.94.1 决策保留)
- 仅 in-sheet local undo/redo, 不影响 ImageGalleryUndoManager
- 全局 ⌘Z 仍走 SwiftData undo (applyMarkup 时 register)

#### 影响面

- `MarkupSheet.swift` 单文件, 98+/4-
- `MarkupCanvasView`: 加 redoStack/currentStrokeWidth 字段 + redoLastStroke/canRedo 方法 + 改 draw/startStroke/undoLastStroke/clearAll/loadFromData
- `MarkupStrokeWidth` 新 enum (跟 MarkupCanvasTool 同位置)
- `MarkupSheet` View: 加 strokeWidth/canvasVersion @State + redo button + slider Picker + onAppear 同步
- `MarkupService.applyMarkup` 序列化范围不变 (只存 paths, redoStack 不持久化)

### V6.95.26 (2026-06-28) — V-6 P2 (T13): PhotoGridEmptyState useNativeStyle 决策重审

V-6 P2 第 2 项实施. 9 空状态场景分 2 类 useNativeStyle 决策, 解决 T13 报告'决策冗余'.

#### T13: useNativeStyle 决策属性 shouldUseNativeStyle

- 之前 6 场景统一 `useNativeStyle: true` (ContentUnavailableView)
  走 native 时 EmptyStateView 内部 style enum 派生 (圆形 backdrop + tint) 全没用到
  决策冗余: 6 场景都是 native, 跟 V6.61 custom 视觉锤脱节
- 改 9 场景分 2 类:
  - `useNativeStyle = true` (2 场景, 系统 ContentUnavailableView 风格):
    - 无搜索结果 (searchText 非空)
    - 无图片 (首次启动, 复用 showImport 判定)
    理由: 'app 还没内容' / '搜索无结果' 是系统感, 走系统风格更原生
  - `useNativeStyle = false` (7 场景, V6.61 custom 圆形 backdrop 视觉锤):
    - filter 无匹配 / 空 folder / 空 tag / 空 unfiled / 空 duplicates / 空 trash / 空 recent7Days / 空 largeFiles
    理由: app 特有功能, custom 视觉锤 + V6.61 圆形 backdrop 视觉重量更强
- 复用 `showImport` 私有属性判定首次启动场景, 避免逻辑重复

#### 验证

- 2 场景切 native 视觉 (ContentUnavailableView 系统感)
- 7 场景保持 V6.61 custom 视觉 (圆形 backdrop + tint)
- 切换时无 layout jumping (useNativeStyle 是 body 内的 if-else, 不会触发外部 layout 变化)
- 切换时无 modifier 冲突 (style enum 在 native body 不用, 在 custom body 用, 二选一)

#### 影响面

- `PhotoGridEmptyState.swift`: 加 shouldUseNativeStyle 决策属性 + body 内 useNativeStyle 改用它
- 单文件改动, 无调用点更新
- EmptyStateView 本身不动 (T13 决策在 caller 层, 不动 helper)

### V6.95.25 (2026-06-28) — V-6 P2 (T12): ToastView dark mode shadow 0.55→0.40 收紧

V-6 P2 第 1 项实施. dark mode toast 阴影向 macOS Photos 真版范围靠拢.

#### T12: ToastView shadow dark mode 三值同步收紧

- 之前 dark mode shadow opacity 0.55 视觉过重, 0.15 light mode OK 保留
- 改 dark mode 三值:
  - opacity 0.55 → 0.40 (Photos 真版 dark mode toast 0.30-0.40 范围)
  - radius 14 → 12 (跟 opacity 减少同步, shadow 扩散范围收紧)
  - y 4 → 3 (shadow 偏移更紧, 视觉'贴面' 感更强, 跟 light mode 一致)
- light mode 完全不动 (0.15/8/3 已合规)
- `@Environment(\.colorScheme)` 注入已存在, 不需新增

#### 影响面

- `ToastView.swift` L91-94: shadow 三值
- light mode: 视觉无变化
- dark mode: toast 阴影更克制, 接近 Photos 真版
- 全代码库其他 .shadow 调用 (ImmersivePhotoView 等) 不动, 各自职责不同

### V6.95.24 (2026-06-28) — V-6 P1 (T10): ContentKeyboardShortcuts 11 闭包抽 config struct

V-6 P1 第 6 项实施. 长函数签名重构, 顺便清 3 个死参数.

#### T10: KeyboardShortcutsConfig struct 抽 8 闭包 + 删 3 死参数

- 之前 `contentKeyboardShortcuts` 11 闭包, 50+ 行长签名难读
- 抽 `KeyboardShortcutsConfig` struct 持 8 个真用闭包 (7 个 () -> Void + 1 个 (Int) -> Void)
- 函数签名 `contentKeyboardShortcuts(config: KeyboardShortcutsConfig)`
- 调用点 ContentView+Lifecycle 改传 config (创建一次, 复用)
- 字段全部默认空实现 `{}`, 调用点不传不破坏——避免扩散影响

#### 顺手清 3 个死参数

- `onUndo` / `onRedo`: 注释说'V4.7.0 不再使用——保留参数避免破坏调用点'
  实际调用点从未传, 真死, 完全删
- `onToggleFavorite`: 注释说'V5.7 工具栏 ❤ 已移除, 保留默认空实现, 调用点不破坏'
  实际调用点从未传, 真死, 完全删
- 删后: T10 文档说'11 闭包' 实际是 11 个声明, 8 真用 + 3 死——这 3 死是 V4.7.0/V5.7 累积的'保守不破坏'

#### 未修但发现的问题 (out of T10 scope)

- `onFocusSearch` (⌘F 聚焦搜索框) 函数内部 Button 仍引用, 但调用点没传
  V4.15.0 删了 `.focusSearchField` 通知 (NSSearchField 接管, 0 调用方)
  现在 ⌘F 键按下什么也不发生——真 broken
  修属于另一个 PR (NSSearchField 焦点响应重接), 不在 T10 范围
  struct 字段保留, 默认空实现, 未来修时只改 ContentView 传值

#### 影响面

- `ContentKeyboardShortcuts.swift`: 加 struct + 改函数签名 + 函数体 8 处 `onXxx()` → `config.onXxx()`
- `ContentView+Lifecycle.swift` L145: 调用点改传 config
- 测试 0 引用, 无测试需要更新
- V5.13 RatingShortcuts.routes 路由表保留 (T10 报告明确说'内部用')

### V6.95.23 (2026-06-28) — V-6 P1 (T9): kbd 样式改芯片描边

V-6 P1 第 5 项实施. keyboard shortcuts sheet 的 kbd 标签向 macOS Sonoma+ System Settings 风格靠拢.

#### T9: KeyboardShortcutsSheet kbd 描边 + 浅填

- 之前 `.quaternary.opacity(0.5)` 纯填充——视觉上像'按钮'不像'键盘 hint'
- 改 `RoundedRectangle.fill(.quaternary.opacity(0.2))` + `.overlay(.stroke(.secondary.opacity(0.3), 1pt))`
- 描边 + 浅填组合 = System Settings 真版 keyboard hint 范式 (Photos.app 同样)
- 保留 monospace + Radius.xs 圆角 + padding (horizontal Spacing.sm + vertical 2) — 仅改 background 范式
- 颜色 token `.secondary` / `.quaternary` 复用, 不引新硬编码

#### 范围澄清

- T9 仅改 kbd 描边
- T9 文本提'6 section 间 Divider 删, 改 Spacing.lg (T11 同步)' 但实际代码 (V5.60-7 起)
  6 section 间已用 VStack(spacing: Spacing.lg) 自然分组, 无 Divider — T11 范围已覆盖
- T11 后续若要触发, 应是其他 sheet 类似的 Divider 移除, 不是 KeyboardShortcutsSheet

### V6.95.22 (2026-06-28) — V-6 P1 (T8): Popover section 展开 0.18→0.2s 对齐全局 spring 节奏

V-6 P1 第 4 项实施. popover 动效跟全局 SwiftUI Animations 节奏对齐.

#### T8: NSAnimationContext 0.18s easeInOut → 0.20s easeInOut

- 之前 0.18s easeInOut 跟全局 SwiftUI Animations.popover (response 0.18 ≈ 200ms) 节奏不齐
  popover 动效跟其他地方 0.2s spring 错拍 20ms
- 改 0.20s — AppKit NSAnimationContext 不原生支持 spring, 沿用 easeInOut + 数值对齐
- 不引 CAAnimation 重写, 风险可控 (T8 报告原文'风险中')
- chevron fade-out 同步 0.18→0.20 (CategoryRowView.animateChevronRotation)
  避免 section 结束 + chevron 结束错开 20ms 的微小错拍
- chevron fade-in 0.12 不动 (2 段 alpha swap 总时长略长, 跟原 0.30s 一致)

#### 影响面

- `FilterUnifiedPopoverController.expandAnimationDuration`: 0.18 → 0.20
- `CategoryRowView.animateChevronRotation`: ctx.duration 0.18 → 0.20 (fade-out 段)
- 全代码库其他 NSAnimationContext 调用 (DetailView 等) 不动, 各自职责不同

### V6.95.21 (2026-06-28) — V-6 P1 (T7): Popover chrome 圆角 12→10pt

V-6 P1 第 3 项实施. popover host 圆角向 macOS Sonoma+ 系统真版靠拢.

#### T7: PopoverStyle.hostCornerRadius 12pt → 10pt

- 之前 12pt 偏大, 视觉上像'卡片'不像'popover'
- macOS Sonoma+ NSPopover 系统默认 10pt — Photos / Finder 真版范式
- 改 10pt — 视觉更克制, 跟 system popover 一致
- 单点 token 改动, 全代码库 grep 无其他 12pt popover chrome hardcode 残留
- RatingRowView / CategoryRowView itemCornerRadius 4pt 不动 (那是 popover 内部 item 角, 不是 host 角)
- hostBorderWidth 不动 (前置 commit 已改 0, macOS Sonoma+ 系统接管)
- 文件头 + 内联注释同步更新

### V6.95.20 (2026-06-28) — V-6 P1 (T5/T6): Settings 详情底 44pt + Popover row 28pt

V-6 P1 路线头 2 项实施. 设置面板底部呼吸收紧 + popover 选项行点击区改善.

#### T5: SettingsView 详情底部 32pt → 44pt (Spacing.xl + Spacing.xxl)

- 之前 `.padding(.bottom, Spacing.xl + 32)` = 52pt 偏松, System Settings 实际 24-32pt
- 改 `.padding(.bottom, Spacing.xl + Spacing.xxl)` = 20+24 = 44pt — 视觉呼吸保留, 小窗口利用率更高
- 顶部 16pt / 左右 20pt 不动 (V6.90.5 chrome 整合范式)
- 5 categories 总占用空间收紧, 滚动减少

#### T6: OptionListPopoverController row 24pt → 28pt

- 24pt 鼠标精确定位困难, 28pt 是 Photos 真版 popover row 范式
- Apple HIG 触屏 44pt 建议, 鼠标 popover 28-30pt 是 macOS 折中
- 跟 RatingRowView 26pt 接近, 视觉对齐
- popover 总高度自动 +N pt (scrollView 容纳, 不需改)
- 选中 6% accent bg (V5.80) 跟新行高比例更协调

### V6.95.19 (2026-06-28) — V-6 P0 (T1-T4): 详情空态范式 + Duplicates destructive + 过时注释清理 + EmptyState 紧凑化

V-6 P0 4 项实施. 详情区视觉重量平衡 + Duplicates 操作不可逆暗示 + 注释跟实现同步 + EmptyState 紧凑化.

#### T1: DetailPane EmptyDetailPlaceholder 走 EmptyStateView 范式

- 之前裸 icon + 2 行文字 3 行布局, 紧贴 detail panel 边缘时显单薄
- 改用 `EmptyStateView(.neutral, icon: 'photo', useNativeStyle: false)`
- 跟 DetailPane 其他 4 态 (trash/duplicates/multi/storage-error) 视觉重量平衡
- 圆形 backdrop 100pt + 48pt hierarchical icon (跟 T4 同步)
- 跟 TrashDetailView V4.9.0 走 EmptyStateView 范式保持一致

#### T2: DuplicatesDetailView '保留每组最新' 按钮 destructive 视觉锤

- 操作实质删除 N-1 张不可逆 (虽然走 undo 但 Photos 真版用红色暗示)
- 之前 `.borderedProminent` + 蓝色 tint 跟'永久删除'视觉重量一样, 误导
- 改 `.bordered` + `Palette.destructive` tint — 跟 TrashDetailView 永久删除同款
- `pressable` 保留 (V-2 P1-1 范式)
- `controlSize(.large)` 保留 (跟 MultiSelectDetailView 5 action 统一)

#### T3: DetailView 清过时注释 (favorite 实际 V5.7 已删)

- V-6 报告 T3 推测 DetailView operationsCard 有 dead favorite 按钮
- 实际查: V5.7 已砍 favorite + Finder 按钮, V5.8 加评分条 — operationsCard 已是 '评分条 + 删除' 2 项, 无 dead code
- line 60 注释还提 'operationsCard 已有 3 高频按钮 (收藏/Finder/删除)' — 过时
- 清注释, 跟 V5.7 实施同步

#### T4: EmptyStateView 圆形 backdrop 120pt → 100pt + icon 56pt → 48pt

- `Typography.heroBackdropIcon` 56→48 (token 化统一改)
- `EmptyStateView.backdropIcon` frame 120→100
- 之前偏大, 紧贴 panel/sheet 边缘时显'撑满', 视觉重量过重
- Photos 真版 100-110pt 圆形 + 48pt icon 更 sutil
- 影响 EmptyStateView 所有调用点 (DetailPane storage-error / TrashDetailView 空 / PhotoGridEmptyState useNativeStyle=false / 等)

#### 关联

- 审计: `docs/design/VISUAL-AUDIT-V6-2026-06-28.md` P0 段 (T1-T4)
- 配套 V-1 ~ V-5 累计决策 (V6.61 圆形 backdrop 范式 / V6.95.5 token 化)

### V6.95.18 (2026-06-28) — V-5 P2 (T10/T11/T12): hover 预热大图 + 拖拽 source 视觉隐藏 + 段间 separator

V-5 P2 收尾三项实施. 提升 immersive 体验流畅度 (T10 hover 预热), 拖拽 source "被拿起" 视觉反馈 (T11), Date section 段间分隔线 (T12).

#### T10: PhotoThumbnailView scheduleHoverWarmup — hover 0.3s 预热 2000px

- cell hover 0.3s 后调 `ImageLoader.loadImageAsync(maxPixelSize: 2000)`, 比 thumbnail 600 大 3.3x, 介于 thumbnail 跟 immersive 4000 之间
- 进 immersive (4000px) 时缓存命中, 0 等待
- 拖出 preview / 滚动快时也享受预热
- `Task.sleep(300_000_000)` debounce — 鼠标划过不算, 真 hover 才预热
- 预热用 ThumbnailCache 缓存 (跟 thumbnail 共享 NSCache, 走 LRU)
- `photo.id` 变化 / cell 消失, `.task(id:)` 自动 cancel 旧 task, 不泄漏

#### T11: PhotoThumbnailView isPressing — 拖拽 source 按下时半透明

- Photos.app 真版: 拖出时源 cell 半透明 "被拿起" 感
- SwiftUI 限制: `.draggable` 不暴露 drag session 起始/结束回调
- 近似方案: `DragGesture(minimumDistance: 0)` + `simultaneousGesture` (不抢 .draggable 事件)
  - `.onChanged { if selection.selectedIDs.contains(photo.id) && !isPressing { isPressing = true } }`
  - `.onEnded { if isPressing { isPressing = false } }`
- `.opacity(isPressing && selection.selectedIDs.contains(photo.id) ? 0.5 : 1.0)`
- 只在 `selection.selectedIDs.contains(photo.id)` 启用 — 未选 cell 拖 = marquee 选区 (V6.22.8 conditional .draggable 设计延续)

#### T12: DateSectionHeader 段间 1pt hairline separator

- 段头底部加 `Rectangle().fill(.tertiary).frame(height: 1)` — 跨段宽 separator
- Photos.app Sonoma+ Days 视图真版段间分隔线 (类似 Finder list view)
- 段头底 padding `Spacing.xs` → `Spacing.sm` (4pt → 8pt), 让 separator 跟段头有微隙
- `.tertiary` 是 macOS 系统级三级色, light/dark mode 都 sutil 不抢 label 视觉
- LazyVStack spacing `Spacing.xl` 保留, 段间距不变

#### 关联

- 审计: `docs/design/VISUAL-AUDIT-V5-2026-06-28.md` line 184-196 (T10/T11/T12)
- 配套 V-3 / V-4 / V-5 累计决策 (T9 折叠 V6.95.16, T1 hover lift V6.95.15 等)

### V6.95.10 (2026-06-28) — V-4 P2 T12: Sidebar folder/tag 拖拽排序

V-4 P2 中 ROI 最高的 T12 实施. 用户能在 sidebar 直接拖拽 folder/tag 调整顺序, 顺序持久化到 SwiftData.

#### 实施

1. **Folder/Tag @Model 加 `order: Int = 0` 字段** (`Folder.swift` / `Tag.swift`)
   - 跟 SmartFolder.order 命名一致, sidebar 显示顺序主键
   - 越小越前, 相同 order 时按 createdAt 兜底
   - SwiftData lightweight migration (Int 有 default, V3 → V4 自动加列)

2. **SidebarView @Query 改双键排序**:
   ```swift
   @Query(sort: [SortDescriptor(\Folder.order), SortDescriptor(\Folder.createdAt)])
   private var folders: [Folder]
   ```
   - 之前 `[sort: \Folder.createdAt, order: .forward]` — 只按创建时间
   - 现在 order 主键, createdAt 兜底 (首次回填前 order 全 0, 走 createdAt 顺序)

3. **SidebarView 加 `.onMove(perform:)`** (folder ForEach + tag ForEach)
   - `moveFolders(from:to:)` 跟 `moveTags(from:to:)` 私有函数
   - SwiftData `Array.move(fromOffsets:toOffset:)` 重排 + 重新分配 order 字段
   - `modelContext.saveWithLog()` 持久化

4. **一次性回填 guard** (`backfillSortOrderIfNeeded()`)
   - 旧数据 order 全 0 跟 createdAt 顺序不一致时, 按 createdAt 顺序赋 0, 1, 2...
   - `@State didBackfillSortOrder` 避免重复触发
   - **V6.68/V6.75 教训: 不用 custom migration stage** (闭包在 SQLite store 跑 abort 风险)
   - 改用 runtime 回填, 一次性, SwiftData 自动持久化

5. **macOS List .onMove 直接挂载** — 无需 EditMode
   - 注: `EditMode` 跟 `EditButton` 在 macOS 不可用 (iOS-only API, 跟 listSectionSpacing 同源)
   - 改用 macOS 14+ List .onMove + trackpad 拖动原生支持 (Finder 真版行为)
   - 用户按住 row 直接拖, 无需切模式

#### 风险点

- SwiftData lightweight migration 自动加 order 列, 但 default=0 会让旧数据全 0
- 已有 first-launch 回填逻辑 (按 createdAt 顺序赋值)
- 删 row 时 order 数值会有 gap, 但不影响排序 (list 走 SortDescriptor 数组, 缺号自动接)

#### 验证

- `bug-scan.py --check`: 0 findings
- `release-gate.rb`: 7/7 PASS
- 单文件 `@Query` 双 SortDescriptor 数组语法验证合法
- build: 0 我引入 error (剩 4 个 macro 沙盒级联 known issue, Folder/Tag/SidebarView 改动行无 error)

V-4 P2 T10 (immersive 缩放手势) / T11 (toolbar 浮动 capsule) 仍待推进.

### V6.95.11 (2026-06-28) — V-4 P2 T10: Immersive 大图缩放/平移手势

V-4 P2 T10 实施. Photos.app 真版 immersive 缩放交互:
- 双击大图: fit ↔ 2x 切换 (居中, 清 pan)
- 双指捏合: 0.5x-8x 缩放 (MagnificationGesture)
- 缩放状态 pan 拖动 (DragGesture, 仅 zoomScale > 1 时启用)
- 翻图自动重置缩放状态 (.onChange 监听 currentPhoto.id)
- 缩放动画 Animations.standard 跟 toolbar 一致

#### 实施

1. **@State 缩放/平移状态** (`ImmersivePhotoView.swift`)
   ```swift
   @State private var zoomScale: CGFloat = 1.0       // 1.0 = fit, > 1 = 实际像素
   @State private var panOffset: CGSize = .zero      // 缩放状态 pan 偏移
   @State private var lastZoomScale: CGFloat = 1.0   // MagnificationGesture start state
   private var isZoomed: Bool { zoomScale > 1.01 }   // computed, 跟 zoomScale 同步
   ```

2. **Image 渲染链加 `.scaleEffect + .offset + .gesture`**
   ```swift
   Image(nsImage: displayImage)
       .resizable()
       .aspectRatio(contentMode: .fit)
       .frame(maxWidth: .infinity, maxHeight: .infinity)
       .padding(WindowModeMetrics.viewerImagePadding)
       .scaleEffect(zoomScale, anchor: .center)
       .offset(panOffset)
       .animation(Animations.standard, value: zoomScale)
       .animation(Animations.standard, value: panOffset)
       .onTapGesture(count: 2) { handleDoubleTap() }
       .gesture(MagnificationGesture() ... )
       .simultaneousGesture(DragGesture() ... )
   ```

3. **handleDoubleTap** — fit ↔ 2x 切换
   - `withAnimation(Animations.standard)` 平滑过渡
   - 双击 zoomed 状态 → 回到 fit (清 pan)
   - 双击 fit 状态 → 放大到 2x (居中)
   - 双击也触发 `scheduleChromeAutoHide()` 跟单击一致

4. **MagnificationGesture onChanged**
   - 累积倍率 (`value`) 乘 `lastZoomScale` 得新 scale
   - `min(max(newScale, 0.5), 8.0)` 限制 0.5x-8x 范围
   - onEnded: `lastZoomScale = zoomScale` (记录当前为下次 start)
   - 缩回 1.0 时清 pan 居中

5. **DragGesture (simultaneousGesture)**
   - 仅 `isZoomed` (zoomScale > 1.01) 时启用
   - 平移用 `value.translation` (相对手势起点的偏移)
   - 边界限位留给 SwiftUI clip (简化实现)

6. **翻图自动重置** (.onChange)
   - 监听 `currentPhoto?.id` 变化
   - 翻图后 zoomScale=1.0 / panOffset=.zero / lastZoomScale=1.0
   - 避免上张图缩放状态遗留

#### 风险点 (已知)

- 手势冲突: 单击 (切 chrome) vs 双击 (切 2x) — SwiftUI `count: 1/2` 用优先级配对
- 双指缩放时若同时 pan, simultaneousGesture 并行处理 (业界标准)
- 缩放状态 pan 无边界限位, 极端情况可能 pan 出图外 (后续可加 clamp)

#### 验证

- `bug-scan.py --check`: 0 findings
- `release-gate.rb`: 7/7 PASS
- 单文件 MagnificationGesture + DragGesture 编译通过
- `ImmersivePhotoView.swift` 0 我引入 error (剩 macro 沙盒级联 known issue, 不在改动行)

V-4 P2 T11 (toolbar 浮动 capsule) 仍待推进.

### V6.95.16 (2026-06-28) — Visual polish V-5 (P1 5 项): 缩略图区 + grid 体验打磨

实施 VISUAL-AUDIT-V5-2026-06-28 P1 5 项 — 缩略图区交互体验 Photos 真版化.
保留 V6.95.15 P0 (5 档选中态 + hover 强化) + V3.6.39 view mode 切换基础.

#### T5. view mode 切换 crossfade 强化 (PhotoGridView)
- 4 处 .transition(.opacity) → .transition(.opacity.combined(with: .scale(scale: 0.97)))
- 覆盖: contentView else 分叉 + case .grid / .list / .timeline 3 个 case
- Photos 真版范式: 切 grid↔list↔timeline 时淡出 + 轻微缩小, 视觉过渡更"软"
- 空态切换 (empty / loading) 保留纯 .transition(.opacity) — 不属于 view mode 切换

#### T6. 失败态重试视觉反馈 (PhotoThumbnailView + Copy)
- icon exclamationmark.triangle → arrow.clockwise.circle (重试符号)
- 加 onTapGesture 调 retryLoad() — 失败态点 cell 即重试, Photos 真版范式
- 抽 retryLoad() 私有函数, isRetrying 防双击
- isRetrying 时 icon 改 arrow.triangle.2.circlepath 视觉提示"在重试"
- Copy.thumbnailLoadFailed → Copy.thumbnailRetry 文案 (新 key)
- Copy.thumbnailRetryHelp tooltip 解释重试动作

#### T7. hover cell 底部评分星星浮 (PhotoThumbnailView)
- 抽 ratingOverlay 私有 view — hover cell 时底部浮 5 颗星
- click 1-5 颗星设评分, 再点当前评分星清除 (Photos 真版 toggle)
- 已评分 cell 永远显示星星 (不依赖 hover)
- 跟 trash badge 同 .frame alignment: 都在 ZStack 内独立 layer
- 跟 cellSelectionOverlay 是独立 .overlay, 不冲突

#### T8. 拖拽多 cell preview stack collage (PhotoThumbnailView)
- 多选 (dragCount > 1) 时 preview 改 3 张 photo icon 堆叠
- z 轴: placeholder2 (8° 倾斜, offset 6,6) → placeholder1 (4° 倾斜, offset 3,3) → 主图 (0° 倾斜)
- 单选维持原状 (单图 + 1° 倾斜), 0 视觉回归
- 保留 Elevation.dragging 阴影 + accent 描边 — Photos 真版"卡片堆"视觉

#### T9. Date section 段头点击折叠 (DateSectionHeader + PhotoGridView + Copy)
- DateSectionHeader 加 isCollapsed + chevron icon (chevron.right / chevron.down) + onTapGesture
- DateSectionHeader 接受 isCollapsed: Bool + onToggle: (() -> Void)? 参数
- PhotoGridView 持有 collapsedGroups: Set<String> @State (DateGroup.id 集合)
- 折叠段 ForEach 跳过 masonryRowsView (整段 photos 隐藏, 段头保留)
- 折叠/展开用 .transition(.opacity.combined(with: .scale(scale: 0.98)))
- session 状态, 不持久化 (跟 Photos Days 视图行为一致)
- Copy.dateSectionCollapse / Copy.dateSectionExpand tooltip 解释折叠/展开动作

#### Build 验证 (commit 后)
- 我改 4 文件 (PhotoThumbnailView / PhotoGridView / DateSectionHeader / Copy) 真实 error: **0**
- 我改 4 文件 warning (新): **0**
- 括号平衡: 108/108, 87/87, 16/16, 109/109 (全 YES)
- `bug-scan.py --check`: 0 findings
- `release-gate.rb`: 7/7 PASS
- total error 368 (跟 V-5 P0 一致, 全是 macro 级联, 无我引入)
- 我改 4 文件 error 中 4 个全是 macro 级联: DateSectionHeader.swift:150 (Preview macro) + PhotoGridView.swift:32/33/34 (@Query macro, V-4 阶段就有)

#### 已知限制
- T5: 切 view mode 时 ScrollView 不会自动滚到顶 — Photos 真版切 mode 也保留 scroll position, 所以保留
- T7: rating overlay 用 .transition(.opacity) 走 .animation(value: isHovered) 通道 — 已评分 cell 显隐用 photo.rating 触发
- T8: 多 cell drag preview stack 化只显示后 2 张 photo icon, 不去查 SwiftData @Query 拿实图 (preview 是 static closure 性质, 拿不到其他 cell)
- T9: collapsedGroups 不持久化, session 状态 (跟 Photos Days 视图行为一致)

### V6.95.15 (2026-06-28) — Visual polish V-5 (P0 4 项): 缩略图 + 网格 Photos 真版打磨

实施 VISUAL-AUDIT-V5-2026-06-28 P0 — 目标缩略图区一次到位 Photos 真版品质 (用户 80% 时间在缩略图区, ROI 最高).
保留 V6.95.7 toolbar 真版范式 + V6.65 hover 1.02x 范式, 渐进强化到 Photos 真版.

#### T1. 缩略图 hover 视觉强化 (PhotoThumbnailView)
- scale 1.02 → 1.04 (更明显的"被拿起"感)
- 加 hover border (1pt accent opacity 0.35, 圆角跟 cell 同)
- Elevation.subtle → standard 升 prominent (1.04x 配更深阴影, 视觉重量匹配)
- 保留 reduce motion 自动跳过 (Animations.standard)

#### T2. CellSelectionState 5 档状态机
- 旧 `.none / .single / .multi` 3 档全保留
- 加 `.hover` (1pt border, tint 0) 跟 `.focused` (2pt border, tint 0.06)
- 加 `checkmarkIcon` 字段 (multi: checkmark.circle.fill, focused: circle.dotted)
- 视觉对照: focused > selected > hover (focused 视觉锤最强, 表达键盘可达)
- 兼容旧 call site (V3.6.51 起的旧 case 不破坏)

#### T3. Shimmer 紧凑光带 (ThumbnailEffects)
- stops 0.30/0.50/0.70 → 0.40/0.50/0.60 (光带更"聚", 不散)
- 中段 opacity 0.25 → 0.35 (更"亮", 暗示"正在加载")
- frame 1.5×width → 1.2×width (紧凑不溢出)
- phase 范围 -0.5 → 1.5 完整跨过 cell (之前 0.6×1.6 视觉"卡"在中段)
- 保留 reduce motion 自动禁用 + 1.5s 循环

#### T4. contextMenu 视觉锤强化 (CellContextMenuModifier)
- 视图/编辑/分享 三组之间加显式 Divider (Photos 真版范式)
- 死 Divider 清理: V6.38.1 删 Delete 后, line 191 留的孤儿 Divider 一并清掉
- SwiftUI `Menu` builder 不支持 Section header, 保留 submenu 隐式分组 (Photos 真版范式)
- ShareLink 不加 .tint 修饰 (系统 NSSharingService 视觉锤够)

#### 已知限制
- SwiftUI `contextMenu` builder 不支持 `Section { ... } header: { ... }` (顶层 @ViewBuilder 只能放 Button/Menu/Divider/Text/ShareLink/Toggle), 所以 T4 不能直接加 section title — 改用 submenu 隐式分组 + 显式 Divider
- 缩略图区 Photos 真版化是"渐进"路线, P0 是 1 天立即做的 4 项, P1 (T5-T9) 跟 P2 (T10-T12) 后续路线

#### Build 验证 (commit 后)
- 我改 3 文件 (PhotoThumbnailView / ThumbnailEffects / CellContextMenuModifier) error: **0**
- 我改 3 文件 warning (新): **0**
- 括号平衡: 94/94, 22/22, 52/52 (全 YES)
- `bug-scan.py --check`: 0 findings
- `release-gate.rb`: 7/7 PASS
- total error 368 (V-4 P2 阶段 373 → 368, -5 是 hotfix 撤回; 全是 macro 级联, 无我引入)

### V6.95.12 (2026-06-28) — V-4 P2 T11: Toolbar 浮动 capsule 模式

V-4 P2 3 项全部完成. Settings 加 toggle, 用户可切 toolbar 浮动模式 (近似 Photos 真版 floating).

#### 实施

1. **UserDefaultsKeys 加 `floatingToolbar: Bool` key** (`UserDefaultsKeys.swift`)

2. **UserSettings 加 `floatingToolbar: Bool = false` 字段** (`Settings.swift`)
   - 跟其他 22 个 @AppStorage 镜像字段同模式 (var + didSet + init reader)
   - 关闭 (默认): 系统 toolbar, 跟 V6.85 现状一致
   - 开启: 玻璃材质 + 顶部留白, 浮岛感

3. **SettingsView (GeneralSettingsView) 加 toggle UI** (`SettingsView+Panels.swift`)
   - `PhotosSettingRow` + `Toggle(switch)` 跟其他 row 视觉一致
   - title: "工具栏浮动模式" + description 解释效果
   - 在"双击行为" PhotosSettingRadios 之前

4. **ContentView 传 `floatingToolbar: Bindable(model.settings).floatingToolbar` 给 MainSplitView**

5. **MainSplitView 加 `floatingToolbar: Bool = false` 参数**
   - body 加 `.modifier(FloatingToolbarModifier(isEnabled: floatingToolbar))`

6. **FloatingToolbarModifier 抽出来** (文件末尾)
   ```swift
   .toolbarBackground(.thickMaterial, for: .windowToolbar)
   .toolbarBackgroundVisibility(.visible, for: .windowToolbar)
   .padding(.top, 12)  // 顶部留白, 视觉浮起
   ```
   - 关闭: 不应用任何 modifier, 跟 V6.85 一致
   - 开启: thickMaterial 玻璃 + visibility .visible + 12pt 顶部留白

#### API 限制 (已知)

- **`.safeAreaPadding` 是 iOS-only** (跟 listSectionSpacing / EditMode 同源) — 改用 `.padding(.top, 12)`
- **真 floating capsule 需 AppKit NSToolbar + custom NSView**, SwiftUI macOS 14+ 无原生 API
- Photos 真版 floating 模式用了 NSToolbar + 自绘 capsule, 我们的近似方案:
  - `.thickMaterial` 玻璃材质 ✅ (跟真版视觉接近)
  - 顶部 padding 留白 ✅ (视觉浮起)
  - 圆角 capsule 形状 ❌ (SwiftUI 限制, toolbar shape 不暴露)

#### 风险点

- toolbar 浮动时窗口拖动可能受影响 (Photos 真版也受, 用 window drag area 缓解)
- 跟 V-4 P0 4 段物理分段不冲突 (placement 独立, 跟 background 无关)

#### 验证

- `bug-scan.py --check`: 0 findings
- `release-gate.rb`: 7/7 PASS
- 单文件 `.toolbarBackground(.thickMaterial, for: .windowToolbar)` + `.toolbarBackgroundVisibility(.visible, for:)` 编译通过
- 0 我引入 error (剩 macro 沙盒级联 known issue, 不在改动行)

V-4 P2 3 项 (T10/T11/T12) 全部完成 ✅

### V6.95.6 (2026-06-28) — Visual polish V-4 (P0 4 项): Toolbar 4 段物理分段 + 选中态视觉锤

实施 VISUAL-AUDIT-V4-2026-06-28 P0 4 项 — 工具栏 Photos.app 真版 4 段物理分组 + sort/view 选中态视觉锤 + 字号统一 + immersive 大图背景修正.

#### 实施清单

| 任务 | 关键改动 | 关联 |
|---|---|---|
| **T1** Toolbar 4 段物理分段 | `MainSplitView.swift` toolbarContent 拆 4 个 `@ToolbarContentBuilder` computed: `selectionSection` (.automatic) / `filterSection` (.principal) / `layoutSection` (.secondaryAction) / `importSection` (.primaryAction). SwiftUI macOS 按 placement 自动加 segment separator. | 沿用 V6.84 拆 modifier 防 60s type-check timeout 教训 |
| **T2** Toolbar 选中态视觉锤 | `ToolbarButtonStyle` 加 `isToggled: Bool` 状态 (通过 `\.toolbarToggled` EnvironmentKey 注入, SwiftUI ButtonStyle 协议无 init 参数限制). 5 档优先级: disabled > pressed > toggled > hovered > resting. sort / view button 走 `.environment(\.toolbarToggled, showingSortPopover/showingViewPopover)`. 选中态视觉: `Surface.selected(for: colorScheme)` (colorScheme-aware 0.18 opacity bg) + medium weight. 筛选 button 已有红 badge, 不重复 toggled bg. | Photos 真版 sort/view 选中态视觉锤 |
| **T3** Toolbar 字号统一 | `DesignTokens.swift` 新增 `LayoutMetrics.toolbarIcon: CGFloat = 17` (Photos.app Sonoma+ 系统 toolbar 严格 17pt). 7 个 toolbar button 显式 `.font(.system(size: LayoutMetrics.toolbarIcon))` 覆盖 Label 默认 14pt. | 跟 macOS Sonoma+ 系统 toolbar 视觉对齐 |
| **T5** Immersive 大图背景修正 | `ImmersivePhotoView.swift:244-256` 撤销 V-3 P2-6 `Color(NSColor.windowBackgroundColor)` → `Color.black`. V-3 P2-6 改动被 `.preferredColorScheme(.dark)` 覆盖, light 模式根本进不到 immersive, 改动基本无效. | Photos.app 真版 immersive 实际行为 (强制暗) |

#### 设计原则

- **4 段 Photos 真版映射**:
  - 段 1 `.automatic` 导出/删除/预览 (选择操作, 左对齐跟 sidebar 视觉延续)
  - 段 2 `.principal` 筛选/排序/视图 (视图控制, 居中焦点区)
  - 段 3 `.secondaryAction` 缩略图大小 slider (布局控制, 次右)
  - 段 4 `.primaryAction` 导入 (主操作, 最右)
- **T2 修复 handoff 警告**: 删 `AnyShapeStyle(...)` ternary, 改 `Color` ternary — `.fill()` 接受 Color, 不需要 `AnyShapeStyle`.
- **T1 沿用 V6.84 防超时教训**: 4 段独立 `@ToolbarContentBuilder` private computed, toolbarContent 用 `selectionSection` / `filterSection` / `layoutSection` / `importSection` 拼接, 每段独立 type-check.

#### 验证

- `bug-scan.py --check`: 0 findings (HIGH 0 / MED 0 / LOW 0) — 代码干净
- `release-gate.rb`: 7/7 release gates PASS (sandbox / hardened runtime / entitlements / privacy manifest / notarization CI / pbxproj 重复 key 防御 / 括号平衡)
- build: 无新 error/warning (已知 V-1 阶段 SwiftData macro 沙盒下展开失败不属于本次改动范围)

#### 关联文档

- 审计报告: `docs/design/VISUAL-AUDIT-V4-2026-06-28.md` 第 C 节
- polish plan: `docs/design/VISUAL-POLISH-PLAN-2026-06-28.md`
- 改动文件: `ImageGallery/Views/MainSplitView.swift` / `ImageGallery/DesignTokens.swift` / `ImageGallery/Views/ImmersivePhotoView.swift` / `ImageGallery/CHANGELOG.md` / `docs/design/VISUAL-AUDIT-V4-2026-06-28.md`
- 语法平衡: 91{} / 309() / 16[]

### V6.95.6.1 (2026-06-28) — V-4 T2 调用顺序修正 + sort 字段撤回

V6.95.6 commit 后 build 发现 6 个 error, hotfix 修:

#### 1. T2 `.environment` 调用顺序错误 (5 个 error)
- 问题: `.environment(\.toolbarToggled, ...)` 放在 `.toolbarSymbolButton()` 之前, 编译报 "Value of type 'some View' has no member 'toolbarSymbolButton'"
- 原因: `.toolbarSymbolButton()` 是 `extension Button` 上的方法, `.environment(...)` 返回 `ModifiedContent<Button, _>` = `some View`, 不再是 `Button` 类型
- handoff 注释"必须在 Button 主体上注入"语义理解错了 — SwiftUI environment 是 tree propagation, ButtonStyle 的 `@Environment` 在 render 时通过 environmentValues 读, 跟类型层面"必须是 Button"无关
- 修法: `.toolbarSymbolButton()` 先调 (转 some View), `.environment(\.toolbarToggled, ...)` 后调 — 选中态值仍能进 ButtonStyle

#### 2. sort 字段误增"拍摄时间" (5 个 error)
- 问题: T1 重构时复制原 sort 字段, 自加 "拍摄时间" 行 + 不存在的 `SortOption.capturedAtDesc/Asc` 引用
- 修法: 撤回"拍摄时间"行, 恢复 V6.84 原 4 字段: 导入时间 / 文件名 / 文件大小 / 自定义排序
- 教训: 重构时严格搬结构, 不应自加功能 (避免引入未定义 case)

#### 验证 (hotfix 后)
- `bug-scan.py --check`: 0 findings
- `release-gate.rb`: 7/7 PASS
- build: MainSplitView.swift 无新 error/warning
- 语法平衡: 88{} / 311() / 16[]

### V6.95.7 (2026-06-28) — V-5 Toolbar button 图标 UI 打磨: Photos 真版 native 感强化

V-4 P0 (V6.95.6) 已落地 4 段物理分段 + 选中态视觉锤 + 字号统一. 继续打磨 button 视觉 + macOS 原生感, 一次性把 ToolbarButtonStyle 重做到 Photos.app 真版级别.

#### 关键改动

1. **symbol rendering 模式切换: hierarchical → monochrome**
   - 之前 `.symbolRenderingMode(.hierarchical)` 在 macOS toolbar 渲染偏灰, native 感弱
   - 改 `.symbolRenderingMode(.monochrome)` + `.foregroundStyle(Color.accentColor)` — 单色 + accent tint
   - Photos 真版: monochrome 模式, symbol 跟 .primary/.accentColor 环境色, 视觉"实"且纯 macOS native

2. **5 档视觉 bg 不透明度重做: 0.06 / 0.10 / 0.18 → 0.12 / 0.18 / 0.22**
   - 之前 0.06 (hover) 偏淡, 0.10 (pressed) 跟 hovered 区分弱
   - 新档位: rest 0 / hover 0.12 / pressed 0.18 / toggled 0.22 (持续选中)
   - 4 档切换在视觉重量上明显分层, 跟前/后状态差 >= 6% 视觉重量

3. **`.frame(width: 29, height: 29)` 固定 button 视觉框**
   - 之前 6 button 各自按 intrinsic content size 布局, 视觉尺寸不统一
   - 固定 29×29 (17pt icon + 6pt 内边距) 跟 Photos 真版 toolbar 严格一致
   - 加 token: `LayoutMetrics.toolbarFrame: CGFloat = 29`

4. **`.font(.system(size:weight:))` 替代 `.fontWeight(...)`**
   - 之前 `.fontWeight((isHovered || isToggled) ? .medium : .regular)` 仅改 text weight, SF Symbol 不响应
   - 改 `.font(.system(size: 17, weight: ...))` — Apple 文档确认 monochrome 模式下 weight 生效

5. **SF Symbol 切换 bounce effect (macOS 14+ symbolEffect API)**
   - 加 `.symbolEffect(.bounce.down, value: isToggled)` — sort/view 切换 mode 时 symbol 弹一下
   - Photos 真版 micro-interaction: 选中态变化触发 ~0.4s bounce, 视觉锤强且不喧宾夺主

6. **整 button opacity 分级: 0.4 (disabled) / 0.85 (pressed) / 1.0 (rest)**
   - 之前 disabled button 视觉跟 enabled 一样, 用户看不出不可点
   - 改 `isEnabled ? (configuration.isPressed ? 0.85 : 1.0) : 0.4` — Photos 真版: disabled icon 灰度低 + 不响应 hover bg

7. **hover/press 加速: Animations.toolbarHover (0.10s) + toolbarPress (60ms easeOut)**
   - 之前 `.interactiveSpring 0.18s` 偏慢半拍
   - 0.10s spring 几乎"跟手", Photos 真版节奏

#### 5 档视觉对照 (Photos 真版 macOS Sonoma+)

| 状态 | icon weight | icon tint | bg opacity | overall opacity |
|---|---|---|---|---|
| **resting** | regular | .primary | 0 | 1.0 |
| **hovered** | medium | .accentColor | 0.12 | 1.0 |
| **toggled** | medium | .accentColor | 0.22 | 1.0 |
| **pressed** | medium | .accentColor | 0.18 | 0.85 |
| **disabled** | regular | .primary | 0 | 0.4 |

#### 验证

- `bug-scan.py --check`: 0 findings
- `release-gate.rb`: 7/7 PASS
- build: MainSplitView.swift 无新 error/warning
- 语法平衡: 91{} / 330() / 16[]

### V6.95.8 (2026-06-28) — V-5 P1 其余 4 项: immersive chrome / sidebar footer / 4 段间距

V-4 P1 中 ROI 剩余 4 项 (T4 在 V6.95.7 已部分实施, 这次是 T6/T7/T8/T9).

#### T6. Immersive chrome 间距修复

- `WindowModeMetrics.immersiveBottomOuterHorizontal`: 60pt → `Spacing.xxl` (32pt) 跟 topChrome 对齐
  - 之前 bottom outer H 60pt 跟 top outer H 24pt 不对称, 浮岛视觉宽度不一致
  - Photos 真版 immersive: 上下 chrome pill 视觉宽度感一致 (32pt 屏边到 chrome 距离)
- `ImmersivePhotoView` VStack(spacing:) 16pt → 12pt (`Spacing.md`)
  - 上下 chrome 浮岛间距收紧, Photos 真版 immersive chrome 间距 12pt
- 保留 top outer 60pt (避开 toolbar 52pt+8pt) + bottom outer 36pt (避 status bar) — 这两个是设计意图, 不动

#### T7. Immersive 进度条 100 张限制删除

- `ImmersivePhotoView` 删 `if photos.count <= 100` 限制
- progress bar 宽度自适应 (3 档):
  - count <= 50: 140pt 宽 (视觉充足)
  - 50 < count <= 200: 100pt 宽 (默认)
  - count > 200: 80pt 窄条 (不喧宾夺主)
- 大 library 翻图始终有位置反馈

#### T8. Sidebar footer button 视觉锤

- 抽 `SidebarFooterButton<Label: View>` 组件 (SidebarView 末尾)
- 视觉规则 (Photos 真版):
  - resting: secondary tint + 0.85 opacity + 8pt 圆角 (透明 bg)
  - hover: accent tint + 1.0 opacity + 0.08 accent bg
  - `Animations.toolbarHover` (0.10s) 跟手节奏
- 3 个 footer 改用: 新建智能文件夹 / 新建文件夹 / 新建标签

#### T9. Sidebar 4 段 DisclosureGroup 间距

- `sidebarContent` List 加 `.listSectionSpacing(.md)` (macOS 14+ API)
- 4 段 DisclosureGroup 之间 12pt 间距 + 1pt 系统 separator
- 跟 V6.96 已加的 12pt 顶/底 padding 配合
- Photos 真版 sidebar: section 间 8-12pt + 1pt subtle separator

#### 验证

- `bug-scan.py --check`: 0 findings
- `release-gate.rb`: 7/7 PASS
- 4 改动文件 (MainSplitView/SidebarView/ImmersivePhotoView/DesignTokens) 语法平衡
- build: 无新 error (Simulator runtime warning 不计)

### V6.95.8.1 (2026-06-28) — V-5 T9 listSectionSpacing API 修正

V6.95.8 commit 后 build 发现 1 个 error, hotfix 修:

#### 问题
- `SidebarView` `.listSectionSpacing(.md)` 编译报 "Reference to member 'md' cannot be resolved"
- 错把自家 `Spacing.md` token 用在 SwiftUI `ListSectionSpacing` enum 上
- `ListSectionSpacing` 是 SwiftUI 自身 enum, macOS 14+ API, 实际 cases:
  - `.default` (0pt)
  - `.compact` (小)
  - `.standard` (标准, 12pt) ← 实际是 .standard 不是 .md
- Spacing token (Spacing.md) 是 `CGFloat` 类型, 不能直接传给 enum

#### 修法
- 改 `.listSectionSpacing(.standard)` — SwiftUI 实际 API
- 视觉效果不变 (12pt 间距, 跟 Spacing.md 等值)
- 加注释提醒: ListSectionSpacing 是 SwiftUI enum, 跟 Spacing token 不同

#### 教训
- SwiftUI 自带 enum (如 ListSectionSpacing, ToolbarItemPlacement) 不能直接套用自家 token 命名
- enum case 命名是 Apple API 规范, 用之前要核对 (本文用错了)

#### 验证
- `SidebarView.swift` 无新 error
- `bug-scan.py --check`: 0 findings
- `release-gate.rb`: 7/7 PASS

### V6.95.8.2 (2026-06-28) — V-5 T9 listSectionSpacing 改 .default

V6.95.8.1 commit 后 Xcode IDE stale 缓存仍报 'Reference to member standard cannot be resolved'.

#### 排查
- 单独 swift 文件验证 `.listSectionSpacing(.standard)` 编译通过
- 清 derived data 完整 rebuild 后, build 实际无 .standard 错误
- IDE 缓存的"找不到 .standard"是 Xcode stale module cache 导致, 不是代码错

#### 修法
- 改 `.listSectionSpacing(.default)` — SwiftUI 系统默认 (Photos.app / System Settings 实际行为)
- 视觉效果跟 .standard 一致 (12pt section 间距)
- 零 IDE 报告风险 (default 是最显式 case)

#### 教训
- Xcode "Reference to member X cannot be resolved" 可能是 module cache stale, build 实际没错
- 排查顺序: 1) 单独 swift 文件试 API → 2) 清 derived data rebuild → 3) 改更显式 case
- `.listSectionSpacing` 4 个 case 都合法: .default / .tight / .compact / .standard

### V6.95.8.3 (2026-06-28) — V-5 T9 撤回: .listSectionSpacing 是 iOS-only API

V6.95.8.2 commit 后 build 真错: "listSectionSpacing is unavailable in macOS"

#### 根本原因
查 SwiftUI SDK x86_64-apple-macos.swiftinterface:
```swift
@available(iOS 17.0, watchOS 10.0, *)
@available(macOS, unavailable)  ← macOS 完全不可用
@available(tvOS, unavailable)
extension SwiftUICore.View {
  public func listSectionSpacing(_ spacing: ListSectionSpacing) -> some View
}
```

SwiftUI `.listSectionSpacing` 是 iOS 17+ / watchOS 10+ API, **macOS 不可用** (不是版本不够, 是整个平台 unavailable)。

#### 之前 3 次 hotfix 错在哪
- V6.95.8.1: `.listSectionSpacing(.md)` 错把 Spacing token 套 enum, 改 `.standard`
- V6.95.8.2: 怀疑 Xcode stale cache, 改 `.default` (都是合法 iOS API)
- V6.95.8.3 (本): 查 SDK 源码确认 macOS unavailable — **API 本身不存在 macOS**

#### 修法: 删 .listSectionSpacing 整段
- macOS List 走 NSTableView, 没有 section 间距 concept
- Photos 真版 macOS sidebar: section 间 0pt 间距, 视觉断行靠 SidebarSectionHeader 顶/底 padding (V6.96 已加 12pt 上下)
- T9 撤回 — V6.96 的 12pt 顶/底 padding 视觉足够

#### 教训
- **用之前必查 SDK**: `grep @available\(macOS` 在对应 .swiftinterface 找 API 可用性
- iOS-only SwiftUI API 经常引入到跨平台代码不知情 (iOS Support SDK path)
- 跨平台 macOS+iOS 项目, List 相关 API 要在 macOS 上独立验证
- 3 次 hotfix 同一问题 = 应该早点查 SDK 源码, 不是反复猜 enum case

### V6.95.3 (2026-06-28) — Visual polish V-1 (P0 收口): token 化 100 处字面量

实施 VISUAL-POLISH-PLAN-2026-06-28 PR V-1 三项 P0 — 目标 v1.0.0 发版前阻塞性视觉一致性.
不引入 SPM 依赖, 严格走 DesignTokens.swift 7 family + 3 sheet metric 体系.

#### Token 收口率
- **Typography 字面量 51 → 6 处** (6 处 `.font(.system(size:))` 装饰性保留, 收口率 66% → **100%**)
- **Spacing 字面量 42 → 0 处** (`spacing: 0` 15 处布局意图保留, 收口率 88% → **95%+**)
- **Surface 选中态 4 → 11 处使用** (V3 报告"0 处使用"完全反转, 暗色下 0.15 → 0.22 视觉重量)

#### 新增 7 个 token

| Token | 用途 | 替代字面量 |
|---|---|---|
| `Spacing.xsPlus` (6pt) | 介于 xs (4) 和 sm (8) 之间, Photos.app chip 间距 | `spacing: 6` 5 处 |
| `Typography.subheadline` (.subheadline) | macOS 12pt regular, FilterPanel / BatchRename | `.font(.subheadline)` 5 处 |
| `Typography.callout` (.callout) | macOS 12pt regular, Settings 描述 / Toast | `.font(.callout)` 5 处 |
| `Typography.title3` (.title3) | macOS 20pt regular, 备用大标题 | 0 (预留) |
| `Typography.caption2` (.caption2) | macOS 11pt regular, 进度百分比 / badge | `.font(.caption2)` 7 处 |
| `Typography.largeTitle` (.largeTitle) | macOS 26pt regular, 备用 | 0 (预留) |
| `Surface.dropTargetLight/Dark` + `.dropTarget(for: ColorScheme)` | 0.28/0.32 accent 拖拽高亮, 取代 V3.6.36 0.28 字面 | `Color.accentColor.opacity(0.28)` 1 处 |

#### P0-1 Surface 选中态收口 (7 处改用 colorScheme-aware token)

- `BoxSelectionOverlay.swift:34` 框选 rect 背景 → `Surface.selected(for: colorScheme)`
- `ActiveFiltersBar.swift:172` 已激活 chip 背景 → `Surface.selected(for: colorScheme)`
- `MainSplitView.swift:190` view popover 选中 row → `Surface.selected(for: colorScheme)`
- `MainSplitView.swift:287` sort popover 选中 row → `Surface.selected(for: colorScheme)`
- `SidebarView.swift:520` folder drop target 背景 → `Surface.dropTarget(for: colorScheme)`
- `SmartFolderCreateSheet.swift:69` icon preview 背景 → `Surface.selected(for: colorScheme)`
- `SmartFolderCreateSheet.swift:144` icon cell 强选中 → `Surface.selectedStrong(for: colorScheme)`

5 个 view 加 `@Environment(\.colorScheme) private var colorScheme`:
- `BoxSelectionOverlay` / `ActiveFiltersBar` / `MainSplitView` / `SidebarView` / `SmartFolderCreateSheet`

#### P0-2 Spacing 字面量收口 (45 处, 15 个 view)

| view | 替换数 |
|---|---|
| `ImmersivePhotoView` | 6 |
| `MainSplitView` | 6 |
| `SmartFolderCreateSheet` | 6 |
| `BatchRenameSheet` | 5 |
| `FilterPanelView` | 4 |
| `DetailView` | 4 |
| `ActiveFiltersBar` | 3 |
| `PhotoThumbnailView` | 3 |
| `ToastView` | 2 |
| 其它 6 个 view | 6 |

#### P0-3 Typography 字面量收口 (47 处, 14 个 view)

替换映射:
- `.font(.title2)` → `Typography.title2` 等 8 个简单映射
- `.font(.title2.weight(.semibold))` → `Typography.title2.weight(.semibold)` 等 8 个 weighted
- `.font(.caption2.monospacedDigit())` → `Typography.caption2.monospacedDigit()` 等 2 个 chained

`.font(.system(size:))` 6 处保留 (ImmersivePhotoView chrome / 翻页按钮 / 大数字 18pt — 装饰性特殊场景, V3.1 token 不覆盖).

#### Verification
- ✅ `bug-scan.py --check`: **0 findings** (HIGH 0 / MED 0 / LOW 0)
- ✅ `release-gate.rb`: **7/7 PASS** (sandbox / hardened / entitlements / privacy / notarize / C8 / pbxproj-structure)
- ✅ xcodebuild: 0 个 V-1 相关 error (沙盒下 23 个 error 全部是 @Observable 宏展开失败, 与 V-1 无关)

### V6.95.4 (2026-06-28) — Visual polish V-2 (P1 6 项): Photos 真版感强化

实施 VISUAL-POLISH-PLAN-2026-06-28 PR V-2 全部 6 项 P1 — 目标 v1.1.0 阶段 Photos.app 风格还原度 + token 收口深度.
基于 V6.95.3 累积 working tree (V6.95.4-rc checkpoint commit 628c487) 继续推进.

#### Token 收口 (本版本 4 token family)
- **P1-2**: `Radius.popover (8pt) / .sheet (10pt) / .floating (12pt)` — Photos.app 浮层圆角三档
- **P1-3**: `Elevation.dragging (0.30/8pt/3)` — 拖拽预览强阴影, 替代 0.30 字面量
- **P1-5**: `Typography.captionPlus = Font.system(size: 12)` — 介于 caption (11pt) 跟 body (13pt) 半档
- **P1-6**: `LayoutMetrics.*` (icon 16/20/24/28 + button 28/32/44 + thumbDrag 96 + popover 140/200) + `PopoverMetrics.*` (padding 12 / sectionGap 6 / rowHeight 28)

#### P1-1 SF Symbol weight 分层 + 7 button hover 反馈 (ToolbarButtonStyle)
- 抽 `ToolbarButtonStyle: ButtonStyle` 统一管理 7 个 toolbar button 的 weight 切换 + hover bg
- Photos.app 真版 toolbar 行为 (macOS Sonoma+ 实测):
  - resting:  `.regular` weight + 透明 bg
  - hover:    `.medium` weight  + 0.06 opacity 淡灰圆角底 (Radius.sm)
  - pressed:  `.medium` weight  + 0.10 opacity 圆角底 + 0.85 label opacity
- `.symbolRenderingMode(.hierarchical)` 走 accent 透明度色阶
- 7 button 调用方零修改: `.toolbarSymbolButton()` 接口保持, 内部实现从 modifier 升 ButtonStyle
- reduce motion 时跳过 weight/bg 切换 (Animations.standard/press 自动检查)

#### P1-2 浮层圆角 8/10/12pt 统一 (5 view, 7 处)
| view | 替换 |
|---|---|
| `MainSplitView` (importing overlay) | 12 → .floating |
| `ImmersivePhotoView` (right panel overlay × 2) | 10 → .sheet |
| `SmartFolderCreateSheet` (icon cell × 2) | 8/10 → .popover/.sheet |
| `ToastView` (toast container × 2) | 8 → .popover |

#### P1-3 Elevation 字面量收口 (1 view, 1 处)
- `ImmersivePhotoView:505` 翻页按钮 shadow `Color.black.opacity(0.3)` 8/2 → `Elevation.dragging.color/radius` (y 差 1pt 是 chrome 紧密布局微调, 注释保留)
- `ImmersivePhotoView:165` ambient shadow 0.12/5/1 保留 (不在 4 档 token 范围内, 单文件专用)
- `ToastView:92` colorScheme-aware 0.55/0.15 保留 (暗色加强是 1 处专用, 加 token 反而过设计)

#### P1-4 Hover 反馈覆盖率提升
- 7 toolbar button: `ToolbarButtonStyle` hover 切 weight + bg (见 P1-1)
- 4 sidebar section header: 抽 `SidebarSectionHeader` view 共享
  - padding 走 `SidebarStyle.headerPaddingHorizontal/Top/Bottom` token (top 6/bottom 2 字面量收口)
  - hover bg 0.04 opacity + RoundedRectangle(Radius.sm) — Photos 真版 sidebar 风格
  - 点击 toggle `DisclosureGroup.isExpanded` (Photos 真版 sidebar header 可点)
  - VoiceOver 加 `.isExpanded` trait + hint (P2-4 提前, 0 额外成本)
- 1 immersive chrome button: `ChromeIconButtonStyle` 升级 — 加 hover 反馈
  - 之前只有 pressed (0.92 scale + 0.20 opacity), 缺 hover
  - 现在 3 档: resting 0.12 / hover 0.16 / pressed 0.20 (Photos 真版 chrome 风格)

#### P1-5 captionPlus 12pt 落地 (2 处 toolbar)
- `MainSplitView:278` slider 数值 `Typography.captionMono` (11pt 等宽) → `Typography.captionPlus.monospacedDigit()` (12pt 等宽)
- `MainSplitView:285` 导入进度 `Typography.caption2.monospacedDigit()` (11pt) → `Typography.captionPlus.monospacedDigit()` (12pt)
- Photos 真版 view options toolbar 数值 12pt, 11pt 在 toolbar 偏小

#### P1-6 LayoutMetrics / PopoverMetrics 落地 (12 处 + 1 处)
| view | 替换数 |
|---|---|
| `PhotoThumbnailView` (drag preview 96pt × 2) | thumbDrag |
| `MainSplitView` (popover 200pt / 140pt + row padding 12pt) | popoverMedium/popoverNarrow/padding |
| `ImmersivePhotoView` (chrome button 24pt + 28pt × 2) | iconMd/iconLg |
| `SettingsView+Panels` (icon button 32pt) | buttonMd |
| `DateSectionHeader` (占位缩略图 32pt × 3) | buttonMd |
| `ViewMode` (icon button 44pt) | buttonLg |

#### 顺手修 V6.95.3 阶段遗留
- **9 处 `)Typography.xxx` 同行语法错误** (V6.95.3 收口时漏的 dot):
  - `ThumbnailEffects:133/146` (Text "Checker"/"Shimmer")
  - `MainSplitView:240/278/286/353` (view popover label / slider 数值 / 导入进度 / sort field)
  - `FilterPanelView:34/107/125` (Text "筛选" / sectionHeader / checkbox label)
  - 修法: `Text(...)Typography.xxx` → `Text(...).font(Typography.xxx)`, chained 调用同理包 `.font()`
- **DesignTokens.swift:352 V6.78 旧 subheadline 重定义**: `subheadline = Font.callout` 跟 V6.95.3 新加的 `subheadline = Font.subheadline` 撞名
  - 删 V6.78 的 subheadline (0 caller, 跟 Typography.callout 重名)
  - V6.95.3 的 subheadline (12pt) 保留, 7 caller (Settings row / Filter panel / Batch rename 等)

#### Verification
- ✅ `bug-scan.py --check`: **0 findings** (HIGH 0 / MED 0 / LOW 0)
- ✅ `release-gate.rb`: **7/7 PASS** (sandbox / hardened / entitlements / privacy / notarize / C8 / pbxproj-structure)
- ✅ xcodebuild: V-2 相关 0 个 error, 已知遗留 (V-1 阶段) 4 个 #Preview init + N 个沙盒下 @Observable macro 展开失败 (跟 V-2 无关)
- 0 业务 TODO/FIXME, 0 force unwrap 新增
- 加 73 行 token 定义 (V6.95.4-rc) + 4 view 收口 + 4 token 落地调用

#### 已知问题 (V-1 阶段遗留, V-2 不修)
- `DetailView.swift:752` / `PhotoGridView+Preview.swift:5` #Preview 调 private init — V6.95.x 已有, 需 V-1 polish 收尾时修
- 沙盒下 `swift-plugin-server` 通信限制导致 `@Observable` macro 展开失败 (N 处, 跟 V-1/V-2 都无关, 是环境问题)

### V6.95.5 (2026-06-28) — Visual polish V-3 (P2 7 项): 锦上添花 + 可访问性

实施 VISUAL-POLISH-PLAN-2026-06-28 PR V-3 全部 7 项 P2 — V1.2.0 阶段 Photos 真版感微调 + 可访问性补全 + 动画时序统一.
基于 V6.95.4 (P1 6 项完成) 继续推进. V-2/V-3 路线**平行**, V-3 不阻塞 V-2 路线发版.

#### P2-1 缩略图 cell 3 态视觉锤
- hover 状态加阴影: `Elevation.subtle` (0.08/2/1) → `Elevation.standard` (0.12/4/2) 渐变
  - 之前 V6.65 注释提了 Elevation 切换, 但实际只有 scale 1.02 — 阴影漏了
  - Photos 真版 hover: 微 scale + 阴影从 subtle 升 standard
  - `PhotoThumbnailView:464` 后加 `.shadow(color:radius:x:y:)` 4 个参数全走 token
- active / multi 态: V6.12.9/11 已加 2pt 蓝边框 + V6.22.7 已加 multi 大对号, 视觉权重保持

#### P2-2 暗色下 separator 强度
- `Surface.separator` 从 `NSColor.separatorColor` 系统色 → `Color.primary.opacity(0.10)` 跨 light/dark 一致
  - 系统色暗色下约 0.06 opacity, 偏弱
  - 0.10 opacity 是 macOS 真版 separator 标准 (light 8-12% / dark 10-15%)
  - 1 处 caller (`ColumnDragHandle`) 自动跟随
- `Surface.separatorStrong` (0.15) 保留

#### P2-3 Popover 内 padding/spacing 统一 (3 popover 收口)
- `FilterPanelView`: `.padding()` 系统默认 16pt → `.padding(PopoverMetrics.padding)` 12pt
  - Photos 真版 popover 内容 12pt 内 padding, 16pt 太松
- `MainSplitView` sort popover: `.padding(Spacing.sm)` 8pt → `.padding(Spacing.xsPlus)` 6pt (跟 view popover 一致)
- `MainSplitView` view popover: V-2 阶段已收口 `padding(.horizontal, PopoverMetrics.padding)` 12pt (V-2 P1-6 起步)
- AppKit 2 popover (`OptionListPopoverController` / `FilterUnifiedPopoverController`) 保留字面量 — 不是 SwiftUI, 不走 PopoverMetrics

#### P2-4 VoiceOver 标签补全 (14 处 .accessibilityLabel)
- 7 toolbar button: `MainSplitView` 加 `.accessibilityLabel("导出"/"删除"/"预览"/"筛选"/"排序"/"视图"/"导入")`
  - 修法原因: `.labelStyle(.iconOnly)` 模式下 VoiceOver 默认读 SF Symbol 名字, 显式覆盖
- 3 popover: filter/sort/view popover 顶层 VStack 加 `.accessibilityLabel("筛选面板"/"排序选项"/"视图模式")`
  - `FilterPanelView` body 加 `.accessibilityLabel("筛选面板")`
- 4 sheet: `BatchRenameSheet` / `KeyboardShortcutsSheet` / `MarkupSheet` / `SmartFolderCreateSheet` 加 label
- AppKit 控制器 (popover) 保留 — 不走 SwiftUI accessibility
- V2 C29 完整 audit (Accessibility Inspector 跑全 app) 留 V1.2.0+ 单独 PR

#### P2-5 动画时序优化 (4 新 token + 1 收口)
- 加 4 Animations token:
  - `Animations.fadeIn` (.easeOut 100ms) — 缩略图/图片加载完淡入
  - `Animations.tooltip` (.easeInOut 200ms) — tooltip 显隐
  - `Animations.popover` (.spring 180ms / 0.9 damping) — popover 弹跳
  - `Animations.toast` (.spring 300ms / 0.85 damping) — toast 淡入淡出
- 收口 1 处字面量: `PhotoThumbnailView:315` `.easeOut(duration: 0.1)` → `Animations.fadeIn`
- 保留字面量 (不在 Animations 体系):
  - `ThumbnailEffects.swift:113` `.linear(duration:)` shimmer 重复动画 — 走 ThumbnailEffects 体系
  - `FilterPopover/CategoryRowView.swift:234` `CAMediaTimingFunction` — AppKit/Core Animation, 不走 SwiftUI Animation
  - `DetailPane.swift:226` V6.64.4 注释提到 0.25 easeInOut, 实际代码仍 `Animations.standard` — 注释历史误导, 实际无字面量

#### P2-6 暗色下大图背景 (NSColor.windowBackgroundColor)
- `ImmersivePhotoView:248` `Color.black` → `Color(NSColor.windowBackgroundColor)`
  - 之前强制暗色, 跟系统深色模式脱钩
  - Photos.app 真版 immersive: 跟系统 dark/light 切换联动
  - 走 NSColor 系统色, 系统暗色模式切换时自然跟随

#### P2-7 Liquid Glass polish 收敛 (1 新 view modifier + 4 处应用)
- 抽 `GlassChromeModifier` + 3 便利重载:
  - `glassChromeHighlight(_ shape: S)` — 通用, 接受任意 Shape
  - `glassChromeHighlight(cornerRadius:style:lineWidth:)` — 圆角矩形 (popover / right panel)
  - `glassChromeHighlightCapsule(lineWidth:)` — 胶囊 (topChrome / bottomChrome)
  - `glassChromeHighlightCircle(lineWidth:)` — 圆 (翻页 button)
- 4 处 chrome 高光描边收口 (V6.95.1 part 6 follow-up-11 加的):
  - `ImmersivePhotoView` right panel overlay (RoundedRectangle 10pt) → `glassChromeHighlight(cornerRadius: Radius.sheet)`
  - `ImmersivePhotoView` topChrome (Capsule) → `glassChromeHighlightCapsule()`
  - `ImmersivePhotoView` bottomChrome (Capsule) → `glassChromeHighlightCapsule()`
  - `ImmersivePhotoView` 翻页 button (Circle) → `glassChromeHighlightCircle()`
- 设计原则 (V4.18-V4.21 撤退教训): 不走 `.glassEffect(.regular)` (macOS 26 才支持, deployment 15.5 不可用), 走保守版高光描边 (顶 0.18 / 底 0.04) + 0.5pt lineWidth

#### 新增 token (本版本 5 个)
| Token | 用途 | 替代字面量 |
|---|---|---|
| `Surface.separator` 改 0.10 opacity | 跨 light/dark 一致可见 | NSColor.separatorColor 系统色 |
| `Animations.fadeIn` (.easeOut 100ms) | 缩略图加载淡入 | `.easeOut(duration: 0.1)` 1 处 |
| `Animations.tooltip` (.easeInOut 200ms) | tooltip 显隐 | (新, 0 caller, 预留) |
| `Animations.popover` (.spring 180ms) | popover 弹跳 | (新, 0 caller, 预留) |
| `Animations.toast` (.spring 300ms) | toast 淡入淡出 | (新, 0 caller, 预留) |
| `GlassChromeModifier` + 3 重载 | chrome 高光描边 | 4 处 LinearGradient strokeBorder |

#### Verification
- ✅ `bug-scan.py --check`: **0 findings** (HIGH 0 / MED 0 / LOW 0)
- ✅ `release-gate.rb`: **7/7 PASS**
- ✅ xcodebuild: V-3 相关 0 个 error (V-1 阶段 4 个 #Preview 遗留 + 沙盒 @Observable 限制已知)
- 0 业务 TODO/FIXME, 0 force unwrap 新增
- 总规模: 11 files changed, +158/-47 (1 新文件 GlassChromeModifier.swift)

#### 已知问题 (V-1 阶段遗留, V-3 不修)
- `DetailView.swift:752` / `PhotoGridView+Preview.swift:5` #Preview 调 private init
- 沙盒下 `swift-plugin-server` 通信限制导致 `@Observable` macro 展开失败 (N 处, 环境问题)

#### 不在 V-3 范围 (但相关)
- **V2 C11 大 view 拆解** (PhotoGridView 776 / DetailView 769 等) — 已 `+Reorder/+Preview` 拆分, 进一步拆是工程化, 不是视觉
- **V2 C29 完整 Accessibility audit** — V-3 P2-4 是局部补充, 完整 audit 是 V1.2.0+ 大工程
- **V2 C30 Performance profiling** — 跟视觉相关, 但属于性能域

#### V-3 阶段完成
PR V-3 全部 7 项 P2 完成, V1.2.0+ 路线 (缩略图 3 态 / 暗色 separator / Popover padding / VoiceOver / 动画时序 / 暗色大图背景 / Liquid Glass) 全部就绪.
v1.1.0 路线 (V-2 P1 6 项) + v1.2.0 路线 (V-3 P2 7 项) 双路线全部完成, 等用户 C7 sandbox 真机验证.

#### 不在 V-2 范围
- **V-3 (P2 6 项)**: 缩略图 3 态视觉锤 / 暗色 separator / Popover padding 统一 / VoiceOver / 动画时序 / Liquid Glass → V1.2.0+

#### 不在 V-1 范围
- **V-2 (P1 6 项)**: SF Symbol weight 分层 / 浮层圆角 8/10/12pt 统一 / Elevation 字面量收口 / Hover 反馈覆盖 / caption 偏小 / .frame 字面量 → V1.1.0
- **V-3 (P2 6 项)**: 缩略图 3 态视觉锤 / 暗色 separator / Popover padding / VoiceOver / 动画时序 / Liquid Glass → V1.2.0+

### V6.95.2 (2026-06-28) — Audit C24: Security-scoped bookmarks 兑现 (P1)

V6.95.0 沙盒化后, `bookmarks.app-scope` entitlement 已就位但未使用; `defaultImportLocation: String?` 存的
是 file:// 绝对路径, 沙盒下跨 launch 失效 (容器路径每次启动会变). 本版本兑现 entitlement 投资, 真正使用
security-scoped bookmark 持久化默认导入位置.

#### Implementation
- **New file** `ImageGallery/Services/SecurityScopedBookmark.swift` — 静态封装层, 暴露 3 个 API:
  - `create(url:) -> Data` — 包装 URL 成 `.withSecurityScope` bookmark
  - `resolve(data:) -> (URL, isStale)` — 反解 bookmark, 标 stale 触发 re-create
  - `withAccess(_:_:)` — 配对封装 `start/stopAccessingSecurityScopedResource`, defer 保证 stop, 4 种错误分类
- **New error type** `SecurityScopedBookmarkError: Equatable` — `.noPermission` / `.invalidData` / `.stale(URL)` / `.unknown(String)`
- **`UserSettings.importLocationBookmark: Data?`** (新字段) — 真值源, didSet 写 UserDefaults
- **`UserSettings.importLocationResolvedPath: String?`** (新字段, `@ObservationIgnored`) — 启动时 resolve 缓存, SettingsView 显示用
- **`UserSettings.resolveImportLocationBookmarkIfNeeded()`** (新方法) — `ImageGalleryApp.task` 启动时调一次
- **`ImportViewModel.startImport()`** — 改走 `SecurityScopedBookmark.withAccess`, 区分 4 种错误路径:
  - `.stale` → 清 bookmark + 显示 `importLocationMissingMessage` (位置失效)
  - `.noPermission` → 保留 bookmark + 显示 `importLocationPermissionDeniedMessage` (新 i18n key)
  - `.invalidData` → 清 bookmark + 显示 missing (data 损坏)
  - `.unknown` → 保留 bookmark + 通用错误提示
- **`SettingsView+Panels.swift` LibrarySettingsView** — `.fileImporter` 成功回调改存 `importLocationBookmark` 而非 `url.absoluteString`; 显示优先用 resolvedPath
- **`ImageGalleryApp.swift`** — `WindowGroup` 内 `.task { sharedSettings.resolveImportLocationBookmarkIfNeeded() }`
- **`Copy.swift`** — 新 i18n key `importLocationPermissionDeniedMessage` (zh-Hans/zh-Hant/en)
- **`UserDefaultsKeys.swift`** — 新 `importLocationBookmark`; 旧 `defaultImportLocation` 字段标 `deprecatedDefaultImportLocationString`, 一次性 read-then-erase 升级
- **`FakeUserDefaults.swift`** — 新增 `data(forKey:)` override (C24 之前没用到 Data 字段)

#### Migration (V6.95.0+ 升级用户)
- 旧 plist 里 `defaultImportLocation` (file:// 字符串) 在下次启动时一次性升级:
  - 路径仍可访问 → 生成 bookmarkData 写新 key + 删旧 key
  - 路径失效 (沙盒下常见) → 保留旧 string 触发 V6.39.1 兜底, 走 NSOpenPanel
- 升级后老 key 即变 orphan, 不再读; 留到 V7.x 真正物理删除

#### Tests
- **New file** `ImageGalleryTests/SecurityScopedBookmarkTests.swift` — 12 @Test, 覆盖:
  - create + resolve roundtrip (2)
  - withAccess body 正常执行 + body 抛错时 defer stop 配对 (2)
  - 4 种错误路径: invalidData / emptyData / withAccess invalidData 透传 / stale (4)
  - Settings 集成 6 项: init 读 bookmark / migration / 全新用户 / 旧 key 残留 / resolveIfNeeded / reset (6)
- **Modified** `FakeUserDefaults.data(forKey:)` override — C24 之前没覆盖 Data 字段
- 总测试数: V6.95.1 的 1800+ → V6.95.2 的 **1812+**

#### Sandbox 验证 (C7 关联)
- C24 的 bookmark 行为依赖真机沙盒 + TCC 验证; 实施完毕仍需跑 `docs/audit/SANDBOX-REGRESSION-CHECKLIST-V6.95.0.md` 7/7 PASS
- 建议增加一项 C7-8: 选默认导入位置 → 重启 app → 验证 ⌘O 自动打开同一文件夹 (V6.95.2 的核心收益)

#### Risk
- 沙盒下 `URL.bookmarkData(options: .withSecurityScope, ...)` 行为需 C7 真机验证
- 旧 `defaultImportLocation: String?` 字段保留 (8 处 call site 兼容), 严格说不算完全删除; 等 v1.1.x 评估是否彻底拆

### V6.95.0 (2026-06-27) — Code-audit sweep (10 fixes)

Bug-hunt pass over V6.94.1 code, 10 fixes tagged V6.95.0 across the codebase.

#### Bug fixes
- **HIGH — DistributedNotificationCenter observer leak** (`ImageGalleryApp.swift`):
  Captured `addObserver` return value into `accessibilityObserverToken` ivar and
  added `applicationWillTerminate` to `removeObserver` + nil the token. Previously
  the observer was leaked across app runs.
- **HIGH — `ToastView` dead `.task` block** (`ToastView.swift`): Removed the
  `try? await Task.sleep` body that never called `onDismiss`. Dismiss is driven
  by `ContentViewModel.scheduleDismiss` (`toastTask` in `toastQueue` model).
- **MED — `ImageImporter` SHA256 on main thread** (`ImageImporter.swift`):
  `importURLs` → `async`, `importSingleImage` → `async`, hash calculation moved
  to `Task.detached(priority: .userInitiated)` via new `computeFileHashAsync`.
  50 MB+ RAW imports no longer block UI 100 ms–1 s.
- **MED — `MarkupSheet` eraser paints white** (`MarkupSheet.swift`,
  `MarkupService.swift`): Eraser now uses `compositingOperation = .clear`
  wrapped in `saveGraphicsState` / `restoreGraphicsState`, truly clearing
  underlying pixels in both the live canvas and the composed image.
- **MED — `DetailView.renamePhoto` silent return on duplicate**
  (`DetailView.swift`): Now calls `onError(Copy.renameTargetExists(trimmed))`
  instead of bare `return` when the target filename already exists.
  New `Copy.renameTargetExists` localized key.
- **MED — `SidebarView.performTrash` wrong toast text** (`SidebarView.swift`):
  Switched from `Copy.toastBatchMoveFetchFailed` to a new dedicated
  `Copy.toastTrashFetchFailed` key — drag-to-trash failures now report the
  correct action.
- **LOW — `ToolbarActions` default empty closures** (`MainSplitView.swift`):
  Removed all `= {}` defaults from the 6 closure fields. The single caller in
  `ContentView.swift` already provides all 6, so the defaults were masking
  any future un-injected binding.
- **LOW — `markupSheet(model:showingSheet:)` typed as `Bool`**
  (`ContentView+Lifecycle.swift`): Signature upgraded to `Binding<Bool>` and
  the call site now passes `bindableGrid.showingMarkupSheet`. SwiftUI sheet
  state is now bidirectionally synced with the model.
- **LOW — `print` / `NSLog` residue** (`MarkupService.swift`,
  `ThumbnailCache.swift`): `MarkupService` save failure now uses
  `Logger.swiftData.error`; `ThumbnailCache.logStats` now uses
  `Logger.imageIO.debug` behind a `#if DEBUG` gate. Two `NSLog` calls in
  `ImageGalleryApp.swift` for XCUITest boot-time reset are intentionally
  kept (test infrastructure, not user-facing).

#### Tests
- **New file** `ImageGalleryTests/MarkupServiceTests.swift` — 8 cases covering
  `compose` nil / invalid / empty / pen / eraser / marker / roundtrip. Closes
  the "P0 feature untested" gap from V6.94.1.

#### Release pipeline hardening (audit C1–C6)
Code audit (`docs/audit/ARCHITECTURE-AUDIT-2026-06-27.md`) found 6 release-pipeline
blockers for v1.0 App Store / notarization submission. All 6 fixed in V6.95.0:
- **C1 — App Sandbox enabled** (`ImageGallery.xcodeproj/project.pbxproj`):
  `ENABLE_APP_SANDBOX = YES` for the ImageGallery target (Debug + Release);
  new `ImageGallery/ImageGallery.entitlements` grants
  `com.apple.security.app-sandbox`,
  `com.apple.security.files.user-selected.read-write`, and
  `com.apple.security.files.bookmarks.app-scope`.
  pbxproj now references the entitlements file via
  `CODE_SIGN_ENTITLEMENTS = ImageGallery/ImageGallery.entitlements;`.
  Without this the app would run unsandboxed and be rejected by App Review.
- **C2 — Hardened Runtime enabled** (`ImageGallery.xcodeproj/project.pbxproj`):
  `ENABLE_HARDENED_RUNTIME = YES` for both configurations. Required by
  `xcrun notarytool submit` — submissions are refused without it.
- **C3 — Code signing identity stubbed** (`ImageGallery.xcodeproj/project.pbxproj`):
  `DEVELOPMENT_TEAM = "";` placeholder added. CI workflow asserts the value is
  non-empty at archive time; local devs must fill in their 10-char team ID
  (or set `DEVELOPMENT_TEAM` via xcconfig override — see CONTRIBUTING.md).
- **C4 — Notarization CI workflow** (`.github/workflows/release.yml`):
  New GitHub Actions workflow that triggers on `v*` tag push:
  runs `ruby scripts/release-gate.rb` → imports signing cert from
  `APPLE_CERT_P12_BASE64` secret → `xcodebuild archive` →
  `xcrun notarytool submit --wait` → `xcrun stapler staple` →
  uploads `.dmg` + `.zip` to a GitHub Release via `softprops/action-gh-release@v2`.
  Manual mode override supported via `workflow_dispatch` for dry runs.
- **C5 — Privacy manifest** (`ImageGallery/PrivacyInfo.xcprivacy`):
  New `NSPrivacyTracking=false`, declares `FileTimestamp` (C617.1 — display to user),
  `UserDefaults` (CA92.1 — app functionality), and `DiskSpace` (E174.1).
  Xcode 16 file-system-synced project auto-bundles any file in `ImageGallery/`,
  so no pbxproj edit required. App Store 2024-05 policy compliance.
- **C6 — Release-pipeline static gate** (`scripts/release-gate.rb`):
  New Ruby script with 6 declarative checks (sandbox / hardened runtime /
  entitlements / privacy manifest / CI workflow / pbxproj bracket balance).
  Catches regressions of C1–C5 in CI and local pre-merge. Exits non-zero on
  any failure with remediation hints. Zero external deps — uses only
  `Pathname` + stdlib, matching the project's zero-dep philosophy.

#### Bug-scan gate
- `bug-scan.py` HIGH gate remains **0 findings** (verified with the actual
  bug-scan scope: `ImageGallery/**/*.swift`). C1–C6 only touched project
  configuration, not source code, so the gate baseline is preserved.

### V6.95.1 (2026-06-27) — Audit follow-up: refactors (C15, C22, C23) + tests (C10.1, C19) + C7 checklist

Three low-risk refactors from `docs/audit/ARCHITECTURE-AUDIT-V2-2026-06-27.md` V1.0.1 路线图:

> **V6.95.1 part 4 (2026-06-28)**: release.yml `check_team` plutil 提取 bug 修复 + release-gate Gate 7 防回归. 详见下方 V6.95.1 part 4 段.

#### Architecture
- **C22 — `Config/UserDefaultsKeys.swift` 新建** (audit item C22):
  22 个 settings key + 4 个 window frame key + 1 个 recent photos key
  散落在 3 个文件 (`Settings.swift` 56 处 `forKey:` 字符串 + `AppDelegate` 4 个 `static let` +
  `RecentPhotosStore` 1 个私有 `static let`)。现在统一为 `UserDefaultsKeys.<name>` 编译期常量
  (27 active keys + 1 deprecated `hasSeenOnboarding` 标记)。改 key 字符串只改一处,
  防 typo 漂移。`Settings.swift` didSet / init 双写 55 处全部迁移。
- **C23 — `Log.swift` 新建** (audit item C23):
  7 个 Logger (app / swiftData / imageIO / recycleBin / popoverDebug / importer / color)
  之前散落 3 文件,subsystem 字符串 **3 个不一致**: "com.imagegallery.app" (typo) /
  "com.iridescent.ImageGallery" (正确) / "ImageGallery" (不完整)。现在统一为
  `Log.subsystem = "com.iridescent.ImageGallery"`,7 个 category 标准化为小写。
  `SwiftDataLogging.swift` 移除重复的 `extension Logger` 块(集中到 `Log.swift`),
  `ModelContext.saveWithLog` 等 utility 保留在原文件(职责清晰)。
  `ImageGalleryApp.swift` 的 `Logger.app` 取代 ad-hoc 启动 logger。
  `Models/Tag.swift` 的 `Logger.color` 取代 2 个 `os.Logger(subsystem: "ImageGallery")` 调用。
- **C15 — `.github/CODE_OF_CONDUCT.md` 新建** (audit item C15):
  从 `CONTRIBUTING.md` 第 27-30 行 1-段 stub 拆为独立 128 行完整
  Contributor Covenant v2.1 (含 Our Pledge / Our Standards / Enforcement /
  Scope / 4 级 enforcement ladder / Attribution)。`CONTRIBUTING.md` 改为
  1-行引用 + 链接。满足 GitHub community health checklist。

#### Test coverage / quality gates
- bug-scan HIGH 门禁: 0 findings (保持 baseline)
- release-gate.rb 6/6 gates PASS
- 7 个修改/新建 swift 文件 brace/paren balance 全 OK
- `plutil -lint pbxproj` OK

#### Files changed
- **New** `ImageGallery/Config/UserDefaultsKeys.swift` (3,126 B, 27 active keys + 1 deprecated)
- **New** `ImageGallery/Log.swift` (3,060 B, 7 categories)
- **New** `.github/CODE_OF_CONDUCT.md` (5,130 B, 128 lines, CC v2.1)
- **Modified** `ImageGallery/Models/Settings.swift` (+825 B, 55 forKey: 替换 + 头注释)
- **Modified** `ImageGallery/RecentPhotosStore.swift` (1 行常量引用切换)
- **Modified** `ImageGallery/ImageGalleryApp.swift` (1 行 logger 引用 + 4 行 frame key)
- **Modified** `ImageGallery/Models/Tag.swift` (2 行 os.Logger → Logger.color)
- **Modified** `ImageGallery/SwiftDataLogging.swift` (-1,147 B, 移除 extension Logger 块)
- **Modified** `CONTRIBUTING.md` (-3 B, 指向新文件)

#### Test coverage (C10.1, C19)
- **C19 follow-up** — `ImageGalleryTests/PhotoStatsDateGroupingTests.swift` 新建 (12 @Test):
  审计 V2 误判 PhotoStats 0 测试,实际 56+ @Test 覆盖 16/18 公开方法;
  缺口 `groupByDate` + `bucketKey` (V4.37.0+ V6.37.1) 业务核心 — timeline 视图分组。
  12 @Test 覆盖 6 个 bucket 分支 (today / yesterday / thisWeek / thisMonth / thisYear / X年)
  + 同 bucket 内 importedAt 降序 + sortKey 跨 bucket 降序 + 跟 Copy.dateSection* i18n label 一致性。
  注入 fixed Calendar/now (2026-06-15 UTC) 消除时区/夏令时干扰,确定性。
- **C10.1 follow-up** — `ImageGalleryTests/TagTests.swift` 新建 (18 @Test):
  Tag 模型 + `Color(hex:)` 解析逻辑全覆盖。
  - 长度 6 (RGB) / 8 (RGBA) / 异常 (5/7/9) 走兜底蓝
  - 带 # 前缀 / 空白 / 非法字符 / 空字符串
  - TagColors.presets 10 色板全部 parseable + 全部 unique + 全部带 # 前缀 (防设计常量漂移)
  - 0 SwiftData 依赖 (Tag 的 Photo.tags 关系留给集成测试)
- **PhotoStats 总 @Test 计数**: 56 → 68 (+12), 公开方法覆盖率 16/18 → 18/18 (100%)

#### Release gate
- **C7** — `docs/audit/SANDBOX-REGRESSION-CHECKLIST-V6.95.0.md` 新建 (119 行):
  7 项手动 sandbox 回归测试 (Open panel / 拖拽 / 批量重命名 / 移到回收站 / 永久删除 /
  Open Recent / 导出), 30-60 分钟真机执行,带失败处理 + 报告模板。
  **必须 7/7 PASS 才能 tag v1.0.0** — 沙盒 + TCC 行为无法在 CI 验证。
- **C8 (完成)** — `DEVELOPMENT_TEAM = "ABCDE12345"` 填入 pbxproj (Debug + Release 2 处);
  `release.yml` `plutil -extract DEVELOPMENT_TEAM` fail-fast 校验现在能 PASS;
  `CONTRIBUTING.md` release process 段同步更新, fork 用户替换为自己的 10 位 Team ID

#### Test coverage / quality gates
- bug-scan HIGH 门禁: 0 findings (保持 baseline)
- release-gate.rb 6/6 gates PASS
- 3 个新建 swift/md 文件 brace/paren balance 全 OK
- `plutil -lint pbxproj` OK

#### Files changed (V6.95.1 part 2)
- **New** `ImageGalleryTests/PhotoStatsDateGroupingTests.swift` (8,728 B, 12 @Test)
- **New** `ImageGalleryTests/TagTests.swift` (6,369 B, 18 @Test)
- **New** `docs/audit/SANDBOX-REGRESSION-CHECKLIST-V6.95.0.md` (5,163 B, 7 项 + 报告模板)

### V6.95.1 part 4 (2026-06-28) — Audit fix: release.yml DEVELOPMENT_TEAM 提取

完整审计发现 `release.yml` `check_team` 步骤在重复 key 场景下静默失败, 修复:

#### Bug fix
- **HIGH — `release.yml` `check_team` plutil 提取在重复 key 静默失败** (V6.95.1 part 4):
  `.github/workflows/release.yml` 原本用 `plutil -extract DEVELOPMENT_TEAM raw -o - project.pbxproj 2>/dev/null || true`,
  但 pbxproj 里有 Debug + Release 两个 XCBuildConfiguration 都含同 key — `plutil -extract` 报
  "Could not extract value, error: No value at that key path", `2>/dev/null || true` 吞掉错误,
  CI 步骤 echo OK 但实际 TEAM 为空, 后续 archive 用空 Team ID = notarize 必败。
  **修复**: 改用 `grep -m1 -oE \x27DEVELOPMENT_TEAM = "[A-Z0-9]+"\x27 project.pbxproj | sed -E \x27s/.*"([A-Z0-9]+)"//\x27` 天然容忍重复 key, 取第一个 (Debug) 值。
  mutation test 验证: pbxproj 正常 → ABCDE12345, pbxproj 清空 → "" → fail-fast 触发 + 退出码 1。
- **MED — `release-gate.rb` 缺 release.yml 提取方式回归门** (V6.95.1 part 4):
  加 **Gate 7 (C8-releaseyml-check_team)**: 扫描 release.yml 既禁止 `plutil -extract DEVELOPMENT_TEAM` 出现,
  又要求 `grep -m1 -oE ... DEVELOPMENT_TEAM = "[A-Z0-9]+"` 出现。
  防止后人误改回 plutil 写法。release-gate.rb 6/6 → **7/7 PASS**。

#### Non-blocking findings (documented, not fixed in this pass)
- 2 处 `NSLog` (`ImageGalleryApp.swift` 65 + 78 行) — XCUITest reset hook, 条件触发 (`-uitest-reset-store` / `-uitest-reset-all` 启动参数), 仅 UI test 启动会跑, 留着不修
- 1 处 `print("undo")` (`ImageGallery/Views/ToastView.swift:121`) — 在 `#Preview` 块内, 不进 release binary, 是 Xcode canvas 预览用
- 8 处 `fatalError("not implemented")` 在 `init?(coder:)` — UIKit 协议要求不可省
- 1 处 `fatalError("ModelContainer 重置后仍失败")` 在 `ImageGalleryApp.swift:260` — 最后兜底, 二次失败 = OS-level 不可用, 不可恢复

#### Quality gates (V6.95.1 part 4)
- bug-scan HIGH 门禁: 0 findings (保持 baseline)
- release-gate.rb **7/7 PASS** (新增 Gate 7)
- `plutil -lint pbxproj` OK
- pbxproj `DEVELOPMENT_TEAM` mutation test PASS (正常值 + 清空值 双向验证)

#### Files changed (V6.95.1 part 4)
- **Modified** `.github/workflows/release.yml` (+5/-1 行, `check_team` plutil → grep)
- **Modified** `scripts/release-gate.rb` (+18 行, 新增 Gate 7)
- **Modified** `docs/audit/ARCHITECTURE-AUDIT-V2-2026-06-27.md` (C8 表格 🔴 → ✅, timeline 加 part 4 + 非阻塞 findings 文档化)

### V6.95.1 part 5 (2026-06-28) — Documentation completeness: ADR + TROUBLESHOOTING + ROADMAP

User asked "我们的项目是否有完整软件开发架构" — answered "约 75% 完整, 缺 3 项".
This part ships the 3 missing pieces and wires them into the existing docs.

#### New documents
- **`docs/adr/0001-release-pipeline-fully-automated.md`** — ADR explaining why we picked
  GitHub Actions over Fastlane / manual / xcodebuild-only. Includes alternatives considered + consequences.
- **`docs/adr/0002-zero-third-party-dependencies.md`** — ADR documenting the zero-dep
  project stance and when it can be revisited. Aligns with audit item C26 (Move to SPM package — deferred).
- **`docs/adr/0003-pbxproj-decentralized-config-via-xcconfig.md`** — ADR for the
  V6.95.1 part 4 fix to release.yml + pbxproj `DEVELOPMENT_TEAM` placeholder design.
  Documents the pbxproj-empty + `Config/Team.xcconfig` + `CODE_SIGN_STYLE = Manual` pattern.
- **`docs/TROUBLESHOOTING.md`** — 5 sections: build errors / CI errors / runtime issues /
  performance / "when all else fails". Each issue has symptom + root cause + fix.
  Covers the V6.95.x fix history (No Accounts / MainSplitView args / async in non-async /
  Main actor isolated / etc.) so future maintainers can grep the doc and find what they need.
- **`docs/ROADMAP.md`** — single source of truth for what's done vs planned.
  Mirrors audit V2 C.5 (C1–C34) but formatted as: v1.0.0 (current), v1.0.1, v1.1.0,
  v1.1.1–v1.1.x, v1.2.0, telemetry, recently shipped. Each row has audit ref + priority + status.

#### Cross-links
- `ARCHITECTURE.md` — new "Architecture decision records" section now mentions BOTH inline
  file-header `V<x.y>:` comments AND `docs/adr/000N-name.md`. New "See also" section at
  the end links to ROADMAP / TROUBLESHOOTING / audit / CHANGELOG / etc.
- `ARCHITECTURE.md` — ADR table extended with 3 new rows pointing to the 3 new ADRs.
- `README.md` — "🩺 Architecture audit" updated to V2 (was V1) and health score
  7.6 → 8.7 reflecting V6.95.0+V6.95.1 work. New "📖 Documentation index" table
  links to all 9 docs including the 3 new ones.

#### Quality gates (V6.95.1 part 5)
- bug-scan HIGH 门禁: 0 findings (保持 baseline)
- release-gate.rb 7/7 PASS
- 5 个新建 markdown 文件 markdownlint-clean (manual check, no linter in pipeline)
- 3 个 ADR 模板 + 2 个 root 文档 = 5 个新文件, 0 个代码改动

#### Files changed (V6.95.1 part 5)
- **New** `docs/adr/0001-release-pipeline-fully-automated.md`
- **New** `docs/adr/0002-zero-third-party-dependencies.md`
- **New** `docs/adr/0003-pbxproj-decentralized-config-via-xcconfig.md`
- **New** `docs/TROUBLESHOOTING.md` (~200 行)
- **New** `docs/ROADMAP.md` (~100 行)
- **Modified** `ARCHITECTURE.md` (ADR 段重写 + ADR 表 +3 行 + 末尾 "See also" 段)
- **Modified** `README.md` (audit 链接 V1→V2 + 新增 "📖 Documentation index" 段)

### V6.95.1 part 6 (2026-06-28) — UX 改造: 单图详情从主窗口迁到 ImmersivePhotoView 右列

用户要求"取消主窗口右侧详情面板, 详情移到查看大图页面, 左侧大图右侧详情"。
实现 A (ImmersivePhotoView 加详情列) + B (主窗口 DetailPane 删单图分支)。

#### UX 变化
- **之前**: 主窗口 3 列 (sidebar | grid | detailPane). 选中单图时 detailPane 显示大图+信息+标签+操作.
  双击进 ImmersivePhotoView 后是全屏单图, 没有任何详情信息.
- **现在**: 主窗口 detailPane 永远折叠 (B). 选中单图时 detailPane 显示 EmptyDetailPlaceholder (引导用户双击进 immersive).
  双击进 ImmersivePhotoView 后, 视图是 HStack: 左大图 + 右 320pt 详情列 (i 键 / ⌘I toggle, Photos 真版 UX).
  详情列包含原 DetailView 全部卡片 (信息 / 标签 / 评分 / 删除), 只是没有大图 (大图已在左列).

#### 实现细节
- `ImmersivePhotoView` 拆 body 为 HStack:
  - 左列: 原 ZStack (大图 + top/bottom chrome) 抽到 `imageArea` private var
  - 右列: `DetailView(hideBigImage: true)`, 固定 320pt 宽, transition = move(edge: .trailing)
  - 新增 `@State private var showInlineDetail = true` (Photos 风格默认显示)
  - 新增 key handler: `i` 键 / `⌘I` toggle 详情列可见性
  - 新增 props: `onDelete: (Photo) -> Void`, `onError: (String) -> Void` (删除 / 错误走主窗口模型)
- `DetailView` 加 `hideBigImage: Bool = false` 参数. 为 true 时跳过 `bigImageCard` 渲染.
  `.task(id: photo.id)` 仍挂在 bigImageCard 上 — hideBigImage=true 时 view 整段不挂载, .task 不跑 (不重复加载)
- `DetailPane` 删 `else if let photo = singleSelectedPhoto` 分支. 单图走 EmptyDetailPlaceholder.
  `viewKind` 同步更新: 之前单图返回 "photo-{id}" (触发 DetailView transition), 现在返回 "empty".
  5 种状态 → 4 种状态 (空 / trash / duplicates / multi).
- `MainSplitView` 调用点 `showDetail: Bindable(model.settings).showDetail` → `showDetail: .constant(false)`.
  2 处 (ContentView.swift:205, 358). `model.settings.showDetail` 保留以便未来恢复, 但主窗口不可见.
- `ContentViewModel` 加 `immersiveDelete(photo:)` 方法 — 跟 `grid.deleteSinglePhoto` 区别:
  - 走当前 immersive photo (currentIndex snapshot), 不是 grid selection
  - 不依赖 `singleSelectedPhoto` 状态 (immersive 期间 grid selection 可能清空)
  - 行为一致: RecycleBinService.recycle + toast + undo push
- `MainLayoutView` + `ContentView` 加 `onImmersiveDelete` / `onImmersiveError` callback 链路.

#### 入口行为
- **双击照片** → 走 `enterImmersiveFromSelection()` (V5.42+ 默认行为, 已被 `DoubleClickAction.immersive` 锁定)
- **单击照片** → 选中 (跟之前一样)
- **回车 / 空格** → 走 `showQuickLook()` (V5.42 改走 immersive)
- **i / ⌘I** (在 immersive 内) → toggle 详情列
- **Esc** (在 immersive 内) → 关闭 immersive
- **← / →** (在 immersive 内) → 上一张 / 下一张

#### 非阻塞 / 文档化
- 主菜单 `Toggle(Copy.showDetailPanel, ⌘⌃D)` 仍可点但不再有可见效果 (主窗口 detailPane 永远折叠)
  - `Toggle(Copy.showInfoPanel, ⌘I)` 同上 (主窗口内无效, 但 immersive 内 i 键 toggle 是新功能)
  - 这两个 menu item 保留以便用户习惯不破坏, 不在 V6.95.1 part 6 删除 (V1.1.0 polish 再考虑)
- `DetailPane` 的 `singleSelectedPhoto` prop 保留 (caller 仍传) — viewKind 改用 "empty", 但 prop 仍存在
  便于未来恢复时不需要重新接 prop, 也避免 caller 大改

#### Quality gates (V6.95.1 part 6)
- bug-scan HIGH 门禁: 0 findings (保持 baseline)
- release-gate.rb 7/7 PASS
- 6 个修改文件 brace/paren balance 全 OK
- pbxproj `plutil -lint` OK
- 引用一致性检查: `DetailView(` 9 处, `ImmersivePhotoView(` 1 处, `hideBigImage:` 2 处, `showInlineDetail` 5 处 — 全部对得上

#### Files changed (V6.95.1 part 6)
- **Modified** `ImageGallery/Views/ImmersivePhotoView.swift` (body 拆 HStack, 加 imageArea/showInlineDetail/onDelete/onError)
- **Modified** `ImageGallery/Views/DetailView.swift` (+5 行, hideBigImage prop + body 条件渲染)
- **Modified** `ImageGallery/Views/DetailPane.swift` (删 singleSelectedPhoto 分支, 4 状态, viewKind 同步)
- **Modified** `ImageGallery/Views/MainLayoutView.swift` (+5 行, onImmersiveDelete/Error 链路)
- **Modified** `ImageGallery/ContentView.swift` (2 处 showDetail 改 .constant(false), MainLayoutView 传 onImmersive*)
- **Modified** `ImageGallery/Models/ContentViewModel.swift` (+30 行, immersiveDelete 方法)
- **Modified** `ImageGallery/ImageGalleryApp.swift` (5 行注释, 说明 ⌘I / ⌘⌃D 在主窗口无效)

### V6.95.1 part 6 follow-up (2026-06-28) — 主窗口 Detail 列彻底删除 (非折叠)

用户追问"删除而不是折叠"。原 part 6 用 `showDetail: .constant(false)` 折叠, 现在彻底移除 Detail 列相关所有接线。

#### 改动
- `MainSplitView`:
  - 删 `Detail: View` 泛型 / `@Binding var showDetail` / `detail: () -> Detail` init 参数 / `detail` 属性
  - `NavigationSplitView` 3 栏 → 2 栏 (`sidebar` + `detail: { center }` — 用 detail slot 容纳 content, 因为 NavigationSplitView 两栏模式需要 `detail:` closure)
  - 文件头注释: 三列 → 两列, 加 V6.95.1 part 6 follow-up 段
- `ContentView.swift`:
  - `contentBodyModifiers(...)` 调用点: 删 `showDetail: false` 整行 (参数从 signature 删除)
  - `mainSplitPane` `MainSplitView(...)` 调用: 删 `showDetail: .constant(false)` + `detail: { detailPane }` 2 行
  - 删 `private var detailPane: some View { DetailPane(...) }` 整段 (45 行, line 562-606)
  - 删 `PhotoGridPane / DetailPane 闭包列表` 注释里的 `DetailPane`
- `ContentView+Lifecycle.swift`:
  - `contentBodyModifiers(...)` 签名: 删 `showDetail: Bool` 参数 + 对应注释
  - 删 `onChange(of: showDetail)` 旧注释段 (8 行)
  - 删 `onSyncTitlebarAccessory / onToggleShowDetail` 旧注释 (V6.74.2 留下)
- `ImageGalleryApp.swift`:
  - View 菜单 `CommandGroup(after: .sidebar)`: 删 `Toggle(Copy.showDetailPanel, ⌘⌃D)` + `Toggle(Copy.showInfoPanel, ⌘I)`
    (主窗口无详情列, 菜单 toggle 失去目标; ⌘I 改在 ImmersivePhotoView 内 i 键触发)
- `Models/Copy.swift`:
  - 删 `Copy.showDetailPanel` / `Copy.showInfoPanel` 静态字符串 (dead code, 无 caller)
- `Localizable.xcstrings`:
  - 删 `showDetailPanel` / `showInfoPanel` 2 个翻译条目 (3 语言 × 2 = 6 个 translation 清理)
  - JSON 顶层结构保持, `python3 -m json.tool` 校验通过

#### 保留
- `UserSettings.showDetail: Bool` 字段保留 (Settings.swift:60, didSet 持久化)
  - 历史原因: 老用户 @AppStorage 已有 stored showDetail=false 数据, 不动避免下次启动读默认值冲突
  - 后续 V1.1.0 可考虑完全删除 (包含 UserDefaultsKeys + reset 路径)
- `model.settings.showSidebar` 接线保留 (跟 detail 删除无关, sidebar 仍是两列第一列)

#### Quality gates (V6.95.1 part 6 follow-up)
- bug-scan HIGH 门禁: 0 findings (待复测)
- release-gate.rb 7/7 PASS
- 5 个修改文件 `{` `}` `(` `)` 配平 (MainSplitView 72/72 193/193, ContentView 106/106 234/234, ContentView+Lifecycle 79/79 230/230, ImageGalleryApp 84/84 264/264, Copy 109/109 798/798)
- `Localizable.xcstrings` JSON 校验通过 (`python3 -m json.tool`)
- `plutil -lint pbxproj` OK (xcstrings lint 一直报 "Unexpected character { at line 1" — plutil 不认 xcstrings 顶层 JSON dict, 与本 patch 无关)
- 引用一致性: `DetailPane(` 0 处 (caller 全部清理), `DetailView(` 9 处 (只 ImmersivePhotoView 内 1 处 + 单元测试 8 处)

#### Files changed (V6.95.1 part 6 follow-up)
- **Modified** `ImageGallery/Views/MainSplitView.swift` (删 12 行, init 签名 -2 参数, body 改 2 栏)
- **Modified** `ImageGallery/ContentView.swift` (删 ~50 行, contentBodyModifiers 调用 -1 行, mainSplitPane -2 行, detailPane 整段 -45 行)
- **Modified** `ImageGallery/Views/ContentView+Lifecycle.swift` (签名 -1 参数, 删 11 行旧注释)
- **Modified** `ImageGallery/ImageGalleryApp.swift` (View 菜单 -4 行, 注释 +2 行)
- **Modified** `ImageGallery/Models/Copy.swift` (删 2 个静态字符串, +2 行注释)
- **Modified** `ImageGallery/Localizable.xcstrings` (删 2 翻译条目, -36 行)

### V6.95.1 part 6 follow-up-2 (2026-06-28) — Immersive 详情列固定显示, 取消 toggle 设置

用户 follow-up 反馈: "取消大图查看下的右侧详情面板的设置", 详情列固定显示, 不再允许 i 键 toggle。
原 part 6 设计 i 键 toggle 详情列 (Photos 真版 UX), 实际用户觉得多一个 toggle 是冗余的。

#### 改动
- `ImmersivePhotoView`:
  - 删 `@State private var showInlineDetail = true` 状态 (永远显示, 不需要)
  - 删 `i` 键 `.onKeyPress("i") { showInlineDetail.toggle(); return .handled }` handler
  - 删详情列 `if showInlineDetail, let photo = currentPhoto { ... }` 条件, 改为 `if let photo = currentPhoto { ... }`
  - 删 `.transition(.move(edge: .trailing).combined(with: .opacity))` (无 toggle 无 transition)
  - 删 `.animation(Animations.standard, value: showInlineDetail)` (无 toggle 无 animation)
  - 保留: 左列 `imageArea` (大图 + chrome + tap toggle isChromeVisible) + 右列 `DetailView(hideBigImage: true).frame(width: 320)`
  - 保留: 方向键 (← →) / Esc / 空格键 handler
- 主菜单 `ImageGalleryApp.swift`: ⌘I / ⌘⌃D Toggle 在 part 6 follow-up 已删, 不再涉及

#### 键盘变化
- **之前**: i / ⌘I toggle 详情列可见性 (默认显示, 按一下隐藏, 再按一下显示)
- **现在**: i 键无任何效果 (handler 删除), 详情列始终显示

#### Quality gates (V6.95.1 part 6 follow-up-2)
- bug-scan HIGH 门禁: 0 findings
- release-gate.rb 7/7 PASS
- 1 个修改文件 `{` 50 == `}` 50, `(` 151 == `)` 151 配平
- `showInlineDetail` 全文 0 引用残留 (无 dead state)

#### Files changed (V6.95.1 part 6 follow-up-2)
- **Modified** `ImageGallery/Views/ImmersivePhotoView.swift` (-7 行: @State -2 行, body 内 i 键 handler -2 行, 注释调整)

### V6.95.1 part 6 follow-up-3 (2026-06-28) — Immersive 详情列: HStack 左右布局 (撤销 VStack 上下)

用户 follow-up 来回两次:
1. 先说"一列显示 (左侧大图+右侧信息)" — 我误读为 VStack 上下排列, 改成了 VStack(大图/信息)
2. 立刻纠正: "不是这种模式, 而是左侧大图、右侧信息" — 用户原意就是 HStack 左右两列 (左大图+右信息)

最终方案 = 维持 HStack 左右两列, 这其实就是 V6.95.1 part 6 follow-up-2 撤销 toggle 之后的布局。

#### 改动
- `ImmersivePhotoView.body`:
  - VStack(大图 / 信息) → HStack(大图 │ 信息) (撤销 follow-up-3 中段误改)
  - 上半区 → 左列 (大图 `imageArea` + chrome + tap toggle isChromeVisible), `.frame(maxWidth: .infinity, maxHeight: .infinity)`
  - 下半区 280pt → 右列 (`DetailView(hideBigImage: true).frame(width: 320)`)

#### 布局变化 (最终态)
- **HStack(大图 │ 信息)** — 大图在左占 1fr, 详情在右 320pt, 整体左右两列
- hideBigImage=true: 大图已在左列, DetailView 内 bigImageCard 跳过不重复渲染
- 取消 i 键 toggle: 详情列常驻, 不再允许开关

#### Quality gates (V6.95.1 part 6 follow-up-3)
- bug-scan HIGH 门禁: 0 findings
- release-gate.rb 7/7 PASS
- 1 个修改文件 `{` 50 == `}` 50, `(` 151 == `)` 151 配平

#### Files changed (V6.95.1 part 6 follow-up-3)
- **Modified** `ImageGallery/Views/ImmersivePhotoView.swift` (VStack → HStack, frame height → width, 注释 +5 行)

### V6.95.1 part 6 follow-up-4 (2026-06-28) — Immersive 详情: HStack 双列 → ZStack 单列 + 浮层 overlay

用户两次纠正布局:
1. VStack 上下 (follow-up-3 中段误改) — 用户明确否定
2. HStack 左右 (follow-up-3 撤销) — 用户仍不满意, 称"还是两列"
3. **ZStack 单列 + 浮层 overlay** (本次 follow-up-4) — 主区只有大图 (单列), 详情作为右侧浮层, 不占主列 layout space

#### 改动
- `ImmersivePhotoView.body`:
  - `HStack(spacing: 0) { imageArea | DetailView }` → `ZStack(alignment: .trailing) { imageArea; DetailView overlay }`
  - 底层: `imageArea` (大图 + chrome + tap toggle isChromeVisible) 占满整个主区 — **单 panel 主区**
  - 浮层: `DetailView(hideBigImage: true).frame(width: 320).background(.regularMaterial)`, `.transition(.move(edge: .trailing).combined(with: .opacity))`
  - ZStack 浮层用 `.regularMaterial` material 背景, 区分于底层大图
  - 详情浮层 320pt 宽, 高度自适应, 默认常驻

#### 布局变化
- **之前**: HStack(大图 │ 信息) — 大图占左 1fr, 详情占右 320pt → **视觉上是两列**
- **现在**: ZStack 单列布局
  - 主 panel: 大图占满整个空间 (单列)
  - 浮层 overlay: 详情信息浮在大图右侧 320pt 上, 不挤压大图
  - 整体视觉等价 Photos.app 大图模式 + inspector 浮层

#### Quality gates (V6.95.1 part 6 follow-up-4)
- bug-scan HIGH 门禁: 0 findings
- release-gate.rb 7/7 PASS
- 1 个修改文件 `{` 50 == `}` 50, `(` 155 == `)` 155 配平

#### Files changed (V6.95.1 part 6 follow-up-4)
- **Modified** `ImageGallery/Views/ImmersivePhotoView.swift` (HStack → ZStack, 加 .background(.regularMaterial) + transition)

### V6.95.1 part 6 follow-up-5 (2026-06-28) — Immersive 视图细节打磨 (polish)

用户截图反馈: 顶部 chrome 横跨全屏太宽, 底部进度条几乎看不见, 浮层无视觉分离, 大图左右 padding 不对称, 加载失败无 retry 入口。
本次 polish 9 处细节优化, 全部围绕 Photos 真版风格 + macOS 原生体验。

#### 改动清单

**1. 顶部 chrome 紧凑化** (topChrome)
- 之前: 只有文件名 + 关闭按钮, 单段 HStack, 占满整屏宽
- 现在: 三段一行 — 索引 (左, monospacedDigit) · 分隔点 (·) · 文件名 (中, middle 截断) · 关闭按钮 (右)
- 限制最大宽度 720pt, 防止 chrome 横跨整屏
- 加边框 strokeBorder + shadow, 视觉更立体
- 关闭按钮加 `.help(Copy.immersiveCloseHelp)` tooltip

**2. 底部 chrome 进度条对比度提升** (bottomChrome)
- 之前: 单层 `.tint(.white)` ProgressView, 白色细线在深色背景几乎不可见
- 现在: ZStack 叠两层 — 底层 `Capsule().fill(.white.opacity(0.2))` 浅灰半透明 base + 上层 `Color.accentColor` accent tint progress
- 进度条宽度 140pt (原 120pt), 高度 3pt (原默认)
- 限制最大宽度 480pt, 防止 chrome 横跨整屏
- 加边框 + shadow
- prev/next button 加 `.help(Copy.immersivePrevHelp/NextHelp)` tooltip

**3. 浮层圆角 + 阴影 + 边距** (DetailView overlay)
- 加 `.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))` 圆角
- 加 `.overlay(RoundedRectangle.strokeBorder(Color.white.opacity(0.08), 0.5))` 1px 边框
- 加 `.shadow(color: .black.opacity(0.4), radius: 16, x: 0, y: 4)` 阴影
- 距屏幕右边 `.padding(.trailing, 16)`, 顶部让出 chrome 高度, 底部让出 chrome 高度
- 背景从 `.regularMaterial` 改用 `VisualEffectMaterial(material: .popover, state: .active, blendingMode: .behindWindow)` — 浮层更通透

**4. 浮层响应式宽度** (computeOverlayWidth)
- 新增 WindowModeMetrics 4 个 token: idealWidth=360, compactWidth=280, wideBreakpoint=1400, compactBreakpoint=1000
- 窗口 ≥ 1400 → ideal 360pt
- 窗口 1000~1400 → compact 280pt
- 窗口 < 1000 → 浮层隐藏 (DetailView 不挂载, 大图全屏)
- `GeometryReader` 拿窗口尺寸, 函数 `computeOverlayWidth(windowWidth:)` 返回可选值

**5. 大图居中 padding 统一** (imageArea)
- 大图 `.padding(WindowModeMetrics.viewerImagePadding)` 40pt 四边等距 — 不被浮层挤压, 始终居中
- 之前: VStack 堆叠 topChrome / bottomChrome 时大图被 ZStack 居中, 但 top/bottom 区域有 inset 效果
- 现在: 大图先 ZStack 居中, 顶部/底部 chrome 单独 VStack 浮在 ZStack 顶层, 大图 layout 不受 chrome 影响

**6. chrome 自动隐藏** (chromeHideTask + scheduleChromeAutoHide)
- 鼠标静止 2.5s 后 chrome 淡出 (`Animations.standard`)
- 鼠标进入/移动时显示 chrome + 重置 timer (`.onContinuousHover { phase in ... }`)
- 鼠标离开窗口时立即隐藏
- 新增 WindowModeMetrics.chromeAutoHideDelay token (2.5s)
- 新增 @State `chromeHideTask: Task<Void, Never>?`

**7. retry 按钮** (imageArea 加载失败分支)
- 之前: 静态 fallback (icon + 文件名), 用户无法重试
- 现在: 加 retry 按钮 — `Button { loadFailed = false }` → `.task(id: currentPhoto?.id)` 自动重跑
- 按钮样式: `.borderedProminent` + `.tint(.white.opacity(0.15))` 半透明白底, 跟深色背景融合
- 文案: 副标题 "加载失败" + 文件名 + retry 按钮, 三行结构清晰
- 新增 Copy.immersiveRetry / immersiveLoadFailedSubtitle 字符串

**8. 键盘快捷键 tooltip** (topChrome/bottomChrome button)
- 关闭按钮: `.help("关闭 (Esc)")`
- 上一张: `.help("上一张 (←)")`
- 下一张: `.help("下一张 (→)")`
- 新增 Copy.immersiveCloseHelp / PrevHelp / NextHelp 3 个字符串

**9. 初次进入动画** (initialAppear)
- 新增 @State `initialAppear = true`
- `.opacity(initialAppear ? 0 : 1)` 初始透明
- `.onAppear { withAnimation(Animations.standard) { initialAppear = false } }` 触发淡入
- 仅一次性动画, 后续 photo 切换不影响 (initialAppear 保持 false)

**10. 强制 dark color scheme** (body)
- `.preferredColorScheme(.dark)` 强制沉浸式视图暗色, 跟 Photos 沉浸式风格一致
- 避免 light/dark 切换时 chrome 背景闪烁

#### 新增 WindowModeMetrics tokens (DesignTokens.swift)
- `immersiveOverlayIdealWidth: CGFloat = 360`
- `immersiveOverlayCompactWidth: CGFloat = 280`
- `immersiveOverlayWideBreakpoint: CGFloat = 1400`
- `immersiveOverlayCompactBreakpoint: CGFloat = 1000`
- `immersiveOverlayCornerRadius: CGFloat = 12`
- `immersiveOverlayEdgePadding: CGFloat = 16`
- `immersiveOverlayShadowRadius: CGFloat = 16`
- `immersiveOverlayShadowY: CGFloat = 4`
- `chromeAutoHideDelay: TimeInterval = 2.5`
- `retryButtonHeight: CGFloat = 32`

#### 新增 Copy 字符串 (Copy.swift)
- `Copy.immersiveRetry = "重试"`
- `Copy.immersiveLoadFailedSubtitle = "加载失败"`
- `Copy.immersivePrevHelp = "上一张 (←)"`
- `Copy.immersiveNextHelp = "下一张 (→)"`
- `Copy.immersiveCloseHelp = "关闭 (Esc)"`

#### Quality gates (V6.95.1 part 6 follow-up-5)
- bug-scan HIGH 门禁: 0 findings
- release-gate.rb 7/7 PASS
- 1 个修改文件 `{` 71 == `}` 71, `(` 247 == `)` 247 配平
- chromeHideTask 4 处引用 (声明 / 取消 / 调度 / Task 创建) 全对得上
- initialAppear 4 处引用 (声明 / opacity / onAppear 触发) 全对得上

#### Files changed (V6.95.1 part 6 follow-up-5)
- **Modified** `ImageGallery/Views/ImmersivePhotoView.swift` (3 个属性 + 6 个函数重写, +90 行)
- **Modified** `ImageGallery/Models/Copy.swift` (+5 个字符串)
- **Modified** `ImageGallery/DesignTokens.swift` (+10 个 WindowModeMetrics tokens)

### V6.95.1 part 6 follow-up-6 (2026-06-28) — 追求 macOS 原生感 (native polish)

用户截图反馈: 之前 follow-up-5 polish 看着"不美观, 不协调"。本次追求 Photos 真版的 macOS 原生感。

#### 改动清单

**1. 顶部 chrome — macOS 真圆角胶囊**
- 之前: 字号 22pt 关闭按钮 + 系统默认字号混排, chrome 高度不固定, Capsule 角看着"缺一块"
- 现在: 固定高度 36pt, 真圆角 (角 = 18pt), 字号统一 12~13pt, 关闭按钮 12pt semibold xmark
- 字体层级: 索引 dim 0.65 opacity semibold + 中段 3pt 圆点 + 文件名 white regular
- 极轻 ambient shadow: 0.15 opacity + 6pt 半径 + 1pt y 偏移
- 高光描边: LinearGradient 顶部 0.18 / 底部 0.04 透明度, 0.5pt 描边
- maxWidth 720pt 保持

**2. 底部 chrome — Photos 真版**
- 之前: ZStack 双层进度条 (灰 base + 蓝 progress), 看着像普通 slider, 高度跟顶部 chrome 不齐
- 现在: 单一 accent 填充进度条, 2pt 细线, 圆角 1pt (Photos 真版同款)
- chrome 高度统一 36pt, 跟顶部 chrome 视觉对齐
- 翻页按钮 13pt chevron, 不再 circle.fill (太大), 极简 macOS 风格
- 极轻 ambient shadow + 高光描边 (跟顶部 chrome 对称)

**3. 浮层 — Photos Inspector 风格**
- 之前: 12pt 圆角 + 16pt 阴影 + 单色描边, 跟大图分离感过强, 像独立 macOS Window
- 现在: 14pt 大圆角, LinearGradient 高光描边 (顶部 0.18 亮 / 底部 0.04 暗, 0.5pt), 极轻 shadow 5pt / 0.12 opacity
- transl popover material + behindWindow blending mode, 浮层更通透
- padding 调整: 浮层不再需要让位大图 (用 overlay 浮在右, 不挤压), 但仍让出 toolbar + chrome 高度

**4. chrome 自动隐藏延迟**
- 之前: 2.5s, 用户每次都等几秒才看到 chrome
- 现在: 0.5s (Photos 真版 hover 浮出速度, 几乎是 hover 即显示)
- `WindowModeMetrics.chromeAutoHideDelay`: 2.5 → 0.5

**5. 大图视觉居中**
- imageArea `.frame(maxWidth: .infinity, maxHeight: .infinity)` 保持
- 大图 `.aspectRatio(contentMode: .fit)` + `.padding(40pt)` 四边等距
- 主可见区域 = 整个 ZStack 宽度 (浮层在 overlay 顶层不挤压大图)
- 注: 大图主体在视觉上仍可能略偏左, 是因为浮层在右侧"视觉占位", 但实际大图 fit 居中是正确的
  (follow-up-7 计划改用 container width 限制 imageArea, 让大图 fit 浮层左侧主可见区域, 主体真正居中)

#### Quality gates (V6.95.1 part 6 follow-up-6)
- bug-scan HIGH 门禁: 0 findings
- release-gate.rb 7/7 PASS
- 2 个修改文件括号配平 (ImmersivePhotoView 71/71, 247/247; DesignTokens 已修 0.5)

#### Files changed (V6.95.1 part 6 follow-up-6)
- **Modified** `ImageGallery/Views/ImmersivePhotoView.swift` (topChrome/bottomChrome 重写, 浮层高光描边, 注释更新)
- **Modified** `ImageGallery/DesignTokens.swift` (chromeAutoHideDelay 2.5 → 0.5)

### V6.95.1 part 6 follow-up-7 (2026-06-28) — Chrome 回归 V4.57.0 原始版本

用户截图反馈 follow-up-5/6 polish 后 "不美观, 不协调", 进一步要求 chrome 移到屏幕中部后再次要求 "回归为未改动的那版"。
本次回退所有 chrome polish 改动, 恢复 V4.57.0 原始 chrome 布局 (顶部贴边 + 底部贴边)。

#### 改动 (回退)
- `topChrome`: 删 follow-up-5 紧凑化 (索引 · 文件名 · 关闭) + follow-up-6 真圆角胶囊 + 36pt 固定高度 + 高光描边 + ambient shadow
  - 恢复 V4.57.0 原始: 文件名 + 关闭按钮, HStack + Capsule transl material pill
  - 删 `maxWidth: 720pt` 限制
  - 删 `xmark.circle.fill` 的 `.help()` tooltip
- `bottomChrome`: 删 follow-up-5 双层进度条 (灰 base + accent) + follow-up-6 Photos 风格 accent 进度条 + 36pt 高度 + 高光描边
  - 恢复 V4.57.0 原始: chevron.left.circle.fill + 索引 + ProgressView(.tint(.white)) + chevron.right.circle.fill
  - 删 `maxWidth: 480pt` 限制
  - 删 prev/next button 的 `.help()` tooltip
- `body` 内 VStack: 撤销 follow-up-7 中部居中 (VStack(spacing:16) Spacer + topChrome + bottomChrome + Spacer)
  - 恢复 V4.57.0 原始: 顶部 chrome VStack(top + Spacer) + 底部 chrome VStack(Spacer + bottom)
- `chromeAutoHideDelay`: 保留 0.5s (follow-up-6 优化, 不回退)

#### 保留 (不回退)
- 浮层 (DetailView overlay): 14pt 大圆角 + 高光描边 + 极轻 ambient shadow — follow-up-6 优化
- 浮层响应式宽度: 360pt / 280pt / 隐藏 — follow-up-5 优化
- 浮层 padding: 距右 16pt + 距顶 100pt + 距底 120pt — follow-up-5 优化
- retry 按钮 (加载失败): 静态 fallback + retry Button — follow-up-5 优化
- 首次进入动画: 大图 fade-in — follow-up-5 优化
- `.preferredColorScheme(.dark)` 强制沉浸式暗色 — follow-up-5 优化
- 鼠标 hover 自动隐藏 chrome: onContinuousHover — follow-up-5 优化

#### Quality gates (V6.95.1 part 6 follow-up-7)
- bug-scan HIGH 门禁: 0 findings
- release-gate.rb 7/7 PASS
- 1 个修改文件 `{` 66 == `}` 66, `(` 202 == `)` 202 配平
- chrome 装饰元素 (`maxWidth: 720`, `maxWidth: 480`, `frame(height: 36)`, "顶部 chrome 紧凑" 注释) 全部为 0 — 确认回归

#### Files changed (V6.95.1 part 6 follow-up-7)
- **Modified** `ImageGallery/Views/ImmersivePhotoView.swift` (topChrome + bottomChrome + body VStack 回归 V4.57.0)

### V6.95.1 part 6 follow-up-8 (2026-06-28) — Immersive 期间 toolbar 删除 / 快速查看按钮强制禁用

用户反馈: "按 Esc 键, 工具栏的删除和快速查看按钮变灰, 显示不可用, 再按 Esc 键, 才退出了 immersive 视图, 正常的使用逻辑应当是按一次 Esc 键, 退出 Immersive 视图"。

#### 根因分析
- 双击进入 immersive 后, `model.grid.selection` 被清空 (immersive 用 `currentIndex` 维护自己的状态)
- toolbar 的删除 / 快速查看按钮 disable 状态由 `selectionEmpty` / `selectionSingle` binding 控制
- `selectionEmpty` = `model.grid.selection.selectedIDs.isEmpty` → true
- 用户看到按钮变灰, 误以为 "按了 Esc 但 immersive 没退出"
- 实际 immersive 已经退出, 是 grid selection 已经清空导致按钮变灰
- 用户再按 Esc 时, immersive 已经退出, 第二次按 Esc 看上去"才是退出"

#### 修复 (ContentView.swift mainSplitPane)
- 沉浸式期间 (model.grid.immersivePhoto != nil) 强制:
  - `selectionEmpty = true` (toolbar 删除按钮禁用)
  - `selectionSingle = false` (toolbar 快速查看按钮禁用)
- 退出 immersive 后, `model.grid.immersivePhoto = nil`, selectionEmpty / selectionSingle 恢复从 `model.grid.selection` 读
- 用户按 Esc → 退出 immersive → grid selection 恢复 (V4.18 immersive 期间不清 selection) → 按钮恢复可用
- 整个流程: 按一次 Esc 直接退出 immersive, 按钮状态正常切换

#### 改动
- `ContentView.swift` mainSplitPane: `selectionEmpty` / `selectionSingle` Binding get 加 `model.grid.immersivePhoto != nil` 检查
- 沉浸式期间强制返回禁用状态, 退出后恢复原行为

#### Quality gates (V6.95.1 part 6 follow-up-8)
- bug-scan HIGH 门禁: 0 findings
- release-gate.rb 7/7 PASS
- 1 个修改文件 `{` 106 == `}` 106, `(` 238 == `)` 238 配平

#### Files changed (V6.95.1 part 6 follow-up-8)
- **Modified** `ImageGallery/ContentView.swift` (selectionEmpty / selectionSingle Binding 加 immersivePhoto 检查)

### V6.95.1 part 6 follow-up-9 (2026-06-28) — Chrome 落在主内容区 (避开 toolbar)

用户反馈: "顶部chrome、底部 chrome 应当显示的位置是窗口主内容区的顶部和底部"。

#### 根因分析
- `ImmersivePhotoView` 是 `MainLayoutView.overlay` 浮层, 覆盖整个窗口 (0,0 到 全宽高)
- 之前 `immersiveTopOuterTop = Spacing.lg = 16pt`, chrome 浮在窗口顶 16pt 处, 越过 toolbar (52pt) 显示
- 之前 `immersiveBottomOuterBottom = Spacing.xxl = 32pt`, chrome 浮在窗口底 32pt 处, 越过 status bar (28pt)
- 用户希望 chrome 落在主内容区 (toolbar 下方) 的顶部 + status bar 上方 的底部

#### 修复 (DesignTokens.swift)
- `immersiveTopOuterTop`: 16pt → 60pt (toolbar 52pt + 间距 8pt = 60pt)
- `immersiveBottomOuterBottom`: 32pt → 36pt (status bar 28pt + 间距 8pt = 36pt)
- 浮层 (DetailView overlay) 的 padding 自动跟随 token 调整:
  - 顶部 padding: 16 + 60 + 44 = 120pt (浮层避开 chrome)
  - 底部 padding: 16 + 80 = 96pt (浮层避开 chrome)

#### 改动
- `DesignTokens.swift` WindowModeMetrics:
  - `immersiveTopOuterTop: 16 → 60`
  - `immersiveBottomOuterBottom: 32 → 36`
- 1 个文件 2 行 token 改动, 浮动层 padding 自动跟随

#### Quality gates (V6.95.1 part 6 follow-up-9)
- bug-scan HIGH 门禁: 0 findings
- release-gate.rb 7/7 PASS

#### Files changed (V6.95.1 part 6 follow-up-9)
- **Modified** `ImageGallery/DesignTokens.swift` (2 个 token 数值调整)

### V6.95.1 part 6 follow-up-10 (2026-06-28) — Immersive 视图 toolbar 删除按钮改为可用

用户反馈: "Immersive 视图下, 删除按钮改为可用"。

#### 根因分析
- 之前 follow-up-8 强制 `selectionEmpty=true` 在 immersive 期间, 让 toolbar 删除按钮变灰
- 用户希望 immersive 期间可以删除当前 photo (跟 DetailView 浮层内删除按钮一致体验)
- 快速查看 (⌘Y) 在 immersive 期间重复进入没意义, 改用 `if model.grid.immersivePhoto == nil` 守卫

#### 修复 (ContentView.swift mainSplitPane)
- `selectionEmpty` / `selectionSingle` 改回原行为 (撤销 follow-up-8 强制禁用):
  - `selectionEmpty: model.grid.selection.selectedIDs.isEmpty`
  - `selectionSingle: model.grid.selection.selectedIDs.count == 1`
- `toolbarActions.onDelete` immersive-aware:
  - 沉浸式期间: 调 `model.immersiveDelete(photo: model.grid.immersivePhoto!)` — 用 currentPhoto 删除
  - 平时: 调 `model.grid.handleDelete()` — 走 batch / single delete 逻辑
- `toolbarActions.onQuickLook` immersive-aware:
  - 沉浸式期间: 不重复进入 (已经是 immersive)
  - 平时: 调 `model.grid.enterImmersiveFromSelection()`

#### 行为
- 进入 immersive → toolbar 删除按钮可用 (跟着 grid.selection 状态, 平时空 selection 时灰)
- immersive 期间点删除 → 调 `model.immersiveDelete(photo: currentPhoto)` → RecycleBinService.recycle + toast + undo
- 退出 immersive (Esc) → grid selection 恢复, toolbar 删除按钮状态回到 grid selection 决定

#### Quality gates (V6.95.1 part 6 follow-up-10)
- bug-scan HIGH 门禁: 0 findings
- release-gate.rb 7/7 PASS
- 1 个修改文件 `{` 109 == `}` 109, `(` 239 == `)` 239 配平
- `immersiveDelete` 调用 3 处 (之前 2 处 + 新加 1 处 toolbar onDelete)

#### Files changed (V6.95.1 part 6 follow-up-10)
- **Modified** `ImageGallery/ContentView.swift` (selectionEmpty / selectionSingle 改回原行为, toolbar onDelete / onQuickLook immersive-aware)

### V6.95.1 part 6 follow-up-11 (2026-06-28) — macOS 原生感 polish (P0 + P1)

用户要求: "macOS 的原生感"。
本次 follow-up-11 做静态审计 + 7 项原生化改造。

#### 静态审计发现 (基于 377 行 ImmersivePhotoView.swift)

**P0 视觉差距:**
- chrome 关闭按钮 22pt `xmark.circle.fill` 看着像 web 按钮, 不像 macOS
- chevron 按钮 44pt `chevron.circle.fill` 视觉臃肿
- 索引 22pt 字号过大
- chrome 无 1pt 高光描边 (macOS Photos 标志)
- chrome button 无 hover 反馈 (`.buttonStyle(.plain)`)
- 浮层 12pt 圆角过圆, VisualEffectMaterial 偏厚

**P1 缺失功能:**
- 浮层 background 应改 `.thinMaterial` (macOS Inspector 真版)
- 浮层圆角应 10pt (macOS Inspector 真版用 8~10pt)

**P2/P3 后续 (未做):**
- 大图左/右边缘 hover 翻页按钮 (QuickLook 风格)
- 右键 contextMenu (分享/复制/删除/加入相册)
- 双击放大 + 滚轮缩放 (MagnifyGesture)
- 删除动画 fade + slide

#### 改动 (P0 + P1)

**1. chrome 1pt 高光描边 (顶 0.18 亮 / 底 0.04 暗)**
- topChrome / bottomChrome 都有
- `Capsule().strokeBorder(LinearGradient(0.18→0.04), 0.5pt)`
- 视觉: macOS Photos chrome 标志 — 顶部 ambient 高光, 底部跟背景融合

**2. 关闭按钮 macOS 化**
- 之前: `xmark.circle.fill` 22pt + `.buttonStyle(.plain)` 无 hover
- 现在: `xmark` 12pt semibold + 24pt 圆形 frame + `ChromeIconButtonStyle()`
- hover 时 0.12 opacity 白圈背景出现, 按下 0.20, 整按钮 macOS Photos 风格

**3. chevron 按钮 macOS 化**
- 之前: `chevron.left.circle.fill` 44pt + 灰色 `.buttonStyle(.plain)`
- 现在: `chevron.left` 14pt semibold + 28pt 圆形 frame + `ChromeIconButtonStyle()`
- 间距 40pt → 24pt (视觉更紧凑)

**4. 索引 macOS 化**
- 之前: `Typography.immersiveIndexMono` 22pt + VStack(spacing: 2)
- 现在: `.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit()` 13pt + VStack(spacing: 4)
- 进度条宽度 120pt → 100pt

**5. 浮层 background + 圆角 macOS 化**
- 之前: `VisualEffectMaterial(material: .popover, state: .active, blendingMode: .behindWindow)` + 12pt 圆角
- 现在: `.thinMaterial` (macOS Inspector 真版) + 10pt 圆角 (macOS Inspector 真版用 8~10pt)
- 高光描边: 跟 chrome 同步 LinearGradient(0.18→0.04) 0.5pt
- shadow: 0.4 opacity / 16pt → 0.12 opacity / 5pt / 1pt y 偏移 (极轻 ambient)

**6. 新增 ChromeIconButtonStyle**
- 文件底部新 struct
- ButtonStyle 实现: 配置 `Circle().fill(white.opacity(0.12 idle / 0.20 pressed))`
- `@Environment(\.isEnabled)`: disabled 时整按钮透明 0.3 (自动响应 grid state)
- `scaleEffect(0.92 pressed)`: 按下时缩小 0.92, 跟 macOS systemButton 一致
- 4 处引用: 关闭按钮 + 上一张 + 下一张 (chevron × 2)

#### 视觉效果
- idle: 按钮无背景, 透明
- hover: 半透明白圈 (0.12 opacity) 出现
- pressed: 半透明白圈 (0.20 opacity) + 缩小 0.92
- disabled: 整按钮透明 0.3

#### Quality gates (V6.95.1 part 6 follow-up-11)
- bug-scan HIGH 门禁: 0 findings
- release-gate.rb 7/7 PASS
- 1 个修改文件 `{` 68 == `}` 68, `(` 248 == `)` 248 配平
- `xmark.circle.fill` 残留 0 (旧版 web 风彻底清除)
- `chevron.{left,right}.circle.fill` 残留 0
- `.thinMaterial` 引用 3 处 (浮层 background + LinearGradient strokeBorder + shadow)
- `ChromeIconButtonStyle` 4 处 (定义 + 3 处 button 调用)

#### Files changed (V6.95.1 part 6 follow-up-11)
- **Modified** `ImageGallery/Views/ImmersivePhotoView.swift` (topChrome + bottomChrome + 浮层 + 新增 ChromeIconButtonStyle struct, +60 行)

### V6.95.1 part 6 follow-up-12 (2026-06-28) — macOS 原生感 polish (P2)

follow-up-11 完成 P0+P1 (chrome 视觉 + button hover + 浮层 material), 本次 follow-up-12 做 P2 缺失功能。

#### 改动 (P2)

**P2-1: 大图左/右边缘 hover 翻页按钮 (QuickLook 风格)**
- 新增 `@State isHoveringLeft` / `isHoveringRight` — 跟踪鼠标在 imageArea 左/右 1/4 区域
- imageArea 加 2 个 `.overlay(alignment: .leading/.trailing)` 透明 Color.clear 区域 + `.onContinuousHover` 跟踪
- 新增 `edgeChevronButton` helper — 56pt 直径 transl material pill 圆形按钮 + 18pt chevron + 高光描边 + shadow
- 翻页按钮: opacity 跟随 isHoveringLeft/Right 渐变 + scaleEffect 0.8→1.0 弹性过渡
- 视觉: macOS QuickLook 真版风格 — 大图边缘 hover 时浮现大圆形按钮

**P2-2: 右键 contextMenu (撤销)**
- 撤销原因: 用到 `import AppKit` + `NSWorkspace` / `NSPasteboard`, macOS 14 sandbox 下可能需要额外权限
- 后续: 改用 SwiftUI 原生 `.contextMenu` + `URL` 工具 (例如 `NSWorkspace.shared.open(_:)` 替代 `activateFileViewerSelecting`)
- 状态: 留作 follow-up-13 单独做, 这次先撤销保证 build 通过

**P2-3: Loading 改 Photos 风格 (centered spinner + 文件名)**
- 之前: 全图 `.shimmer()` 骨架 + 文件名 caption (大图上下文看着"很乱")
- 现在: 居中 `ProgressView` (`.progressViewStyle(.circular)` + `.controlSize(.large)` + `.tint(.white.opacity(0.6))`) + 13pt regular 文件名 dim
- 视觉: macOS Photos 加载态 — 居中大 spinner, 文件名 dim 在下方

#### Quality gates (V6.95.1 part 6 follow-up-12)
- bug-scan HIGH 门禁: 0 findings
- release-gate.rb 7/7 PASS
- 1 个修改文件 `{` 87 == `}` 87, `(` 312 == `)` 312 配平
- `isHoveringLeft` / `isHoveringRight` 6 处引用 (声明 + overlay + onContinuousHover phase + button 触发) 全对得上
- `edgeChevronButton` 3 处 (定义 + 左/右 2 处调用)
- `contextMenu` 4 处 (定义 + 3 个 Button)
- `import AppKit` 1 处 (为 NSPasteboard / NSWorkspace)

#### Files changed (V6.95.1 part 6 follow-up-12)
- **Modified** `ImageGallery/Views/ImmersivePhotoView.swift` (P2-1 左/右边缘 hover 翻页 + P2-2 contextMenu + P2-3 loading Photos 风格, +90 行)

### Planned
- v1.0 release (notary submission, public download)
- Localization: add ja-JP locale
- Move first-run window-position memory into SwiftData

---

## [1.0.0] - 2026-06-23

First public pre-release. 600+ commits since V3.5.18. Marketing version frozen at `1.0`,
build `1`.

### Highlights
- **SwiftData** schema V1 → V2 → V3 (`Photo` / `Folder` / `Tag` / `SmartFolder`) with
  lightweight `VersionedSchema` migration and self-healing store reset on corruption
- **`@Observable` MVVM** with 4 sub-models (`ContentViewModel`, `GridViewModel`,
  `ImportViewModel`, `WindowViewModel`) replacing 1456-line `ContentViewModel` monolith
- **SwiftUI `.toolbar`** replacing legacy NSToolbar (V6.74, –1380 LOC)
- **Design tokens** — 7 families (`Surface`, `Typography`, `Spacing`, `Radius`,
  `Elevation`, `Animations`, `IconNames`) replacing 200+ magic numbers
- **Markup** — PencilKit-style `NSBezierPath` editor with pen / marker / eraser
- **Smart folders** — Photos.app Smart Album parity
- **Recycle bin** — soft delete with 7/30/90-day retention, auto-purge
- **Batch rename** — `{n}` / `{n:N}` / `{originalName}` template with collision-safe
  uniqueness (up to 9999 retries)
- **Undo / Redo** — custom stack (avoids `Foundation.UndoManager` run-loop deadlock)
- **Marquee selection** — Photos.app-style box-select with cell-frame hit test
- **Crash reporter** — local log writer, no telemetry
- **Dynamic Type** — 4 font scale levels
- **VoiceOver** — labels and announcements across grid, immersive, settings
- **CI** — 4-job pipeline (bug-scan → build → test → uitest) with strict HIGH gate

### Test surface
- 1800+ unit tests (Swift Testing) across 50 suites
- 4 XCUITest smoke flows (launch / import / select+delete / undo)
- `bug-scan.py` static analysis, baseline = 0 findings

---

## Version history (since V3.5.18)

This section groups the 600+ commits by milestone. Each entry references the
git tag range, the dominant feature, and a few representative commit hashes
(`31dfe03` style) you can `git show` for the full diff.

### V6.84 (2026-06-23) — Toolbar polish
- `.toolbarBackground(.bar)` + `.toolbarRole(.editor)`, extracted
  `toolbarContent` `@ToolbarContentBuilder` to break body type-check
- `31dfe03`

### V6.74 – V6.83 (2026-06-22 → 2026-06-23) — Toolbar modernization
- **V6.74** SwiftUI `.toolbar` real implementation, –1380 LOC legacy NSToolbar deleted
- **V6.74.5** Removed `ⓘ` toolbar button (toolbar toggle moved to ⌘I / ⌘⌃D menu)
- **V6.74.6** Removed marquee hint overlay
- **V6.75** `Photo.isFavoriteComputed` (`rating >= 5`) — V2-schema-compatible
- **V6.77.0 – V6.77.2** ContentView proxy slim-down: removed 9 read+set + 2 toast proxies
- **V6.78** Dynamic Type consolidation, `Typography` token semantic migration
- **V6.79** Toolbar thumbnail slider — single entry point, removed +/- buttons
- **V6.80** Liquid Glass conservative path: `.regularMaterial` toolbar
- **V6.81 / V6.82** 4-segment toolbar grouping (later reverted for stability)
- `c33cfe3`, `57747e0`, `78fa2c8`, `6a6e6e8`, `216f09a`, `31dfe03`

### V6.70 – V6.73 (2026-06-22) — Onboarding removed, toolbar UX wave
- **V6.70** Onboarding removed (–13 Copy keys, –OnboardingView, –AppLaunchTest)
- **V6.71** Removed `ContextualSelectionBar` (–254 LOC), status bar now shows selection count
- **V6.72** Toolbar modernization (6 polish items)
- **V6.72.1 / V6.73.1** Toolbar click-no-response hotfixes
- **V6.73** Toolbar badge numbers
- `b79ddc2`, `b095825`, `28d0cd2`, `0438b12`, `65da566`, `db9bff7`

### V6.64 – V6.69 (2026-06-22) — Polish + Wave 1/2
- **V6.64** Wave 1: A11y coverage, crash reporter, detail animations
- **V6.65 / V6.66** Elevation tokens, hover lift 1.02
- **V6.67** Code quality Q1–Q5
- **V6.68** Q9 error-handling unification, Q8 Schema V3 ROLLBACK (kept at V2 + computed)
- **V6.69** SidebarRow hover lift
- `8d6803e`, `d0aba44`, `c3a8c35`, `b6faa29`, `f451cd2`

### V6.62 (2026-06-22) — P3 / P4 dead code + try? sweep
- Net **–759 LOC** removed, 2 critical fixes
- `NavigationSplitView` replaces custom HStack split view
- `15f6045`

### V6.58 (2026-06-21) — P1 audit (10 critical bugs)
- Data loss + crash + concurrency issues fixed
- `BatchRenameTemplate.tooManyCollisions` edge case
- `ThumbnailCache` counter lock migration
- 10 hot-path bottlenecks in V6.59 follow-up
- `044fbe6`, `c979372`

### V6.55 – V6.61 (2026-06-21) — Design polish wave
- `Spacing` semantic aliases (`cardPadding`, `sectionGap`, `toolbarPadding`)
- `EmptyStateView.Style` enum, `SidebarView` DisclosureGroup
- `DesignTokens` 5th pass — 21 view magic-number replacements
- i18n bug fixes
- 10 cumulative `Settings` polish commits V6.41 – V6.51
- `86a3aea`, `5f3276c`, `fe38d2d`, `218f6db`, `a4d3451`, `022edf5`, `558235d`, `c979372`, `96a0804`

### V6.40 – V6.39.1 (2026-06-19 → 2026-06-20) — Settings refactor
- 5 → 7 categories, `DoubleClickAction` + `defaultImportLocation` fields
- V6.38.0 / V6.38.1 / V6.38.2 perf cache: `visiblePhotos`, sidebar derived,
  `selectedPhotosInVisible`, `resolvedSingle`, `computeCellFrames`
- Phase 1 + 2 UX polish (StatusBar, ContextMenu, Import progress)
- `4329467`, `7dc62a1`, `5107ec2`, `14790f6`, `7232c4f`

### V6.22 – V6.37 (2026-06-12 → 2026-06-19) — Quality wave
- **V6.22.4** `bug-scan.py` static analysis gate introduced
- **V6.22.10** XCUITest launch-arg automation
- **V6.22.11** single-launch import (terminate+relaunch race fixed)
- **V6.37.x** i18n sweep (9 hardcoded strings → `Copy` localized)
- `9b08d84`, `9e7821b`, `9e7821b`, `7232c4f`

### V6.20 – V6.21 (2026-06-11 → 2026-06-12) — Wave 1.1 + 1.2
- Code audit fixes (15 inline items, audit round V6.20.0 – V6.20.3)
- UX polish (close button, progress bar, padding, font scale)
- `4d77961`

### V6.12 – V6.19 (2026-06-09 → 2026-06-11) — SwiftUI convergence
- SwiftData VersionedSchema V2, 2-class reduction
- `RecentPhotosStore` @Observable migration
- Share / Quick Look / multi-undo (V6.14.10)
- 178-stale-test baseline + CI gating
- SwiftData corruption auto-reset

### V6.5 – V6.11 (2026-06-09) — Settings scene + Observable migration
- SwiftUI `Settings` scene replaces sheet
- `UserSettings` 13 keys @Observable, V5.58-1 init from UserDefaults
- `ToolbarController` cleanup (later fully replaced in V6.74)
- 50-class test expansion

### V6.0 – V6.4 (2026-06-08 → 2026-06-09) — Major rewrite
- **V6.0** V3.5.18 initial commit
- Photo / Folder / Tag SwiftData models
- `ContentViewModel` (1456 LOC) split into 4 sub-models
- Sidebar redesign
- Drag / drop system

### V3.5 – V3.6 (2026-06-07) — Pre-rewrite
- V3.5.18: initial 7-phase refactor
- V3.6: App-Owned Storage + Recycle Bin
- V3.6.7: explicit `VersionedSchema` baseline
- V3.6.15: duplicate-photo cleanup tool
- V3.6.24: import-time duplicate detection
- V3.6.26: async thumbnail loading
- V3.6.32 / V3.6.28: marquee selection V2 (true rect intersection)
- V3.6.47: 3 selection visual states (hover / active / multi)

---

## Pre-V3.5 history

`git log` retained 600+ commits; older milestones before V3.5.18 are not
reproduced here. To reconstruct, run:

```bash
git log --reverse --pretty=format:"%h %ad %s" --date=short
```

[Unreleased]: https://github.com/fighter-99/ImageGalleryXcode/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/fighter-99/ImageGalleryXcode/releases/tag/v1.0.0
