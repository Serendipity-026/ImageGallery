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
            // Primary buttons keep white labels on a deeper fill so they
            // clear 4.5:1. Segmented controls and switches use their own
            // neutral surfaces; the sidebar keeps the lighter brand accent
            // with near-black labels.
            .accentColor(Surface.controlAccent)
            .tint(Surface.controlAccent)
    }
}
