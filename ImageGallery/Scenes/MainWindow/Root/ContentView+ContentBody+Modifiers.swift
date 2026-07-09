//
//  ContentView+ContentBody+Modifiers.swift
//  ImageGallery
//
//  V6.143.1: 抽 contentBodyModifiers 主入口 (V5.59-2 起点, V6.130 BodyActions 收口 30 callback)
//    之前在 ContentView+ContentBody.swift (跟 3 启动 helper 同 file, V6.123.2 合 1 file)
//    抽出理由: 单 file 单一职责 (body modifier 主入口 215 行 vs 启动 helper 80 行)
//    跟 V6.135 拆 +Body / +Layout / +MainSplitPane / +GridPane 同范式 — 跨 file extension, 0 access 调整
//    0 业务改动 — contentBodyModifiers 跨 file 可见
//
//  关联字段 (主 file + extension):
//    - ContentViewModel / GridViewModel (Models/ViewModel)
//    - Bindable<ContentViewModel> / Bindable<GridViewModel> (SwiftUI 5.10+)
//    - BodyActions struct (ContentView+BodyActions.swift)
//

import SwiftUI
import SwiftData
import os  // V6.426: Logger.app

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
        photoDetailCommands: Binding<PhotoDetailCommandTokens>,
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
        onFocusSearch: @escaping @MainActor () -> Void,
        // V6.155 (UI refactor 11/?): 删 dead parameter showingNewFolderAlert
        //   contentBodyModifiers 之前签名有 `showingNewFolderAlert: Binding<Bool>` 1 参
        //   但 body 内部只用 `bindableGrid.showingNewFolderAlert` (L303 .batchActionDialogs 调用)
        //   死参数: 接收但不读 (跟 V6.150 修的 1 参 dead pattern 一样)
        //   ContentView.swift:235:62 报 "Missing argument for parameter 'showingNewFolderAlert' in call"
        //     是 Xcode 看到 caller 没传这个 dead 参就报, 不传就 OK
        //   修: 删这个 dead 参, caller 无需传 (因为 function body 本来就走 bindableGrid)
        //   0 业务代码改动, 0 视觉/行为变化
        // V6.130: 30 onX 闭包参数 → 1 个 actions: BodyActions 参数
        //   跟 V6.62 ToolbarActions (Toolbar/ToolbarAction.swift) 范式一致
        //   调用方 ContentView body 构造 BodyActions 1 次, 接收方 contentBodyModifiers 拿 1 个参数
        actions: BodyActions
        // P3-4: 删 onMigrateFavoriteToRating 参数 — Photo.migrateFavoriteToRating 静态方法已删
    ) -> some View {
        return self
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
                // V6.458.6 (P3 fix, 2026-07-06): 上一行也描述已删字段, 历史注释保留
                //   → V6.95.28 (T10 follow-up) 已修: 删 ⌘F hidden button, SwiftUI .searchable 系统接管
                config: KeyboardShortcutsConfig(
                    onImport: actions.onImport,
                    onNewFolder: actions.onNewFolder,
                    onResetFilters: actions.onResetFilters,
                    onCopy: actions.onCopy,
                    onToggleSortDirection: actions.onToggleSortDirection,
                    onToggleSidebar: actions.onToggleSidebar,
                    onSetRating: actions.onSetRating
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
            .exposeMainWindowActions(MainWindowFocusedActions(
                importPhotos: actions.onImport,
                exportPhotos: actions.onExport,
                focusSearch: onFocusSearch,
                newFolder: actions.onNewFolder,
                batchRename: {
                    guard !selection.isEmpty else { return }
                    model.grid.showingBatchRenameSheet = true
                },
                share: {
                    guard !model.grid.shouldThrottleShareRequest() else { return }
                    let urls = model.grid.shareSelectedURLs()
                    guard !urls.isEmpty else { return }
                    model.grid.sharingURLs = urls
                },
                emptyTrash: actions.onEmptyTrash,
                deletePhotos: actions.onDelete,
                selectAll: actions.onSelectAll,
                deselectAll: actions.onSelectionEscape,
                speakSelection: { model.grid.speakSelection() },
                markup: { model.grid.showingMarkupSheet = true },
                previousPhoto: { model.grid.goPrev() },
                nextPhoto: { model.grid.goNext() },
                toggleInspector: { photoDetailCommands.wrappedValue.toggleInspector += 1 },
                rotateLeft: { model.grid.rotateSelected(clockwise: false) },
                rotateRight: { model.grid.rotateSelected(clockwise: true) },
                revealInFinder: {
                    if let photo = model.grid.immersivePhoto {
                        NSWorkspace.shared.activateFileViewerSelecting([photo.fileURL])
                        return
                    }
                    let urls = model.grid.selection.selectedPhotos(in: model.grid.visiblePhotos).map { $0.fileURL }
                    if !urls.isEmpty {
                        NSWorkspace.shared.activateFileViewerSelecting(urls)
                    }
                },
                favoritePhotos: {
                    if model.grid.immersivePhotoID != nil {
                        photoDetailCommands.wrappedValue.favorite += 1
                        return
                    }
                    let photos = model.grid.selection.selectedPhotos(in: model.grid.visiblePhotos)
                    let allFavorited = !photos.isEmpty && photos.allSatisfy { $0.isFavoriteComputed }
                    model.grid.batchSetRating(allFavorited ? 0 : 5)
                },
                addToAlbum: { folderID in
                    let targetFolder = folderID.flatMap { id in folders.first(where: { $0.id == id }) }
                    if let photo = model.grid.immersivePhoto {
                        photo.folder = targetFolder
                        modelContext.saveWithLog { error in
                            NotificationCenter.default.post(
                                name: .photoFolderMoveFailed,
                                object: PhotoFolderMoveError(
                                    operation: targetFolder == nil ? .remove : .assign,
                                    folderName: targetFolder?.name,
                                    underlying: error
                                )
                            )
                        }
                        return
                    }
                    model.grid.batchMove(to: targetFolder)
                },
                zoomIn: {
                    if model.grid.immersivePhotoID != nil {
                        photoDetailCommands.wrappedValue.zoomIn += 1
                    } else {
                        actions.onZoomIn()
                    }
                },
                zoomOut: {
                    if model.grid.immersivePhotoID != nil {
                        photoDetailCommands.wrappedValue.zoomOut += 1
                    } else {
                        actions.onZoomOut()
                    }
                },
                resetZoom: {
                    if model.grid.immersivePhotoID != nil {
                        photoDetailCommands.wrappedValue.resetZoom += 1
                    } else {
                        actions.onResetZoom()
                    }
                },
                actualSize: {
                    if model.grid.immersivePhotoID != nil {
                        photoDetailCommands.wrappedValue.actualSize += 1
                    }
                },
                toggleSortDirection: actions.onToggleSortDirection,
                clearRating: { model.grid.batchSetRating(0) },
                canBatchRename: !model.grid.selectedPhotosInVisible.isEmpty,
                canExport: !model.grid.selectedPhotosInVisible.isEmpty,
                canShare: !model.grid.selectedPhotosInVisible.isEmpty || model.grid.singleSelectedPhoto != nil,
                canEmptyTrash: model.grid.trashedCount > 0,
                canDelete: selection.hasSelection || model.grid.immersivePhotoID != nil,
                canSelectAll: !visiblePhotos.isEmpty && selection.selectedIDs.count < visiblePhotos.count,
                canDeselectAll: selection.hasSelection,
                canSpeakSelection: !model.grid.selectedPhotosInVisible.isEmpty,
                canMarkup: model.grid.resolvedSingle != nil,
                canPreviousPhoto: model.grid.canPrev,
                canNextPhoto: model.grid.canNext,
                canToggleInspector: model.grid.immersivePhotoID != nil,
                canRotate: !model.grid.selectedPhotosInVisible.isEmpty,
                canRevealInFinder: !model.grid.selectedPhotosInVisible.isEmpty || model.grid.immersivePhotoID != nil,
                canFavorite: !model.grid.selectedPhotosInVisible.isEmpty || model.grid.immersivePhotoID != nil,
                canAddToAlbum: !model.grid.selectedPhotosInVisible.isEmpty || model.grid.immersivePhotoID != nil,
                canZoom: !visiblePhotos.isEmpty || model.grid.immersivePhotoID != nil,
                canActualSize: model.grid.immersivePhotoID != nil,
                canClearRating: !model.grid.selectedPhotosInVisible.isEmpty,
                albumMenuItems: folders.map {
                    MainWindowAlbumCommandItem(id: $0.id, name: $0.name, iconName: $0.icon)
                }
            ))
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
            // V6.423 (bug fix, 2026-07-05): @Query cache 同步推 model.grid, 不再依赖 .task 异步
            //   根因: V6.287 用户 log + 注释明确写 ".task 在 ContentView 首次 attach (NSOpenPanel.runModal 后) 不触发"
            //     后果: model.grid.allPhotos 永远是默认值 [] (跨 launch session 持久, @ObservationIgnored)
            //           PhotoGridView.onAppear → recomputePhotos() 用 [] 算 → photos = [] → 显示"还没有图片"空状态
            //           重启前 import 的 photo 实际存在 (SwiftData @Model 持久化 OK), 但 grid view 拿不到
            //   修法: 把 model.grid.allPhotos/folders/allTags 推送从 .task (async) 改成 .onAppear (sync)
            //         .task 仍保留做耗时操作 (warmupRecentThumbnails / uitestAutoImportIfNeeded)
            //         .onAppear 是同步回调, SwiftUI 100% 触发, 即使后续 view 被重建也再触发
            //   行为 0 改 (只挪执行时机): warmup 还在 .task 异步跑, sync 推送更早完成
            .onAppear {
                model.grid.allPhotos = allPhotos
                model.grid.folders = folders
                model.grid.allTags = allTags
                // V6.452 (bug fix, 2026-07-06): onAppear 末尾 post .gridModelDidChange
                //   根因: 重启 app 时, SwiftData 持久 store 同步 fetch, @Query 在 body 第一次求值时已是终态 3033
                //         → ContentView.modelStateSync.onChange(of: allPhotos) 不触发 (因为没 '变化')
                //         → .gridModelDidChange notification 没人发
                //         → PhotoGridView.onReceive(.gridModelDidChange) 永远等不到启动后第一次
                //         → photos 保持 [] → 显示空状态
                //   修法: onAppear 末尾显式 post 一次, 触发 PhotoGridView.onReceive 重算
                //   跟 V6.424 (写操作后 post) 同模式, V6.452 补启动场景
                //   Self.postGridChanged() 是 ContentView+LifecycleHooks.swift 抽的 static helper
                Self.postGridChanged()
            }
            // V6.166.34.7: 改回 .task {} 无 priority — Swift 6 strict mode 推断 .task(priority:_:) 为 Foundation Task.init
            //   之前 V6.166.34.4: 加 priority: .userInitiated — 反而触发更明确的 Task.init(name:priority:file:line:_:) 重叠
            //         报 "Result of call to 'task(name:priority:file:line:_:)' is unused"
            //   修: 删 priority argument, 让 Swift 走 SwiftUI .task(_:) overload — closure 是 @Sendable () async -> Void
            //   行为兼容: default priority 是 .userInitiated (SwiftUI .task 默认值), 跟原显式 priority 等价
            // V6.459.9.10: 回退 .task { await ... } — V6.459.9.8 用 .task(id: 0) 仍报 "Result of call to 'task(id:name:priority:file:line:_:)' is unused"
            //   Swift 6 strict mode 在 ViewBuilder result builder 里, .task 后跟 {} 跟 Foundation Task.init 重叠时优先选 Task.init
            //   修: 用 `Self.task` 显式 View extension (SwiftUI.task) — 0 id 重触发风险, onAppear 触发一次
            //         如果 future body rebuild 需要重新触发, 加 .task(id: someHashable) 重启用 (但需配合 Equatable id)
            .contentStartupTask(
                model: model,
                modelContext: modelContext,
                allPhotos: allPhotos,
                folders: folders,
                allTags: allTags
            )
            // V6.28: .onChange 推 model.grid
            // V6.95.53.21 (P5+1 hotfix #21): 14 .onReceive + 1 .onChange 拆 notificationHandlers helper
            //   修 L293 "unable to type-check" 错 (hotfix #20 撤銷拆解後錯回來)
            //   helper 內部 15 modifier 拆 3 個 Group { } + self. 前綴降 type-check 推斷複雜度
            // V6.166.34.4: notificationHandlers helper 加 .modifier() 包裹
            //   之前: 直接 notificationHandlers(...) 在 body 里, helper 返回 `some View` 但 caller 没用 modifier 链
            //         Swift 6 strict mode 报 "Result of call ... is unused"
            //   修: 加 .modifier(...) 包裹 — SwiftUI ViewModifier 链语义, caller 接收返回值
            //   行为 0 改: helper 内部 15 modifier (.onReceive / .onChange) 仍挂到 self
            // V6.166.34.6: 改 self.notificationHandlers(...) — helper 是 View extension method 返回 some View
            //   V6.166.34.4 错用 .modifier(notificationHandlers(...)) 触发两个错:
            //     1. ".modifier" unused result (helper 返回 some View 不是 ViewModifier)
            //     2. self.method call 在 @MainActor extension 里需要 self. 前缀
            //   修: self.notificationHandlers(...) — 跟其他 modifier chain 一致, helper 内部已经把 modifier 加到 self 上
            .notificationHandlers(
                model: model,
                filterState: filterState,
                selection: selection,
                onSelectionEscape: actions.onSelectionEscape
            )
            // V6.95.53.20 (P5+1 hotfix #20): 4 個 .onChange 拆 modelStateSync helper
            //   修 hotfix #18/#19 殘留 opaque return 错, contentBodyModifiers body 4 chained → 1 chained
        // V6.166.34.5: modelStateSync helper 加 .modifier() 包裹
        //   之前: 直接 modelStateSync(...) 在 return 里, helper 返回 `some View` 但 caller 没用 modifier 链
        //         Swift 6 strict mode 报 "Result of call to 'modifier' is unused" (跟 notificationHandlers 同根因)
        //   修: 加 .modifier(...) 包裹 — SwiftUI ViewModifier 链语义, caller 接收返回值
        //   行为 0 改: helper 内部 4 .onChange modifier 仍挂到 self
        // V6.166.34.6: 改 self.modelStateSync(...) — helper 是 View extension method 返回 some View
        //   V6.166.34.5 错用 .modifier(modelStateSync(...)) 触发两个错:
        //     1. ".modifier" on value of type View.Type (return .modifier 缺 receiver)
        //     2. self.method call 在 extension View 里需要 self. 前缀
        //   修: self.modelStateSync(...) 作为 return value, helper 内部已经把 4 个 .onChange 加到 self
            .modelStateSync(
                model: model,
                allPhotos: allPhotos,
                folders: folders,
                allTags: allTags,
                smartFolders: smartFolders
            )
    }
}

private extension View {
    func contentStartupTask(
        model: ContentViewModel,
        modelContext: ModelContext,
        allPhotos: [Photo],
        folders: [Folder],
        allTags: [Tag]
    ) -> some View {
        self.task {
            await Self.onAppearTask(
                model: model,
                modelContext: modelContext,
                allPhotos: allPhotos,
                folders: folders,
                allTags: allTags
            )
        }
    }
}
