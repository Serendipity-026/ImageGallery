//
//  ContentView+Preview.swift
//  ImageGallery
//
//  Xcode preview scaffolding for the main window root.
//

import SwiftData
import SwiftUI

#Preview {
    let previewContainer = try! ModelContainer(
        for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
        configurations: [ModelConfiguration(isStoredInMemoryOnly: true)]
    )
    ContentView(settings: UserSettings(), modelContext: previewContainer.mainContext)
        .frame(width: 1000, height: 700)
}
