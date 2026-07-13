//
//  SettingsView.swift
//  ImageGallery
//
//  Root settings view. The body composition lives in SettingsView+Body.swift;
//  this file owns durable category selection and top-level state.


import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct SettingsView: View {
    let settings: UserSettings

    @State private var selectedCategoryRaw: String

    @State var showingResetConfirm = false

    init(settings: UserSettings) {
        self.settings = settings
        self._selectedCategoryRaw = State(initialValue: SettingsCategory.normalized(rawValue: settings.lastSettingsCategory).rawValue)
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

    var body: some View { bodyContent }
}
