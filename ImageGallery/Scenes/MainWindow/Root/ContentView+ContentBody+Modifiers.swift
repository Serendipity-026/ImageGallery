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
        // 单图详情已迁 ImmersivePhotoView 内右列, 主窗口不再需 detail 接线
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
        //   统一集中到 BodyActions
        //   调用方 ContentView body 构造 BodyActions 1 次, 接收方 contentBodyModifiers 拿 1 个参数
        actions: BodyActions
        // P3-4: 删 onMigrateFavoriteToRating 参数 — Photo.migrateFavoriteToRating 静态方法已删
    ) -> some View {
        let inputActions = MainWindowInputActions.make(
            model: model,
            selection: selection,
            bodyActions: actions
        )
        let dialogConfiguration = MainWindowDialogConfiguration.make(
            model: model,
            bindableGrid: bindableGrid,
            batchDeleteTitle: batchDeleteTitle,
            duplicateDialogTitle: duplicateDialogTitle,
            bodyActions: actions
        )
        let dataSyncConfiguration = MainWindowDataSyncConfiguration(
            model: model,
            modelContext: modelContext,
            allPhotos: allPhotos,
            folders: folders,
            allTags: allTags,
            smartFolders: smartFolders,
            filterState: filterState,
            selection: selection,
            onSelectionEscape: actions.onSelectionEscape
        )
        let presentationConfiguration = MainWindowPresentationConfiguration(
            model: model,
            modelContext: modelContext,
            bindableGrid: bindableGrid,
            folders: folders,
            visiblePhotos: visiblePhotos,
            selection: selection,
            photoDetailCommands: photoDetailCommands,
            focusSearch: onFocusSearch,
            actions: actions
        )

        return self
            .appLifecycleHooks(
                // P3-9: 删 thumbnailSize + sortOption 传参 — appLifecycleHooks 不再用
                sidebarSelection: sidebarSelection,
                viewModeRaw: settings.viewModeRaw,
                actions: .make(
                    model: model,
                    hasPurgedExpiredTrash: hasPurgedExpiredTrash,
                    bodyActions: actions
                )
            )
            .gridInputHandling(
                actions: inputActions
            )
            .contentKeyboardShortcuts(
                // V6.95.24 (V-6 P1 T10): 11 闭包 → 1 config struct, 默认空实现走 default.
                config: inputActions.keyboardShortcutsConfig
            )
            .batchActionDialogs(
                configuration: dialogConfiguration
            )
            .applySettingsChrome(tintColor: accentColor.color)
            .exposeUndoManager(undoManager)
            .mainWindowPresentation(presentationConfiguration)
            .mainWindowDataSync(dataSyncConfiguration)
    }
}
