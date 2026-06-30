//
//  ContentView+Lifecycle.swift
//  ImageGallery
//
//  V5.51-3: 从 ContentView.swift 抽出 appLifecycleHooks modifier
//  原位置 ContentView.swift:1744-1775
//  V4.10.0 引入——把 .onAppear + 6 个 .onChange 打包成 1 个 modifier 避免 type-check 超时
//

import SwiftUI
import SwiftData
import os  // V6.95.53 (V-8 P1): Logger.app for AppleScript 通知 log

// V6.95.53.13 (P5+1 hotfix #13): Logger level enum for logAppleScript(...) helper
//   拆出 closure body 內的字符串插值, 修 ContentView+Lifecycle.swift:139:90 'unable to type-check'
//   根因: OSLogMessage interpolation + privacy: .public annotation 在 chained .onReceive closure 內
//     编译器 type-checker 推斷超時, 用 enum dispatch 降到 file-level static func
private enum LoggerLevel {
    case info
    case error
}

// MARK: - V4.10.0: app lifecycle hooks extension
//
// 把 .onAppear + 6 个 .onChange 打包成 1 个语义化 modifier，让 body 链显著缩短。
// 同样的"抽到 extension 避免 type-check 超时"模式参考 applySettingsChrome / syncNSToolbar*。
// V5.59-2: 删 6 个 obsolete 参数 (storedThumbnailSize/storedSortOption/onStoredThumbnailChange/
//   onStoredSortChange/onThumbnailChange/onSortOptionChange)——model.thumbnailSize/model.sortOption
//   已是 computed proxy 绑 settings, 无需手动 AppStorage 镜像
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

    /// V6.95.53.13 (P5+1 hotfix #13): 拆 notificationHandlers 為 appleScriptNotificationHandlers + menuNotificationHandlers
    ///   修 ContentView+Lifecycle.swift:139:90 'unable to type-check' + L203:10 'opaque return no statements' 错
    ///   根因: hotfix #12 拆完後 notificationHandlers 內 14 .onReceive + 1 .onChange = 15 chained modifier
    ///     加上每個 closure 內的 Logger.app.info/Logger.app.error 字符串插值 + privacy: .public annotation,
    ///     编译器 type-checker 推斷整個鏈時仍超時 (Xcode 16 對 OSLogMessage interpolation 推斷特別慢)
    ///   修: AppleScript 5 個 .onReceive 拆 appleScriptNotificationHandlers; menu 9 個 + 1 個 .onChange 拆 menuNotificationHandlers
    ///   額外: AppleScript closure 內的 Logger.app.info/error 字符串插值 拆到私有 logAppleScript(...) static func
    ///   頂層 contentBodyModifiers body: 5 helper call + .task + 4 .onChange = 7 chained modifier (L203 修復)
    ///   行為 0 改: notification 行為完全一致
    @MainActor
    @ViewBuilder
    func appleScriptNotificationHandlers(model: ContentViewModel) -> some View {
        self
            // V6.95.53.15 (hotfix #15): @ViewBuilder + Group { } 嵌套降 type-check 推斷複雜度
            //   修 ContentView+Lifecycle.swift:231:10 "opaque return no statements" 错
            //   根因: hotfix #13 拆出後 2 個 helper 都是 opaque `some View`, 從 contentBodyModifiers 調用
            //     它們時 type-checker 推斷不出 chained 結果的具體類型
            //   修: @ViewBuilder + 5 個 .onReceive 拆到 Group { } 內 (跟 hotfix #10 toolbarContent 13 items 同模式)
            //   行為 0 改: 純 type-check 推斷優化
            Group {
                // V6.95.53 (V-8 P1): AppleScript import 通知 — 桥接 ImportCommand
            //   AppleScript "tell application \"ImageGallery\" to import POSIX file \"/x.jpg\""
            //   跟 .markupRequested / .shareRequested 同 pattern
            //   ImportCommand (AppleScriptCommands.swift) 发通知, 这里接收
            //   调 model.startImport(urls:) 走现有 import 逻辑 (拖拽 / 文件菜单同路径)
            .onReceive(NotificationCenter.default.publisher(for: .appleScriptImportRequested)) { notification in
                if let urls = notification.userInfo?["urls"] as? [URL], !urls.isEmpty {
                    // V6.28.1: 导入业务迁 ImportViewModel — AppleScript import 走 runImportWithDuplicateCheck
                    //   startImport() 是 0 URL 参数版本, 走 importLocationBookmark / NSOpenPanel
                    //   AppleScript 已有 explicit URL list, 跳过 NSOpenPanel 直接调 runImportWithDuplicateCheck
                    //   跟 .onDrop / .onImport (File 菜单 ⌘O) 同样入口
                    model.importVM.runImportWithDuplicateCheck(urls: urls)
                }
            }
            // V6.95.53 (V-8 P2): AppleScript search 通知 — 桥接 SearchCommand
            //   AppleScript "search \"beach\""
            //   直接设 model.grid.searchText (跟 sidebar 搜索框输入同字段, 触发 .onChange 自动 visiblePhotos 过滤)
            .onReceive(NotificationCenter.default.publisher(for: .appleScriptSearchRequested)) { notification in
                if let query = notification.userInfo?["query"] as? String {
                    model.grid.searchText = query
                    Self.logAppleScript(.info, "searchText", query)
                }
            }
            // V6.95.53 (V-8 P2): AppleScript create folder 通知 — 桥接 CreateFolderCommand
            //   AppleScript "create folder \"Vacation 2026\""
            //   走 model.createFolderFromName (跳过 alert 交互, AppleScript 已有 explicit name)
            .onReceive(NotificationCenter.default.publisher(for: .appleScriptCreateFolderRequested)) { notification in
                if let name = notification.userInfo?["name"] as? String {
                    let success = model.createFolderFromName(name)
                    if !success {
                        Self.logAppleScript(.error, "createFolderFromName 失败", name)
                    }
                }
            }
            // V6.95.53 (V-8 P2): AppleScript add tag 通知 — 桥接 AddTagCommand
            //   AppleScript "add tag \"vacation\" to photo 1"
            //   走 model.grid.batchAddTag (跟 V-7 P3 batchSetRating 同 pattern)
            .onReceive(NotificationCenter.default.publisher(for: .appleScriptAddTagRequested)) { notification in
                if let name = notification.userInfo?["name"] as? String {
                    let count = model.grid.batchAddTag(name)
                    Self.logAppleScript(.info, "batchAddTag", "\(name) -> \(count) 张")
                }
            }
            // V6.95.53 (V-8 P1): AppleScript set rating 通知 — 桥接 SetRatingCommand
            //   AppleScript "set rating of photo 1 to 5"
            //   限制: 需要 1 张单选 photo (跟 V-7.5 consumePendingPhotoId 同 selection 真相源)
            //   调 model.grid.batchSetRating() (跟 ⌘0-5 评分快捷键同路径)
                .onReceive(NotificationCenter.default.publisher(for: .appleScriptSetRatingRequested)) { notification in
                    if let rating = notification.userInfo?["rating"] as? Int {
                        model.grid.batchSetRating(rating)
                    }
                }
            }
    }

    /// V6.95.53.13 (P5+1 hotfix #13): menu 通知 — 9 個 .onReceive + 1 個 .onChange(of: filterState)
    ///   跟 appleScriptNotificationHandlers 同時拆, 修 hotfix #12 殘留 type-check 超時
    @MainActor
    @ViewBuilder
    func menuNotificationHandlers(
        model: ContentViewModel,
        filterState: FilterState,
        selection: SelectionState,
        onSelectAll: @escaping () -> Void,
        onSelectionEscape: @escaping () -> Void,
        onToggleSortDirection: @escaping () -> Void
    ) -> some View {
        self
            // V6.95.53.15 (hotfix #15): @ViewBuilder + 2 個 Group { } 嵌套降 type-check 推斷複雜度
            //   跟 appleScriptNotificationHandlers 同時拆, 修 hotfix #13 殘留 L231:10 opaque return 错
            Group {
                // V6.19.5 (P0 #16): File 菜单 ⌘⇧N (新文件夹) + Edit > Speech (开始朗读) 监听
                // V6.20.0 (code audit fix #1): ⌘⇧N 之前调 model.createFolderFromAlert() 是 bug
                //   createFolderFromAlert() 内部 trim 空 name 后早返 (newFolderName 默认 "")
                //   → 用户按 ⌘⇧N 菜单什么都没发生 (silent failure)
                //   修: 跟 ⌘N hidden button / SidebarView "+" 按钮同路径 — 弹 alert dialog
                //   同时清空 model.grid.newFolderName (跟 SidebarView L188 同步, 避免上次 name 残留)
                .onReceive(NotificationCenter.default.publisher(for: .newFolderRequested)) { _ in
                    model.grid.newFolderName = ""
                    model.grid.showingNewFolderAlert = true
                }
            .onReceive(NotificationCenter.default.publisher(for: .speakRequested)) { _ in
                model.grid.speakSelection()
            }
            // V6.39.0: Settings page "清空回收站" button → NotificationCenter → ContentView
            //   跟 .newFolderRequested / .speakRequested 同 pattern (Settings 不持有 model 直接引用)
            .onReceive(NotificationCenter.default.publisher(for: .emptyTrashRequested)) { _ in
                model.grid.emptyTrash()
            }
            // V6.94.1: Markup sheet — 弹 MarkupSheet (NSBezierPath 自绘) — P0 #3 Markup feature
            //   接收 model.grid.showingMarkupSheet, 选中 1 张图时启用, 0/多张图时弹 toast 提示
            // V6.95.0: 传 Binding<Bool> 而非 Bool — markupSheet(model:showingSheet:) 已升级签名
            // (markupSheet 仍 inline 在 contentBodyModifiers 因为需要 bindableGrid)
            // V6.74.0: View 菜单 ⌘Y / ⌘[ / ⌘] 桥接 — 取代 ToolbarController.shared.onXxx nil closure 死路径
            //   V6.62 注释说 "SwiftUI toolbar 替代 AppKit NSToolbar", 但 menu button 仍调 ToolbarController.shared.onQuickLook?()
            //   onQuickLook 永远 nil (configureToolbar 早返没赋值). 修法跟 .newFolderRequested 同 pattern — NotificationCenter.
            .onReceive(NotificationCenter.default.publisher(for: .quickLookRequested)) { _ in
                model.grid.showQuickLook()
            }
            .onReceive(NotificationCenter.default.publisher(for: .navigatePrevRequested)) { _ in
                model.grid.goPrev()
            }
            .onReceive(NotificationCenter.default.publisher(for: .navigateNextRequested)) { _ in
                model.grid.goNext()
            }
            // V6.94.1: Markup (PencilKit 标注) — Edit menu ⌘M 触发 → 弹 MarkupSheet
            //   P0 #3 Markup feature — 跟 .quickLookRequested 同 pattern (NotificationCenter)
            .onReceive(NotificationCenter.default.publisher(for: .markupRequested)) { _ in
                model.grid.showingMarkupSheet = true
            }
            // V6.95.50: Edit menu ⌘A/⌘D 桥接 — 跟 .markupRequested / .speakRequested 同 pattern
            //   Edit menu button post .selectAllRequested / .deselectAllRequested (ImageGalleryApp.swift:371-377)
            //   通知发出方已有, 这里补接收方 — 否则 Edit menu ⌘A 抢了快捷键后无人响应 (P1 bug)
            //   复用 ContentView 已有的 onSelectAll / onSelectionEscape closure
            //     - onSelectAll: model.grid.selection = ...settingAll(in: visiblePhotos) (ContentView.swift:237)
            //     - onSelectionEscape: model.grid.selection = .empty (ContentView.swift:250)
            //   跟 ContentView+GridInput.swift:67 的 .onKeyPress("a") 是双入口:
            //     - Edit menu 路径: ⌘A 走系统 menu 拦截 → 通知 → 这里
            //     - 主窗口焦点路径: ⌘A 走 .onKeyPress → onSelectAll() 直接调
            //   两条路径都收敛到 onSelectAll / onSelectionEscape, 行为一致
            .onReceive(NotificationCenter.default.publisher(for: .selectAllRequested)) { _ in
                onSelectAll()
            }
            .onReceive(NotificationCenter.default.publisher(for: .deselectAllRequested)) { _ in
                onSelectionEscape()
            }
            // V6.96.11 (P1-3 polish): View 菜单 ⇧⌘S "切换排序方向" 桥接 — 跟 .selectAllRequested 同 pattern
            //   ImageGalleryApp.swift L434-440 加 menu Button post .sortToggleRequested
            //   这里 .onReceive 监听 → onToggleSortDirection (ContentView.swift L228 注入的 model.toggleSortDirection())
            //   自定义排序 (.customOrder) toggle 自身 = no-op (toggledDirection == self)
                .onReceive(NotificationCenter.default.publisher(for: .sortToggleRequested)) { _ in
                    onToggleSortDirection()
                }
            }
            // V6.74.2: 删 .onChange(of: filterState.activeCount) → ToolbarController.shared.filterActiveCount = count
            //   ToolbarController 整文件删, SwiftUI .toolbar 红圈 badge 直接读 filterState.activeCount (MainSplitView.swift:133)
            // V5.62-2: 外部 filterState 变化推送 (如 chip × 删除, ActiveFiltersBar 弹 Menu 删)
            //   若 child popover open, coordinator 调对应子 popover.updateState() 同步视觉
            Group {
                .onChange(of: filterState) { _, newState in
                    // V6.74.2: 删 ToolbarController.shared.pushFilterStateToOpenChild(newState) — NSToolbar 不存在
                    //   SwiftUI .toolbar Filter button popover 直接读 filterState binding (MainSplitView.swift:140), 无需 push
                    if !selection.isEmpty {
                        onSelectionEscape()
                    }
                }
            }
    }

    /// V6.95.53.14 (P5+1 hotfix #14): logAppleScript 修 "extra argument privacy in call" 错
    ///   修 ContentView+Lifecycle.swift:208:61 "Extra argument 'privacy' in call" 错
    ///   根因: hotfix #13 把 OSLogMessage interpolation 寫進普通 `String` literal — 標準 Swift `\(name)` 不支援 `privacy:` argument
    ///     `privacy:` 是 `OSLogMessage` interpolation 才有的, 普通 String 內編譯報 "Extra argument" 错
    ///   修: 不用 `let message = ...` 變量, 直接在 `Logger.app.info/error` 內做字符串插值
    ///     `Logger.app.info` 重載接受 `OSLogMessage`, 自動處理 `\(name, privacy: .public)` 語法
    ///   行為 0 改: log 輸出 + privacy 標記完全一致
    private static func logAppleScript(_ level: LoggerLevel, _ tag: String, _ detail: String) {
        switch level {
        case .info: Logger.app.info("V6.95.53: \(tag, privacy: .public) \(detail, privacy: .public)")
        case .error: Logger.app.error("V6.95.53: \(tag, privacy: .public) \(detail, privacy: .public)")
        }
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
        showingNewFolderAlert: Binding<Bool>,
        onImport: @escaping () -> Void,
        onNewFolder: @escaping () -> Void,
        onResetFilters: @escaping () -> Void,
        onCopy: @escaping () -> Void,
        onToggleSortDirection: @escaping () -> Void,
        onToggleSidebar: @escaping () -> Void,
        onSetRating: @escaping (Int) -> Void,
        onDelete: @escaping () -> Void,
        onPrev: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onSelectAll: @escaping () -> Void,
        onZoomIn: @escaping () -> Void,
        onZoomOut: @escaping () -> Void,
        onResetZoom: @escaping () -> Void,
        onExport: @escaping () -> Void,
        onReturn: @escaping () -> Void,
        onSpace: @escaping () -> Void,
        onBatchDelete: @escaping () -> Void,
        onCreateFolder: @escaping () -> Void,
        onEmptyTrash: @escaping () -> Void,
        onConfirmSkipDuplicates: @escaping () -> Void,
        onConfirmImportAllDuplicates: @escaping () -> Void,
        onCancelDuplicateImport: @escaping () -> Void,
        onSelectionEscape: @escaping () -> Void,
        onRestoreSelection: @escaping () -> SidebarSelection?,
        onSerializeSidebarSelection: @escaping (SidebarSelection?) -> String,
        onClearSelectionOnFilterChange: @escaping () -> Void,
        // V6.95.1 (Part 6): 删 onToggleShowDetail / onSyncTitlebarAccessory 注释 — MainSplitView 详情列移除
        //   ⌘I / ⌘⌃D 菜单 Toggle 同步从 ImageGalleryApp 删 (用户视觉入口已统一到 ImmersivePhotoView i 键)
        onPurgeExpiredTrashOnStartup: @escaping () -> Void,
        onCheckStorage: @escaping () -> Void,
        // V6.95.53 (V-7.5 扩展): consume pendingPhotoId — URL scheme handler 完整化
        //   imagegallery://open?photoId=UUID 触发后, ImageGalleryApp 存 UserDefaults,
        //   ContentView onAppear 时消费 (切 selection + 删 key)
        onConsumePendingPhotoId: @escaping () -> Void
        // P3-4: 删 onMigrateFavoriteToRating 参数 — Photo.migrateFavoriteToRating 静态方法已删
    ) -> some View {
        self
            .appLifecycleHooks(
                // P3-9: 删 thumbnailSize + sortOption 传参 — appLifecycleHooks 不再用
                sidebarSelection: sidebarSelection,
                viewModeRaw: settings.viewModeRaw,
                onAppear: {
                    onRestoreSelection()
                    if !hasPurgedExpiredTrash.wrappedValue {
                        hasPurgedExpiredTrash.wrappedValue = true
                        onPurgeExpiredTrashOnStartup()
                    }
                    onCheckStorage()
                    // V6.95.53 (V-7.5 扩展): 消费 URL scheme pending photo ID
                    //   在 onCheckStorage 之后跑 (此时 modelContext + grid.visiblePhotos 已就绪)
                    //   one-shot: model 内删 UserDefaults key, 避免下次启动重复消费
                    onConsumePendingPhotoId()
                    // P3-4: 删 onMigrateFavoriteToRating() 调用 — 启动幂等 no-op
                },
                onSidebarSelectionChange: { new in
                    _ = onSerializeSidebarSelection(new)
                    onClearSelectionOnFilterChange()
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
                canPrev: model.grid.canPrev,
                canNext: model.grid.canNext,
                hasSelection: !selection.isEmpty,
                onDelete: onDelete,
                onPrev: onPrev,
                onNext: onNext,
                onEscape: onSelectionEscape,
                onSelectAll: onSelectAll,
                onZoomIn: onZoomIn,
                onZoomOut: onZoomOut,
                hasSelectedPhoto: model.grid.singleSelectedPhoto != nil,
                onSpace: onSpace,
                onResetZoom: onResetZoom,
                onExport: onExport,
                onReturn: onReturn
            )
            .contentKeyboardShortcuts(
                // V6.95.24 (V-6 P1 T10): 11 闭包 → 1 config struct
                //   7 个真用闭包传值, 1 个 onSetRating 传值, 其余默认空实现
                //   删 3 个死参数 (onUndo/onRedo/onToggleFavorite) — 调用点从未传
                //   onFocusSearch 也不传 (V4.15.0 起 NSSearchField 接管, 无下游响应)
                //   → V6.95.28 (T10 follow-up) 已修: 删 ⌘F hidden button, SwiftUI .searchable 系统接管
                config: KeyboardShortcutsConfig(
                    onImport: onImport,
                    onNewFolder: onNewFolder,
                    onResetFilters: onResetFilters,
                    onCopy: onCopy,
                    onToggleSortDirection: onToggleSortDirection,
                    onToggleSidebar: onToggleSidebar,
                    onSetRating: onSetRating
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
                onConfirmBatchDelete: onBatchDelete,
                showingNewFolder: bindableGrid.showingNewFolderAlert,
                newFolderName: bindableGrid.newFolderName,
                onConfirmNewFolder: onCreateFolder,
                showingEmptyTrash: bindableGrid.showingEmptyTrashConfirm,
                onConfirmEmptyTrash: onEmptyTrash,
                showingDuplicateCheck: Binding(
                    get: { model.importVM.importDuplicateCheck != nil },
                    set: { if !$0 { model.importVM.importDuplicateCheck = nil } }
                ),
                duplicateDialogTitle: duplicateDialogTitle,
                onConfirmSkipDuplicates: onConfirmSkipDuplicates,
                onConfirmImportAllDuplicates: onConfirmImportAllDuplicates,
                onCancelDuplicateImport: onCancelDuplicateImport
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
            // V6.94.1: Markup sheet — 弹 MarkupSheet (NSBezierPath 自绘) — P0 #3 Markup feature
            //   接收 model.grid.showingMarkupSheet, 选中 1 张图时启用, 0/多张图时弹 toast 提示
            // V6.95.0: 传 Binding<Bool> 而非 Bool — markupSheet(model:showingSheet:) 已升级签名
            // V6.95.53.12 (hotfix #12): markupSheet 留在 contentBodyModifiers (需要 bindableGrid),
            //   其他 .onReceive/.onChange 拆到 notificationHandlers helper
            .markupSheet(model: model, showingSheet: bindableGrid.showingMarkupSheet)
            // V6.19.5 (P0 #16): File 菜单 ⌘⇧N (新文件夹) + Edit > Speech (开始朗读) 监听
            // V6.20.0 (code audit fix #1): ⌘⇧N 之前调 model.createFolderFromAlert() 是 bug
            //   createFolderFromAlert() 内部 trim 空 name 后早返 (newFolderName 默认 "")
            //   → 用户按 ⌘⇧N 菜单什么都没发生 (silent failure)
            //   修: 跟 ⌘N hidden button / SidebarView "+" 按钮同路径 — 弹 alert dialog
            //   同时清空 model.grid.newFolderName (跟 SidebarView L188 同步, 避免上次 name 残留)
            // V6.95.53.13 (P5+1 hotfix #13): 拆 notificationHandlers 為 appleScriptNotificationHandlers + menuNotificationHandlers
            //   修 ContentView+Lifecycle.swift:139:90 'unable to type-check' + L203:10 'opaque return no statements' 错
            //   根因: hotfix #12 拆完後 notificationHandlers 內 14 .onReceive + 1 .onChange = 15 chained modifier
            //     加上每個 closure 內的 Logger.app.info/Logger.app.error 字符串插值 + privacy: .public annotation,
            //     编译器 type-checker 推斷整個鏈時仍超時 (Xcode 16 對 OSLogMessage interpolation 推斷特別慢)
            //   修: AppleScript 5 個拆 appleScriptNotificationHandlers; menu 9 個 + 1 個 .onChange 拆 menuNotificationHandlers
            //   額外: AppleScript closure 內的 Logger.app.info/error 字符串插值 拆到私有 logAppleScript(...) static func
            //   行為 0 改: notification 行為完全一致
            appleScriptNotificationHandlers(model: model)
            menuNotificationHandlers(
                model: model,
                filterState: filterState,
                selection: selection,
                onSelectAll: onSelectAll,
                onSelectionEscape: onSelectionEscape,
                onToggleSortDirection: onToggleSortDirection
            )
            .task {
                await Self.onAppearTask(
                    model: model,
                    modelContext: modelContext,
                    allPhotos: allPhotos,
                    folders: folders,
                    allTags: allTags
                )
            }
            .onChange(of: allPhotos) { _, new in model.grid.allPhotos = new }
            .onChange(of: folders) { _, new in model.grid.folders = new }
            .onChange(of: allTags) { _, new in model.grid.allTags = new }
            .onChange(of: smartFolders) { _, new in model.grid.smartFoldersCache = new }
    }
}

// MARK: - P4.2: 批量重命名 sheet
//
// Photos.app 范式: 弹 sheet, 模板实时 preview, Apply 调 ContentViewModel.batchRename
// File 菜单 ⌘⇧R 通过 NotificationCenter 触发 (绕过 menu 不能直接拿 SwiftUI state 的限制,
//   跟 V3.5.D .openSettingsRequested 同模式 — memory: V3.5.D 通知方案)
extension View {
    @MainActor
    func batchRenameSheet(
        model: ContentViewModel,
        selection: SelectionState,
        visiblePhotos: [Photo],
        showingBatchRename: Binding<Bool>
    ) -> some View {
        self
            .sheet(isPresented: showingBatchRename) {
                // 实时从 visiblePhotos 解析选中 (跟上一次 selection.selectedPhotos(in: visiblePhotos) 一致)
                let selectedPhotos = visiblePhotos.filter { selection.selectedIDs.contains($0.id) }
                BatchRenameSheet(
                    photos: selectedPhotos,
                    onApply: { template in
                        // 直接调 model.grid, 跟 batchMove 一样不通过 closure 包装
                        model.grid.batchRename(template: template)
                    }
                )
            }
            // P4.2: File 菜单 ⌘⇧R 通过通知触发 sheet
            //   收到通知 → 设 showingBatchRename = true (跟 V3.5.D .openSettingsRequested 同模式)
            .onReceive(NotificationCenter.default.publisher(for: .showBatchRenameSheet)) { _ in
                guard !selection.isEmpty else { return }
                showingBatchRename.wrappedValue = true
            }
    }
}

// MARK: - V6.19.0 (P0 #1): 分享 sheet (NSSharingServicePicker 多图)
//
// Photos.app 范式: File 菜单 ⌘⇧S → 弹 NSSharingServicePicker (AirDrop / Messages / Mail / Add to Photos)
// 单图分享走 cell context menu ShareLink (V6.19.0 加), 不进此 sheet
// 走 NotificationCenter 触发 (跟 P4.2 batchRenameSheet 同模式)
extension View {
    @MainActor
    func shareSheet(model: ContentViewModel) -> some View {
        self
            // V6.20.0 (code audit fix #7): binding setter 在 sheet dismiss 时清空 model.grid.sharingURLs
            //   之前 setter 是 _ in {} → URLs 永不清理 → 第二次 ⌘⇧E 选不同图仍弹老 URLs
            //   同时 fix: viewDidAppear 不再 fire 第二次 picker bug (sheet 重新 present 时 SwiftUI
            //   重新 make NSViewController, viewDidAppear 自然 fire — 之前 URLs 残留时 sheet 不重新 present)
            // V6.28: sharingURLs 在 model.grid
            .sheet(isPresented: bindable(
                model.grid.sharingURLs != nil,
                onDismiss: { model.grid.sharingURLs = nil }
            )) {
                if let urls = model.grid.sharingURLs, !urls.isEmpty {
                    SharePickerView(urls: urls)
                        .frame(minWidth: 400, minHeight: 300)
                }
            }
            // V6.19.0: File 菜单 ⌘⇧S 通过通知触发 sheet
            //   model.grid.shareSelectedURLs() 拿选中 + 单图 fallback, 无选给 toast 提示
            // V6.20.3 (code audit fix #15): debounce 0.3s — 快速连点 ⌘⇧S 不堆叠 sheet
            //   之前每次 onReceive 立即设 sharingURLs + 弹 sheet — 用户狂点会闪烁 sheet UI
            //   现在 model.grid.shouldThrottleShareRequest() 用 instance Date 状态做 throttle
            .onReceive(NotificationCenter.default.publisher(for: .shareRequested)) { _ in
                guard !model.grid.shouldThrottleShareRequest() else { return }
                let urls = model.grid.shareSelectedURLs()
                guard !urls.isEmpty else { return }
                model.grid.sharingURLs = urls
            }
    }

    // V6.94.1: MarkupSheet — P0 #3 Markup feature
    //   弹 MarkupSheet (NSBezierPath 自绘 + 工具栏), Edit menu ⌘M 触发
    //   选中 1 张图时启用 (P0 #3 标注单图模式), 0/多张图弹 toast 提示
    //   跟 shareSheet 同模式 (extension View, .sheet + bindable)
    @MainActor
    func markupSheet(model: ContentViewModel, showingSheet: Binding<Bool>) -> some View {
        // V6.95.0: 第 2 参从 Bool 改 Binding<Bool> — 之前接 Bool 时在 .sheet(isPresented:) 内部
        //   用 bindable() 重新包, 等于闭包 setter 不能反向通知 model. 改成传 Binding 让 SwiftUI
        //   sheet 状态完全跟 Bindable(model.grid).showingMarkupSheet 双向同步, 避免 dismiss 边角案例
        self.sheet(isPresented: showingSheet) {
            if let resolved = model.grid.resolvedSingle {
                MarkupSheet(photo: resolved.photo)
            } else {
                // 0 张或多张图选 — 弹空视图, dismiss 后回到 grid
                // (理论上 .onReceive 已 check 选中, 这里兜底)
                EmptyView()
            }
        }
    }

    private func bindable(_ isPresent: Bool, onDismiss: @escaping () -> Void = {}) -> Binding<Bool> {
        Binding(
            get: { isPresent },
            set: { newValue in
                if !newValue { onDismiss() }
            }
        )
    }

    /// V6.95.53.11 (P5+1 hotfix #11): 启动 .task 拆 helper 修 SwiftUI type-check timeout
    ///   之前 contentBodyModifiers body 30 个 chained modifier + .task 闭包 25+ statements
    ///   Swift 编译器推断超时, 拆 5 步到独立 helper: modelContext / grid cache / warmup / XCUITest
    ///   行为 0 改: 跟之前 inline 版本完全一致
    ///   跟 V4.10.0 拆 `appLifecycleHooks` 修 body type-check 是同模式
    @MainActor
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

// V6.19.0 (P0 #1): NSSharingServicePicker SwiftUI wrapper
//   NSSharingServicePicker 是 AppKit-only, 用 NSViewControllerRepresentable 包
//   onAppear 自动调 picker.show() 弹系统 share UI
struct SharePickerView: NSViewControllerRepresentable {
    let urls: [URL]

    func makeNSViewController(context: Context) -> NSViewController {
        let controller = SharePickerController(urls: urls)
        return controller
    }

    func updateNSViewController(_ nsViewController: NSViewController, context: Context) {}

    final class SharePickerController: NSViewController {
        let urls: [URL]

        init(urls: [URL]) {
            self.urls = urls
            super.init(nibName: nil, bundle: nil)
        }

        required init?(coder: NSCoder) { fatalError() }

        override func loadView() {
            view = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        }

        override func viewDidAppear() {
            super.viewDidAppear()
            // 弹 NSSharingServicePicker — AirDrop / Messages / Mail / Save / Add to Photos
            //   sheet 容器是 NSView, picker show relativeTo view
            // V6.20.3 (code audit fix #12): picker 升级为 ivar, 保证 ARC 持有直到 user dismiss
            //   之前 picker 是局部 let — closure capture 持有, 但 Apple 文档说 picker 必须 retained
            //   直到 dismissed. ivar 化避免任何边缘 case 下 ARC 早释放
            self.picker = NSSharingServicePicker(items: urls)
            // 0.1s 延迟让 sheet 动画完成再弹 picker (跟系统 Photos 行为一致)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                guard let self = self else { return }
                guard let picker = self.picker else { return }
                picker.show(relativeTo: NSRect(x: 200, y: 150, width: 1, height: 1), of: self.view, preferredEdge: .minY)
                // V6.20.3: picker show 后立即置 nil — show 调用后 NSSharingServicePicker 自己 retain
                //   我们 ivar 不再需要, 释放让 ARC 管生命周期
                self.picker = nil
            }
        }

        private var picker: NSSharingServicePicker?
    }
}

// MARK: - P4.1.1: 智能文件夹创建 sheet
//
// Photos.app "Save as Smart Album" 范式
// 入口: SidebarView Library section "+" 按钮 → onCreateSmartFolder → 设 model.showingNewSmartFolderSheet
// 此处 host sheet — ContentView 是 model @Bindable owner (跟 batchRenameSheet 同模式)
extension View {
    @MainActor
    func smartFolderCreateSheet(
        model: ContentViewModel,
        showingSheet: Binding<Bool>,
        pendingFilter: FilterState
    ) -> some View {
        self
            .sheet(isPresented: showingSheet) {
                SmartFolderCreateSheet(
                    initialFilter: pendingFilter,
                    onSave: { name, iconName, filterState in
                        // 直接调 model, 跟 createFolderFromAlert 范式一致
                        model.createSmartFolder(name: name, iconName: iconName, filterState: filterState)
                    }
                )
            }
    }
}

// MARK: - V6.22.3 (P2 #10): Onboarding sheet extension
//
// V6.70 (Onboarding removal): 删 onboardingSheet extension — 新手引导取消
//   之前 15 行 (含 1 个 bindable getter + OnboardingView 调用)
//   现在直接 0 行, 整 extension 删
//   对应 OnboardingView.swift 已删, hasSeenOnboarding 字段下一步删
//   替代: 用户首启动直接看到 PhotoGridEmptyState + 导入 CTA (V6.21.2)

// MARK: - V3.5.18: 设置面板 chrome helper (从 ContentView+SettingsChrome.swift 合并过来)
//
// V6.05: 合并到 ContentView+Lifecycle.swift——co-located with usage (line ~166 .applySettingsChrome)
//   删独立的 ContentView+SettingsChrome.swift 文件
//   之前 V5.51-2 抽出来是为避免 ContentView.swift body 链 type-check 超时
//   现在 ContentView.swift 已经分段 (ContentView+Lifecycle/ToolbarSync/... 6 个文件)
//   单独文件 27 行冗余, 合并到本文件让相关 chrome helper 集中
//
// V4.13.0: 撤回 onOpenSettings + showSettings 参数——⌘, 现在走 Settings scene
//   独立 Preferences 窗口（macOS 标准），不再需要 ContentView sheet 路径
//   简化后只应用强调色（.tint + .environment(\.appAccent)）
extension View {
    func applySettingsChrome(tintColor: Color) -> some View {
        self
            .tint(tintColor)
            .environment(\.appAccent, tintColor)
    }
}
