//
//  SettingsView+Body.swift
//  ImageGallery
//
//  Settings tab composition and reset confirmation.

import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension SettingsView {
    var bodyContent: some View {
        TabView(selection: selectedCategory) {
            GeneralSettingsView(
                settings: settings,
                onResetAll: { showingResetConfirm = true }
            )
            .tabItem { Label(SettingsCategory.general.title, systemImage: SettingsCategory.general.icon) }
            .tag(SettingsCategory.general)

            LibrarySettingsView(settings: settings)
                .tabItem { Label(SettingsCategory.library.title, systemImage: SettingsCategory.library.icon) }
                .tag(SettingsCategory.library)

            ThumbnailSettingsView(settings: settings)
                .tabItem { Label(SettingsCategory.viewing.title, systemImage: SettingsCategory.viewing.icon) }
                .tag(SettingsCategory.viewing)

            AdvancedSettingsView()
                .tabItem { Label(SettingsCategory.advanced.title, systemImage: SettingsCategory.advanced.icon) }
                .tag(SettingsCategory.advanced)
        }
        .frame(
            minWidth: SettingsLayoutMetrics.minimumContentWidth,
            minHeight: SettingsLayoutMetrics.minimumContentHeight
        )
        .tabViewStyle(.automatic)
        .navigationTitle(Copy.settingsTitle)
        .alert(
            Copy.settingsResetConfirmTitle,
            isPresented: $showingResetConfirm
        ) {
            Button(Copy.settingsResetConfirmAction, role: .destructive) {
                settings.reset()
            }
            Button(Copy.cancel, role: .cancel) {}
        } message: {
            Text(Copy.settingsResetConfirmMessage)
        }
    }
}

nonisolated enum SettingsLayoutMetrics {
    static let minimumContentWidth: CGFloat = 540
    static let minimumContentHeight: CGFloat = 420
    static let rowSpacing: CGFloat = 8
    static let labelToControlSpacing: CGFloat = 12
    static let segmentedControlWidth: CGFloat = 300
    static let sliderWidth: CGFloat = 170
}
