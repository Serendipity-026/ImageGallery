//
//  MainWindowChromeModifiers.swift
//  ImageGallery
//
//  Small chrome-level view modifiers shared by the main window shell.
//

import SwiftUI

extension View {
    func applySettingsChrome(tintColor: Color) -> some View {
        self
            .tint(tintColor)
            .environment(\.appAccent, tintColor)
    }
}
