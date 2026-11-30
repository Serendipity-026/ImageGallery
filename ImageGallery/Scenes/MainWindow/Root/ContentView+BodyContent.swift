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
            .navigationTitle(mode.title)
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
        MainWindowMode.resolve(
            sidebarSelection: model.sidebarSelection,
            libraryTitle: model.grid.currentViewTitle,
            immersivePhotoID: model.grid.immersivePhotoID,
            immersiveDateText: model.grid.immersivePhoto.map { model.grid.captureDate(for: $0).formatted(date: .abbreviated, time: .omitted) },
            immersiveIndex: model.grid.immersiveIndex,
            visiblePhotoCount: model.grid.visiblePhotos.count
        )
    }
}


