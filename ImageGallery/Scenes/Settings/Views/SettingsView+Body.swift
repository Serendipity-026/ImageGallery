//
//  SettingsView+Body.swift
//  ImageGallery
//
//  Settings tab composition and reset confirmation.

import Foundation
import SwiftUI

extension SettingsView {
    var bodyContent: some View {
        TabView(selection: selectedCategory) {
            GeneralSettingsView(
                settings: settings,
                onResetAll: { showingResetConfirm = true }
            )
            .tabItem { Label(SettingsCategory.general.title, systemImage: SettingsCategory.general.icon) }
            .tag(SettingsCategory.general)

            LibrarySettingsView(
                settings: settings,
                modelContainer: modelContainer,
                maintenance: libraryMaintenance
            )
                .tabItem { Label(SettingsCategory.library.title, systemImage: SettingsCategory.library.icon) }
                .tag(SettingsCategory.library)

            ThumbnailSettingsView(settings: settings)
                .tabItem { Label(SettingsCategory.viewing.title, systemImage: SettingsCategory.viewing.icon) }
                .tag(SettingsCategory.viewing)

        }
        .frame(width: SettingsLayoutMetrics.contentWidth, height: SettingsLayoutMetrics.contentHeight)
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
    static let contentWidth: CGFloat = 680
    /// Fixed across all categories so switching tabs never resizes or bounces
    /// the settings window. 420pt keeps the densest Viewing form fully visible
    /// while remaining compact for the shorter General and Library pages.
    static let contentHeight: CGFloat = 420
    static let minimumContentWidth: CGFloat = 620
    static let minimumContentHeight: CGFloat = 420
    static let formWidth: CGFloat = 624
    static let paneHorizontalPadding: CGFloat = 28
    static let paneTopPadding: CGFloat = 16
    static let paneBottomPadding: CGFloat = 20
    static let groupHorizontalPadding: CGFloat = 14
    static let rowVerticalPadding: CGFloat = 9
    static let groupTitleLeadingPadding: CGFloat = 12
    static let textColumnWidth: CGFloat = 270
    static let controlColumnWidth: CGFloat = 292
    static let descriptionMaxWidth: CGFloat = 270
    static let mainRowMinHeight: CGFloat = 28
    static let groupSpacing: CGFloat = 18
    static let groupTitleSpacing: CGFloat = 8
    static let rowSpacing: CGFloat = 0
    static let labelToControlSpacing: CGFloat = 20
    static let segmentedControlWidth: CGFloat = 276
    static let sliderWidth: CGFloat = 210
}
