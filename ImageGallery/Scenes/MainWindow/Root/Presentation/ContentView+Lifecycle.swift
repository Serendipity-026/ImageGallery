//
//  ContentView+Lifecycle.swift
//  ImageGallery
//
//  Small lifecycle-adjacent view modifiers that remain shared by the main
//  window shell. The heavier startup, notification, and sync wiring has moved
//  into focused configuration files.
//

import SwiftUI

extension View {
    func applySettingsChrome(tintColor: Color) -> some View {
        self
            .tint(tintColor)
            .environment(\.appAccent, tintColor)
    }
}
