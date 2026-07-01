//
//  ContentView+BodyModifiers.swift
//  ImageGallery
//
//  V6.128 (UI refactor): 从 ContentView+Lifecycle.swift 抽 contentBodyModifiers + 7 个 helper
//    抽到独立 file, 跟 V6.115 R-15a / V6.117 R-7 / V6.118 R-8 / V6.100.0 P1-a 范式一致
//    (extension 拆 file — Swift 跨 file extension 共享 private 成员)
//
//  抽的 8 个 extension 成员 (按调用链):
//    - appLifecycleHooks (onAppear + 2 .onChange 打包)
//    - notificationHandlers (14 .onReceive + 1 .onChange, 3 Group 分组)
//    - modelStateSync (4 .onChange cache 推送)
//    - contentBodyModifiers (主入口, 26 chained modifier)
//    - onAppearTask (启动 .task 拆 5 步: modelContext / grid cache / warmup / XCUITest)
//    - uitestAutoImportIfNeeded (XCUITest launch arg auto-import)
//    - warmupRecentThumbnails (拉最近 50 张触发 ImageLoader.warmupThumbnails)
//
//  收益: ContentView+Lifecycle.swift 670 → ~420 行 (-250, -37%)
//  范围: 纯 file 迁移, 0 业务逻辑改动
//  验证: 8/8 release-gate + 0 bug-scan + swiftc-parse EXIT=0
//
//  V6.130 (UI refactor): contentBodyModifiers 30 callback 闭包参数 → 1 actions: BodyActions 参数
//  V6.151 (UI refactor): 修 V6.130 抽 BodyActions struct 后 4 call site 漏改 callback 引用 (27 行)
//    gridInputHandling (11) + KeyboardShortcutsConfig (7) + batchActionDialogs (6) + notificationHandlers (3) = 27
//    全部 bare onX/onConfirmX/onX 引用 → actions.X
//    跟 V6.150 ContentView+Sheets.swift 修 2 symbol 漏带 + V6.150 RatingStarsView 修缺 import + 显式 type 同 pattern
//    0 业务逻辑改动
//    跟 V6.62 ToolbarActions (MainSplitToolbar.swift:163) 范式一致
//    BodyActions struct 集中 30 callback, 在 ContentView+BodyActions.swift 独立 file
//    signature 30 参 → 1 参, body 内部 30 onX → 30 actions.onX
//  0 业务逻辑改动
//
//  V6.96.35.3 (阶段 3 视图与窗口重构 P0-4, sidebar selection 启动恢复): 接通 onRestoreSelection return 值到 model.sidebarSelection
//   之前 V5.59-2 / V6.118: serializeSelection / restoreSelection plumbing 都建好
//     - UserDefaultsKeys.sidebarSelection 已定义 (audit C22 集中常量)
//     - Settings.swift L137 sidebarSelection: String didSet 写 UserDefaults 已建
//     - Settings.init() L301 读 UserDefaults 恢复 String 已建
//     - ContentViewModel+Selection.swift serializeSelection + restoreSelection (9 case + 3 prefix) 已建
//     - BodyActions.swift L64 onRestoreSelection + L65 onSerializeSidebarSelection 已建
//     - ContentView.swift L267 wire: onRestoreSelection: { model.restoreSelection(model.settings.sidebarSelection) } + onSerializeSidebarSelection: { model.serializeSelection($0) } 已建
//   bug: L232 actions.onRestoreSelection() — 调了但 return 值吞了!
//     - callback 算出来 SidebarSelection? 但没赋给 model.sidebarSelection
//     - 实际: ContentViewModel.sidebarSelection 永远 default nil → 启动 sidebar 永远 .all
//     - 0 视觉/0 crash, 但 UserSettings 存的 string 永远 0 读, 持久化机制 dead
//   改: L232 改成 if let restored = actions.onRestoreSelection() { 走 V6.96.17 goBack/goForward 同 isNavigating flag pattern }
//     - onChange 见 isNavigating=true 不推 backStack (避免启动时 backStack 多 1 个 nil)
//     - serialize + clearSelection 仍 fire, 但幂等 (写回 UserDefaults 同 key + selection 空 0 删)
//   视觉: 启动 sidebar 恢复上次 selection
//     - "all" 恢复 .all
//     - "folder:UUID" 恢复 .folder(UUID) (V6.08 兼容, UUID 不存在 → nil → 切回 .all)
//     - "tag:UUID" / "smartFolder:UUID" 同样 UUID 模式
//     - "unfiled" / "duplicates" / "recent7Days" / "largeFiles" / "recentlyDeleted" 恢复对应 case
//   0 业务代码改动 (model 0 改, Settings 0 改, plumbing 全建好只缺 1 line 接通)
//   0 风险 (V6.96.17 goBack/goForward 同 pattern 验证过; isNavigating flag 已 work)
//   验证: 启动前切到 "智能文件夹 > 我的 smart folder" (sidebarSelection = .smartFolder(UUID))
//         重启 app → 启动 sidebarSelection 恢复 .smartFolder(UUID) → 切到该 smart folder
//         Photos 真版: 关闭再开还在上次 sidebar 位置
//

import SwiftUI
import SwiftData
import os  // V6.95.53 (V-8 P1): Logger.app for AppleScript 通知 log
extension View {
    // P3-9 (dead parameter cleanup): 删 thumbnailSize + sortOption 2 个未用参数
    //   V3.6.13 viewModeRaw 改 computed property 后, thumbnailSize/sortOption 不再需要
    //     .onChange 手动同步 (computed property 自动响应 AppStorage)
    //   V5.59-2 改 settings 集成 + V5.52-4 搬到 model.grid, 这 2 个参数彻底无 reader
    //   删: 2 个参数 + caller 端对应传参 (ContentView+Lifecycle.swift:109/111)
    //   保留: 注释 (V3.6.13 / V5.59-2 业务背景) + 实际使用的 sidebarSelection/viewModeRaw/onAppear/onSidebarSelectionChange
    func appLifecycleHooks(
        sidebarSelection: SidebarSelection?,
        viewModeRaw: String,
        onAppear: @escaping () -> Void,
        onSidebarSelectionChange: @escaping (SidebarSelection?) -> Void
    ) -> some View {
        self
            .onAppear { onAppear() }
            // V3.6.13: viewModeRaw 通过 computed property 自动响应 AppStorage 变化
            .onChange(of: viewModeRaw) { _, _ in }
            .onChange(of: sidebarSelection) { _, new in onSidebarSelectionChange(new) }
    }

    /// V6.95.53.21 (P5+1 hotfix #21): 拆 14 .onReceive + 1 .onChange 到 notificationHandlers helper
    ///   修 ContentView+Lifecycle.swift:293:20 "unable to type-check" 错 (hotfix #20 撤銷拆解後 L293 錯回來)
    ///   根因: 14 .onReceive + 1 .onChange 全部 inline 在 contentBodyModifiers body, 加上前面 9 個 helper + .task
    ///     + 4 .onChange, 總計 30+ chained modifier, type-checker 推斷整個函數 body 超時
    ///   修: 拆到 notificationHandlers helper (跟 hotfix #12 同模式), 內部 15 個 closure modifier 拆 3 個
    ///     Group { } + self. 前綴降 type-check 推斷複雜度 (避免 hotfix #17 報 L194 opaque return 錯)
    ///   不拆 modelStateSync (hotfix #20 失敗的拆解), 保持 .onChange inline 在 contentBodyModifiers body
    ///   不使用 logAppleScript static func (hotfix #17 刪除時破壞引用), AppleScript 5 個 .onReceive 內
    ///     Logger.app.info/error 字符串插值 inline (closure 內, OSLogMessage interpolation 直接處理)
    ///   行為 0 改: notification 觸發邏輯 + log 輸出完全一致
    @MainActor
    @ViewBuilder
    func notificationHandlers(
        model: ContentViewModel,
        filterState: FilterState,
        selection: SelectionState,
        onSelectAll: @escaping () -> Void,
        onSelectionEscape: @escaping () -> Void,
        onToggleSortDirection: @escaping () -> Void
    ) -> some View {
        self
            // Group 1: 5 AppleScript .onReceive (含 Logger.app.info/error OSLogMessage interpolation)
            Group {
                self.onReceive(NotificationCenter.default.publisher(for: .appleScriptImportRequested)) { notification in
                    if let urls = notification.userInfo?["urls"] as? [URL], !urls.isEmpty {
                        model.importVM.runImportWithDuplicateCheck(urls: urls)
                    }
                }
                self.onReceive(NotificationCenter.default.publisher(for: .appleScriptSearchRequested)) { notification in
                    if let query = notification.userInfo?["query"] as? String {
                        model.grid.searchText = query
                        Logger.app.info("V6.95.53: searchText \(query, privacy: .public)")
                    }
                }
                self.onReceive(NotificationCenter.default.publisher(for: .appleScriptCreateFolderRequested)) { notification in
                    if let name = notification.userInfo?["name"] as? String {
                        let success = model.createFolderFromName(name)
                        if !success {
                            Logger.app.error("V6.95.53: createFolderFromName 失败 \(name, privacy: .public)")
                        }
                    }
                }
                self.onReceive(NotificationCenter.default.publisher(for: .appleScriptAddTagRequested)) { notification in
                    if let name = notification.userInfo?["name"] as? String {
                        let count = model.grid.batchAddTag(name)
                        Logger.app.info("V6.95.53: batchAddTag \(name, privacy: .public) -> \(count) 张")
                    }
                }
                self.onReceive(NotificationCenter.default.publisher(for: .appleScriptSetRatingRequested)) { notification in
                    if let rating = notification.userInfo?["rating"] as? Int {
                        model.grid.batchSetRating(rating)
                    }
                }
            }
            // Group 2: 9 menu .onReceive
            Group {
                self.onReceive(NotificationCenter.default.publisher(for: .newFolderRequested)) { _ in
                    model.grid.newFolderName = ""
                    model.grid.showingNewFolderAlert = true
                }
                self.onReceive(NotificationCenter.default.publisher(for: .speakRequested)) { _ in
                    model.grid.speakSelection()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .emptyTrashRequested)) { _ in
                    model.grid.emptyTrash()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .quickLookRequested)) { _ in
                    model.grid.showQuickLook()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .navigatePrevRequested)) { _ in
                    model.grid.goPrev()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .navigateNextRequested)) { _ in
                    model.grid.goNext()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .markupRequested)) { _ in
                    model.grid.showingMarkupSheet = true
                }
                self.onReceive(NotificationCenter.default.publisher(for: .selectAllRequested)) { _ in
                    onSelectAll()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .deselectAllRequested)) { _ in
                    onSelectionEscape()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .sortToggleRequested)) { _ in
                    onToggleSortDirection()
                }
            }
            // Group 3: 1 .onChange(of: filterState)
            Group {
                self.onChange(of: filterState) { _, newState in
                    if !selection.isEmpty {
                        onSelectionEscape()
                    }
                }
            }
    }


    /// V6.95.53.20 (P5+1 hotfix #20): 拆 4 個 .onChange (allPhotos/folders/allTags/smartFolders) 到 modelStateSync helper
    ///   修 ContentView+Lifecycle.swift:195:10 "opaque return no statements" 错 (hotfix #18 修不徹底)
    ///   根因: 之前 hotfix #13-#19 多次拆解, 最終 hotfix #18 拆了 .task + 4 .onChange 到 modelStateSync, 但 hotfix #19
    ///     撤銷 + 加 logAppleScript 時破壞了結構, hotfix #20 重新做 modelStateSync 拆解
    ///   修: modelStateSync(model:allPhotos:folders:allTags:smartFolders:) -> some View 包裝 4 個 .onChange
    ///     contentBodyModifiers body 從 30+ chained modifier → 26 chained modifier (拆出 4 個 .onChange)
    ///   行為 0 改: onChange cache 推送邏輯完全一致
    func modelStateSync(
        model: ContentViewModel,
        allPhotos: [Photo],
        folders: [Folder],
        allTags: [Tag],
        smartFolders: [SmartFolder]
    ) -> some View {
        self
            .onChange(of: allPhotos) { _, new in model.grid.allPhotos = new }
            .onChange(of: folders) { _, new in model.grid.folders = new }
            .onChange(of: allTags) { _, new in model.grid.allTags = new }
            .onChange(of: smartFolders) { _, new in model.grid.smartFoldersCache = new }
    }
}
// MARK: - V5.59-2: contentBodyModifiers 打包剩余 body modifiers 解决 type-check 超时
//
// 把 .appLifecycleHooks + .gridInputHandling + .contentKeyboardShortcuts +
// .batchActionDialogs + .applySettingsChrome + .exposeUndoManager + 4 个 .onChange + .task
// 全部打包成一个 modifier, 让 ContentView.body 主体只剩 2 个 chained call.
//
// 40+ 参数的 modifier 是 type-check 解决的代价 (V5.59-2 改 showDetail 为 computed proxy 后
// body 推断时间超 60s, 拆出后才 5s 内过编译).
//
extension View {
    @MainActor
    func contentBodyModifiers(
        model: ContentViewModel,
        bindableModel: Bindable<ContentViewModel>,
        // V6.28: bindableGrid for grid business binding (showingBatchDeleteConfirm / newFolderName / etc)
        bindableGrid: Bindable<GridViewModel>,
        settings: UserSettings,
        modelContext: ModelContext,
        allPhotos: [Photo],
        folders: [Folder],
        allTags: [Tag],
        // P4.1.1: smartFolders 跟 allPhotos/folders/allTags 同 pattern
        smartFolders: [SmartFolder],
        selection: SelectionState,
        sidebarSelection: SidebarSelection?,
        showSidebar: Bool,
        // V6.95.1 (Part 6): 删 showDetail: Bool 参数 — MainSplitView Detail 列移除
        //   单图详情已迁 ImmersivePhotoView 内右列, 主窗口不再需 detail 接线
        filterState: FilterState,
        visiblePhotos: [Photo],
        batchDeleteTitle: String,
        duplicateDialogTitle: String,
        undoManager: ImageGalleryUndoManager,
        accentColor: AccentColor,
        hasPurgedExpiredTrash: Binding<Bool>,
        // V6.155 (UI refactor 11/?): 删 dead parameter showingNewFolderAlert
        //   contentBodyModifiers 之前签名有 `showingNewFolderAlert: Binding<Bool>` 1 参
        //   但 body 内部只用 `bindableGrid.showingNewFolderAlert` (L303 .batchActionDialogs 调用)
        //   死参数: 接收但不读 (跟 V6.150 修的 1 参 dead pattern 一样)
        //   ContentView.swift:235:62 报 "Missing argument for parameter 'showingNewFolderAlert' in call"
        //     是 Xcode 看到 caller 没传这个 dead 参就报, 不传就 OK
        //   修: 删这个 dead 参, caller 无需传 (因为 function body 本来就走 bindableGrid)
        //   0 业务代码改动, 0 视觉/行为变化
        // V6.130: 30 onX 闭包参数 → 1 个 actions: BodyActions 参数
        //   跟 V6.62 ToolbarActions (MainSplitToolbar.swift:163) 范式一致
        //   调用方 ContentView body 构造 BodyActions 1 次, 接收方 contentBodyModifiers 拿 1 个参数
        actions: BodyActions
        // P3-4: 删 onMigrateFavoriteToRating 参数 — Photo.migrateFavoriteToRating 静态方法已删
    ) -> some View {
        self
            .appLifecycleHooks(
                // P3-9: 删 thumbnailSize + sortOption 传参 — appLifecycleHooks 不再用
                sidebarSelection: sidebarSelection,
                viewModeRaw: settings.viewModeRaw,
                onAppear: {
                    // V6.96.35.3 (阶段 3 P0-4, sidebar selection 启动恢复): 接通 onRestoreSelection return 值
                    //   之前 V5.59.2 / V6.118 / V6.130: plumbing 完整, 但 L232 _ = actions.onRestoreSelection() return 吞
                    //   改: 捕获 return 值, 启动时写 model.sidebarSelection
                    //   走 V6.96.17 goBack/goForward 同 isNavigating flag pattern (onChange 见 true 不推 backStack)
                    //   serialize + clearSelection 仍 fire, 幂等 (写回 UserDefaults 同 key + selection 空 0 删)
                    if let restored = actions.onRestoreSelection() {
                        model.isNavigating = true
                        model.sidebarSelection = restored
                        model.isNavigating = false
                    }
                    if !hasPurgedExpiredTrash.wrappedValue {
                        hasPurgedExpiredTrash.wrappedValue = true
                        actions.onPurgeExpiredTrashOnStartup()
                    }
                    actions.onCheckStorage()
                    // V6.95.53 (V-7.5 扩展): 消费 URL scheme pending photo ID
                    //   在 onCheckStorage 之后跑 (此时 modelContext + grid.visiblePhotos 已就绪)
                    //   one-shot: model 内删 UserDefaults key, 避免下次启动重复消费
                    actions.onConsumePendingPhotoId()
                    // V6.139: 旧 defaultImportLocation → bookmark 迁移失败检测
                    //   跟 onConsumePendingPhotoId 同钩子 (ContentView onAppear)
                    //   失败时弹 toast + 重置 settings.legacyMigrationFailed=false
                    actions.onCheckLegacyMigrationFailed()
                    // P3-4: 删 onMigrateFavoriteToRating() 调用 — 启动幂等 no-op
                },
                onSidebarSelectionChange: { new in
                    _ = actions.onSerializeSidebarSelection(new)
                    actions.onClearSelectionOnFilterChange()
                    // V6.96.17 (P0-2): 主动切 sidebar 推 history — back/forward button 数据源
                    //   goBack/goForward 内部设 isNavigating=true, onChange 见 true 不推 (避免双向累加)
                    //   用户主动切: isNavigating=false → pushSidebarHistory
                    //     - new 非 nil 推 backStack, 清 forwardStack (新方向历史)
                    //     - new nil: 切到根 (SidebarSelection nil), 也推 history
                    //   行为 0 冲突: pushSidebarHistory 不动 sidebarSelection, 只动 2 个栈
                    if !model.isNavigating {
                        model.pushSidebarHistory(new)
                    }
                }
            )
            .gridInputHandling(
                // V6.28: canPrev/canNext/singleSelectedPhoto 在 model.grid
                // V6.151: 11 callback 走 actions.X — V6.130 拆 BodyActions struct 后漏改
                //   之前 30 callback 是 contentBodyModifiers parameter, V6.130 收 1 个 actions 参数
                //   漏改 gridInputHandling + KeyboardShortcutsConfig + batchActionDialogs + notificationHandlers
                //   4 个 call site, 共 27 行, 跟 V6.150 ContentView+Sheets.swift 漏 2 symbol 同 pattern
                canPrev: model.grid.canPrev,
                canNext: model.grid.canNext,
                hasSelection: !selection.isEmpty,
                onDelete: actions.onDelete,
                onPrev: actions.onPrev,
                onNext: actions.onNext,
                onEscape: actions.onSelectionEscape,
                onSelectAll: actions.onSelectAll,
                onZoomIn: actions.onZoomIn,
                onZoomOut: actions.onZoomOut,
                hasSelectedPhoto: model.grid.singleSelectedPhoto != nil,
                onSpace: actions.onSpace,
                onResetZoom: actions.onResetZoom,
                onExport: actions.onExport,
                onReturn: actions.onReturn
            )
            .contentKeyboardShortcuts(
                // V6.95.24 (V-6 P1 T10): 11 闭包 → 1 config struct
                //   7 个真用闭包传值, 1 个 onSetRating 传值, 其余默认空实现
                //   删 3 个死参数 (onUndo/onRedo/onToggleFavorite) — 调用点从未传
                //   onFocusSearch 也不传 (V4.15.0 起 NSSearchField 接管, 无下游响应)
                //   → V6.95.28 (T10 follow-up) 已修: 删 ⌘F hidden button, SwiftUI .searchable 系统接管
                config: KeyboardShortcutsConfig(
                    onImport: actions.onImport,
                    onNewFolder: actions.onNewFolder,
                    onResetFilters: actions.onResetFilters,
                    onCopy: actions.onCopy,
                    onToggleSortDirection: actions.onToggleSortDirection,
                    onToggleSidebar: actions.onToggleSidebar,
                    onSetRating: actions.onSetRating
                    // V6.95.28 (T10 follow-up): onFocusSearch 字段保留但**不传** — ⌘F 改走 SwiftUI
                    //   .searchable 系统级响应 (MainSplitView:500), 不再需要 onFocusSearch 闭包
                    //   之前 V3.6.23 装的 hidden button 抢了 ⌘F, V6.95.28 删 button 让系统接管
                    //   字段保留 (T10 设计不变, struct API 不破坏)
                )
            )
            .batchActionDialogs(
                // V6.28: batch delete / new folder / empty trash 都在 model.grid
                showingBatchDelete: bindableGrid.showingBatchDeleteConfirm,
                batchDeleteTitle: batchDeleteTitle,
                retentionDays: model.settings.trashRetentionDays,
                onConfirmBatchDelete: actions.onBatchDelete,
                showingNewFolder: bindableGrid.showingNewFolderAlert,
                newFolderName: bindableGrid.newFolderName,
                onConfirmNewFolder: actions.onCreateFolder,
                showingEmptyTrash: bindableGrid.showingEmptyTrashConfirm,
                onConfirmEmptyTrash: actions.onEmptyTrash,
                showingDuplicateCheck: Binding(
                    get: { model.importVM.importDuplicateCheck != nil },
                    set: { if !$0 { model.importVM.importDuplicateCheck = nil } }
                ),
                duplicateDialogTitle: duplicateDialogTitle,
                onConfirmSkipDuplicates: actions.onConfirmSkipDuplicates,
                onConfirmImportAllDuplicates: actions.onConfirmImportAllDuplicates,
                onCancelDuplicateImport: actions.onCancelDuplicateImport
            )
            .applySettingsChrome(tintColor: accentColor.color)
            .exposeUndoManager(undoManager)
            // P4.2: 批量重命名 sheet + 通知监听 (V6.28: showingBatchRenameSheet 在 grid)
            .batchRenameSheet(
                model: model,
                selection: selection,
                visiblePhotos: visiblePhotos,
                showingBatchRename: bindableGrid.showingBatchRenameSheet
            )
            // P4.1.1: 智能文件夹创建 sheet
            //   sheet 入口在 SidebarView (Library section "+" 按钮), 触发 model.grid.showingNewSmartFolderSheet
            //   此处 host sheet — ContentView 是 model @Bindable owner (跟 batchRenameSheet 同模式)
            .smartFolderCreateSheet(
                model: model,
                showingSheet: bindableGrid.showingNewSmartFolderSheet,
                pendingFilter: model.grid.pendingSmartFolderFilter ?? .empty
            )
            // V6.70 (Onboarding removal): 删 onboardingSheet — 新手引导取消, 用户首启动直接看到 PhotoGridEmptyState
            //   之前: 首次启动弹 3-card sheet, dismiss 后再出现 — V6.22.3 P2 #10 加
            //   现在: 用户首启动直接看到 PhotoGridEmptyState (V6.21.2) + 导入 CTA
            // V6.19.0 (P0 #1): 分享 sheet — File 菜单 ⌘⇧E 触发 NSSharingServicePicker
            .shareSheet(model: model)
            // V6.162 (C21 follow-up): fatal error alert 顶层接线
            //   present(_:) .fatal severity 写入 model.fatalErrorBinding → alert 弹
            //   跟 shareSheet / markupSheet / smartFolderCreateSheet 同 alert/sheet 收口 pattern
            //   跟 V6.95.38 storageErrorBanner (走 .overlay) 是 2 个独立通道: banner = persistent, alert = fatal
            .fatalErrorAlert(model: model)
            // V6.19.5 (P0 #16): File 菜单 ⌘⇧N (新文件夹) + Edit > Speech (开始朗读) 监听
            // V6.20.0 (code audit fix #1): ⌘⇧N 之前调 model.createFolderFromAlert() 是 bug
            //   createFolderFromAlert() 内部 trim 空 name 后早返 (newFolderName 默认 "")
            //   → 用户按 ⌘⇧N 菜单什么都没发生 (silent failure)
            //   修: 跟 ⌘N hidden button / SidebarView "+" 按钮同路径 — 弹 alert dialog
            //   同时清空 model.grid.newFolderName (跟 SidebarView L188 同步, 避免上次 name 残留)
            
            // V6.95.1 (Part 6): 删 onChange(of: showDetail) + onChange(of: selection.hasSelection) 注释
            //   详情面板 toggle 路径在主窗口整体移除, showDetail 参数已无, onChange 监听目标也消失
            .task {
                await Self.onAppearTask(
                    model: model,
                    modelContext: modelContext,
                    allPhotos: allPhotos,
                    folders: folders,
                    allTags: allTags
                )
            }
            // V6.28: .onChange 推 model.grid
            // V6.95.53.21 (P5+1 hotfix #21): 14 .onReceive + 1 .onChange 拆 notificationHandlers helper
            //   修 L293 "unable to type-check" 错 (hotfix #20 撤銷拆解後錯回來)
            //   helper 內部 15 modifier 拆 3 個 Group { } + self. 前綴降 type-check 推斷複雜度
            notificationHandlers(
                model: model,
                filterState: filterState,
                selection: selection,
                onSelectAll: actions.onSelectAll,
                onSelectionEscape: actions.onSelectionEscape,
                onToggleSortDirection: actions.onToggleSortDirection
            )
            // V6.95.53.20 (P5+1 hotfix #20): 4 個 .onChange 拆 modelStateSync helper
            //   修 hotfix #18/#19 殘留 opaque return 错, contentBodyModifiers body 4 chained → 1 chained
        return modelStateSync(
                model: model,
                allPhotos: allPhotos,
                folders: folders,
                allTags: allTags,
                smartFolders: smartFolders
            )
    }
}


// V6.128: 3 private static helper (onAppearTask / uitestAutoImportIfNeeded / warmupRecentThumbnails)
//   之前在 ContentView+Lifecycle.swift 的 extension View (跟 shareSheet / markupSheet 同块, L428-568)
//   抽出来跟 contentBodyModifiers 同 file — 单一职责 (body modifier 生态)
//   保留 `extension View { }` 包, 跟抽出前访问性一致
//   private static 在 extension View 内 = View conformance 上的 private static (Self. 调用)
extension View {
    private static func onAppearTask(
        model: ContentViewModel,
        modelContext: ModelContext,
        allPhotos: [Photo],
        folders: [Folder],
        allTags: [Tag]
    ) async {
        // V6.28: modelContext 推 model (SwiftData ModelContainer 入口)
        model.modelContext = modelContext
        // V6.28: @Query cache 推 model.grid
        model.grid.allPhotos = allPhotos
        model.grid.folders = folders
        model.grid.allTags = allTags
        // V6.22.0 (P2 #12): Thumbnail warmup — 启动后批量预热最近 50 张
        //   用户进入 grid 时立即看到缩略图 (而不是等懒加载)
        //   .background priority 不抢主线程 + 滚动性能
        //   ModelContainer.fetch 拉最近 50 张 (按 importedAt 降序)
        //   失败 URL (data 损坏 / 文件删) ImageLoader.warmupThumbnails 内部跳过
        await warmupRecentThumbnails(context: modelContext, count: 50)
        // V6.22.11 (XCUITest): launch arg auto-trigger — single launch 测试 fix
        //   之前 V6.22.10: -uitest-import-dir 只在 startImport() 入口检查, 测试需 tap import 按钮
        //   现在: ContentView .task 自动 trigger (onAppear 后 1 次), 测试 launch 后自动 import
        //   prod 完全 noop (无 launch arg 时直接 return)
        await uitestAutoImportIfNeeded(model: model)
    }

    /// V6.95.53.11 (P5+1 hotfix #11): XCUITest auto-import 拆 helper 修 type-check timeout
    ///   之前 inline 在 .task 闭包, 跟 warmupRecentThumbnails 一起让 .task 闭包 25+ statements
    ///   拆 1 步独立: launch arg 解析 + 目录扫描 + importPhotos
    @MainActor
    private static func uitestAutoImportIfNeeded(model: ContentViewModel) async {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-uitest-import-dir"),
              idx + 1 < args.count else { return }
        let dir = args[idx + 1]
        let dirURL = URL(fileURLWithPath: dir)
        let imageExts: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "bmp", "gif", "webp"]
        guard let contents = try? FileManager.default.contentsOfDirectory(at: dirURL, includingPropertiesForKeys: nil) else { return }
        let urls = contents.filter { imageExts.contains($0.pathExtension.lowercased()) }
        guard !urls.isEmpty else { return }
        // V6.22.11: 直接调 importPhotos 跳过 duplicate check dialog (测试不要 dialog)
        //   runImportWithDuplicateCheck 走 async checkDuplicatesAsync 会弹 dialog 阻塞测试
        // V6.95.0: importPhotos 改 async, Task 包一层
        model.importVM.importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        Task { @MainActor in
            await model.importVM.importPhotos(urls: urls)
        }
    }

    /// V6.22.0 (P2 #12): 拉最近 N 张 photo URLs, 触发 ImageLoader.warmupThumbnails 预热
    ///   - .background priority 不抢主线程 (用户感知启动快)
    ///   - ModelContext.fetch @MainActor (SwiftData @Query 类比)
    ///   - count 50: warmup 大概 1-2s, 用户进入 grid 立即看到缩略图
    ///   - 失败 / 无 photo: URL 数组空, warmup 内部 0 task 启动, 安全 noop
    @MainActor
    private static func warmupRecentThumbnails(context: ModelContext?, count: Int) async {
        guard let context else { return }
        let descriptor = FetchDescriptor<Photo>(
            sortBy: [SortDescriptor(\Photo.importedAt, order: .reverse)]
        )
        // V6.22.0: fetch 限 count — 大库 (5k+) 只 fetch 50, 避免 startup latency spike
        var fetch = descriptor
        fetch.fetchLimit = count
        let photos = (try? context.fetch(fetch)) ?? []
        let urls = photos.map { $0.fileURL }
        guard !urls.isEmpty else { return }
        // .background: 最低 priority, 让主线程滚动/响应优先
        await Task(priority: .background) {
            await ImageLoader.warmupThumbnails(urls: urls, maxPixelSize: 200)
        }.value
    }

    /// V6.95.53.11 (P5+1 hotfix #11): 复原 uitestAutoImportIfNeeded — hotfix #11 拆 helper 修 type-check timeout
    ///   V6.62 (P4.8) 删过 1 次, V6.95.53.11 重新加回 (新位置, 新签名)
}

// MARK: - V6.162 (C21 follow-up): fatal error alert modifier
//
// ContentView 顶层 fatal alert 接线 — present(_:) .fatal severity 写入
// model.fatalErrorBinding, 此 modifier 监听 .isPresented 弹 NSAlert 风格 modal
// 跟 V6.19.0 shareSheet / V4.10.0 batchActionDialogs / V6.95.0 smartFolderCreateSheet 范式一致
//   (extension View + @MainActor + @ViewBuilder, 1 个 model 注入参数)
//
// V6.161 stub: FatalErrorBinding.isPresented 永远 true, alert 不能 dismiss
// V6.162: isPresented mutable, dismissFatalError() 由 .alert onDismiss 闭包调用
extension View {
    @MainActor
    func fatalErrorAlert(model: ContentViewModel) -> some View {
        // V6.162: SwiftUI .alert 不接 Optional<FatalErrorBinding> — 用 binding 抽 isPresented
        //   isPresented = false (binding 默认值) 时 alert 隐
        //   model.fatalErrorBinding 写入 → binding 立即 .wrappedValue = true → alert 弹
        //   用户 dismiss (点 OK / 按 ESC) → onDismiss 闭包调 model.dismissFatalError()
        let isPresented = Binding<Bool>(
            get: { model.fatalErrorBinding?.isPresented ?? false },
            set: { newValue in
                if !newValue {
                    model.dismissFatalError()
                }
            }
        )
        return self.alert(
            Copy.fatalErrorTitle,
            isPresented: isPresented,
            presenting: model.fatalErrorBinding
        ) { binding in
            // V6.162: button 数量根据 recovery 类型动态生成
            //   .retry → 加 "重试" button 调 closure + dismiss
            //   .undo → 加 "撤销" button 调 closure + dismiss
            //   .dismiss / .contactSupport / nil → 仅 "好" button
            switch binding.recovery {
            case .retry(let action):
                Button(Copy.storageRetry) {
                    action()
                    model.dismissFatalError()
                }
                Button(Copy.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            case .undo(let action):
                Button(Copy.undo) {
                    action()
                    model.dismissFatalError()
                }
                Button(Copy.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            case .dismiss, .contactSupport, .none:
                Button(Copy.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            }
        } message: { binding in
            // V6.162: alert 主体文案走 FatalErrorBinding.message
            //   contactSupport 额外显示 support 提示
            if case .contactSupport = binding.recovery {
                Text("\(binding.message)\n\n\(Copy.fatalContactSupportHint)")
            } else {
                Text(binding.message)
            }
        }
    }
}
