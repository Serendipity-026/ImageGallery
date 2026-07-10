//
//  ContentView+ContentBody+Modifiers.swift
//  ImageGallery
//
//  Main-window modifier pipeline. This file intentionally stays thin:
//  it receives a MainWindowModifierConfiguration, derives focused child
//  configurations/actions, then applies lifecycle, input, dialog, chrome,
//  presentation, and data-sync modifiers in order.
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
