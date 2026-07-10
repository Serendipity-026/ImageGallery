//
//  ContentView+MainWindowConfiguration.swift
//  ImageGallery
//
//  Builds the root modifier configuration from ContentView-owned state.
//

import SwiftUI

extension ContentView {
    @MainActor
    func makeMainWindowModifierConfiguration() -> MainWindowModifierConfiguration {
        MainWindowModifierConfiguration(
            model: model,
            bindableGrid: bindableGrid,
            settings: settings,
            modelContext: modelContext,
            allPhotos: allPhotos,
            folders: folders,
            allTags: allTags,
            smartFolders: smartFolders,
            selection: model.grid.selection,
            photoDetailCommands: $photoDetailCommands,
            sidebarSelection: model.sidebarSelection,
            filterState: model.filterState,
            visiblePhotos: model.grid.visiblePhotos,
            batchDeleteTitle: model.grid.batchDeleteTitle,
            duplicateDialogTitle: model.grid.duplicateDialogTitle,
            undoManager: model.undoManager,
            accentColor: model.accentColor,
            hasPurgedExpiredTrash: $hasPurgedExpiredTrash,
            onFocusSearch: {
                isSearchFocused = true
            },
            actions: makeMainWindowBodyActions()
        )
    }
}
