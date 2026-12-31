//
//  ContentView+BodyContent.swift
//  ImageGallery
//
//  Main ContentView body composition. Configuration wiring lives in the
//  Root/Configuration builders so this file stays focused on layout chrome.
//

import SwiftUI

extension ContentView {
    var bodyContent: some View {
        let mode = mainWindowMode
        return ZStack {
            mainLayout(mode: mode)
            .environment(\.dynamicTypeSize, (FontScale(rawValue: model.settings.fontScale) ?? .default).dynamicTypeSize)
            .navigationTitle(model.sidebarSelection?.isDiskFolder == true ? model.diskViewerURL?.lastPathComponent ?? mode.title : mode.title)
            .navigationSubtitle(workspaceSubtitle(mode: mode))
            .toolbarTitleDisplayMode(.inline)
            .contentBodyModifiers(makeMainWindowModifierConfiguration())
        }
    }

    /// One status lane for window chrome. Viewer already names the photo and
    /// its position in the title, so it contributes nothing here; the Albums
    /// and Tags overviews list collections rather than photos, so they
    /// contribute nothing either. Every other page reports the same pair —
    /// selection while one exists, scope size otherwise — and never a
    /// page-specific sentence: a descriptive line in the title area reads as a
    /// second information bar below the toolbar.
    private func workspaceSubtitle(mode: MainWindowMode) -> String {
        guard mode.contentMode != .viewer else { return "" }
        return WorkspaceSubtitlePolicy.subtitle(
            for: model.sidebarSelection,
            selectedCount: model.grid.selection.selectedIDs.count,
            totalCount: model.grid.visiblePhotos.count
        )
    }

    var mainWindowMode: MainWindowMode {
        let grid = model.grid
        // Web links open outside the viewer. Derive all three title fields
        // from the same navigable sequence, with one filter pass per update.
        let items = grid.immersivePhotoID == nil ? [] : grid.immersivePhotos
        let index = items.firstIndex { $0.id == grid.immersivePhotoID }
        return MainWindowMode.resolve(
            sidebarSelection: model.sidebarSelection,
            libraryTitle: model.grid.currentViewTitle,
            immersivePhotoID: model.grid.immersivePhotoID,
            viewerFilename: index.map { items[$0].filename },
            immersiveIndex: index ?? -1,
            viewerItemCount: items.count
        )
    }
}


