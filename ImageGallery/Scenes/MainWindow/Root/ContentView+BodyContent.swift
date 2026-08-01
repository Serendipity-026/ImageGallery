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
            .toolbarTitleDisplayMode(.inline)
            .contentBodyModifiers(makeMainWindowModifierConfiguration())
        }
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
