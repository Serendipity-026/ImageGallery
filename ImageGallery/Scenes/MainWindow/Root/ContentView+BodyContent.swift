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
        ZStack {
            mainLayout
            .environment(\.dynamicTypeSize, (FontScale(rawValue: model.settings.fontScale) ?? .default).dynamicTypeSize)
            .navigationTitle(windowTitle)
            .toolbarTitleDisplayMode(.inline)
            .preferredColorScheme(model.appearanceMode.colorScheme)
            .contentBodyModifiers(makeMainWindowModifierConfiguration())
        }
    }

    private var windowTitle: String {
        guard model.grid.immersivePhotoID != nil else { return model.grid.currentViewTitle }
        return "照片 \(model.grid.immersiveIndex + 1) / \(model.grid.visiblePhotos.count)"
    }
}
