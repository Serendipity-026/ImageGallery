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
            core: .make(from: self),
            data: .make(from: self),
            state: .make(from: self),
            presentation: .make(from: self),
            actions: makeMainWindowBodyActions()
        )
    }
}
