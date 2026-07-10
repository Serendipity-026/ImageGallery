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
            // Keep the title inline to match the Photos-style unified toolbar.
            // In immersive mode the visible title is hidden so the image toolbar stays clean.
            .navigationTitle(model.grid.immersivePhotoID != nil ? "" : model.grid.currentViewTitle)
            .toolbarTitleDisplayMode(.inline)
            .preferredColorScheme(model.appearanceMode.colorScheme)
            .contentBodyModifiers(makeMainWindowModifierConfiguration())
        }
    }
}
