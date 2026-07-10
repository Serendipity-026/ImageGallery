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
        _ configuration: MainWindowModifierConfiguration
    ) -> some View {
        let model = configuration.model
        let actions = configuration.actions
        let inputActions = MainWindowInputActions.make(
            model: model,
            selection: configuration.selection,
            bodyActions: actions
        )
        let dialogConfiguration = MainWindowDialogConfiguration.make(
            model: model,
            bindableGrid: configuration.bindableGrid,
            batchDeleteTitle: configuration.batchDeleteTitle,
            duplicateDialogTitle: configuration.duplicateDialogTitle,
            bodyActions: actions
        )
        let dataSyncConfiguration = MainWindowDataSyncConfiguration(
            model: model,
            modelContext: configuration.modelContext,
            allPhotos: configuration.allPhotos,
            folders: configuration.folders,
            allTags: configuration.allTags,
            smartFolders: configuration.smartFolders,
            filterState: configuration.filterState,
            selection: configuration.selection,
            onSelectionEscape: actions.onSelectionEscape
        )
        let presentationConfiguration = MainWindowPresentationConfiguration(
            model: model,
            modelContext: configuration.modelContext,
            bindableGrid: configuration.bindableGrid,
            folders: configuration.folders,
            visiblePhotos: configuration.visiblePhotos,
            selection: configuration.selection,
            photoDetailCommands: configuration.photoDetailCommands,
            focusSearch: configuration.onFocusSearch,
            actions: actions
        )

        return self
            .appLifecycleHooks(
                // P3-9: 删 thumbnailSize + sortOption 传参 — appLifecycleHooks 不再用
                sidebarSelection: configuration.sidebarSelection,
                viewModeRaw: configuration.settings.viewModeRaw,
                actions: .make(
                    model: model,
                    hasPurgedExpiredTrash: configuration.hasPurgedExpiredTrash,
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
            .applySettingsChrome(tintColor: configuration.accentColor.color)
            .exposeUndoManager(configuration.undoManager)
            .mainWindowPresentation(presentationConfiguration)
            .mainWindowDataSync(dataSyncConfiguration)
    }
}
