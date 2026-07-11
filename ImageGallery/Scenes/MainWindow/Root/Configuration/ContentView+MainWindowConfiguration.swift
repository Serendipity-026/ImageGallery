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
            core: MainWindowModifierCore(
                model: model,
                bindableGrid: bindableGrid,
                settings: settings,
                modelContext: modelContext
            ),
            data: MainWindowModifierData(
                allPhotos: allPhotos,
                folders: folders,
                allTags: allTags,
                smartFolders: smartFolders
            ),
            state: MainWindowModifierState(
                selection: model.grid.selection,
                sidebarSelection: model.sidebarSelection,
                filterState: model.filterState,
                hasPurgedExpiredTrash: $hasPurgedExpiredTrash
            ),
            presentation: MainWindowModifierPresentation(
                photoDetailCommands: $photoDetailCommands,
                visiblePhotos: model.grid.visiblePhotos,
                batchDeleteTitle: model.grid.batchDeleteTitle,
                duplicateDialogTitle: model.grid.duplicateDialogTitle,
                undoManager: model.undoManager,
                accentColor: model.accentColor,
                onFocusSearch: {
                    isSearchFocused = true
                }
            ),
            actions: makeMainWindowBodyActions()
        )
    }
}
