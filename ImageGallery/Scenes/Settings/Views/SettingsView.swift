//
//  SettingsView.swift
//  ImageGallery
//
//  Root settings view. The body composition lives in SettingsView+Body.swift;
//  this file owns durable category selection and top-level state.


import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SwiftData

struct SettingsView: View {
    let settings: UserSettings
    let modelContainer: ModelContainer
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    @State private var selectedCategoryRaw: String
    @State var libraryMaintenance: LibraryMaintenanceCoordinator

    @State var pendingResetScope: SettingsResetScope?
    @State var completedResetScope: SettingsResetScope?

    init(settings: UserSettings, modelContainer: ModelContainer) {
        self.settings = settings
        self.modelContainer = modelContainer
        self._selectedCategoryRaw = State(initialValue: SettingsCategory.normalized(rawValue: settings.lastSettingsCategory).rawValue)
        self._libraryMaintenance = State(initialValue: LibraryMaintenanceCoordinator(
            settings: settings,
            modelContainer: modelContainer
        ))
    }

    var selectedCategory: Binding<SettingsCategory> {
        Binding(
            get: { SettingsCategory.normalized(rawValue: selectedCategoryRaw) },
            set: {
                selectedCategoryRaw = $0.rawValue
                settings.lastSettingsCategory = $0.rawValue
            }
        )
    }

    var body: some View {
        bodyContent
            .accentColor(SettingsColors.accent)
            .tint(SettingsColors.accent)
    }
}

/// A warm, muted accent scoped to Settings; the surrounding UI keeps its own theme.
enum SettingsColors {
    static let accent = Color(nsColor: NSColor(name: nil) { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return dark
            ? NSColor(srgbRed: 0.90, green: 0.55, blue: 0.40, alpha: 1)
            : NSColor(srgbRed: 0.67, green: 0.29, blue: 0.18, alpha: 1)
    })
}
