//
//  ContentView+Preview.swift
//  ImageGallery
//
//  Xcode preview scaffolding for the main window root.
//

import SwiftData
import SwiftUI

// access-scan: ignore force_unwrap Preview-only ModelContainer setup; failed creation prevents preview rendering only.
#Preview {
    let previewContainer = try! ModelContainer(
        for: Schema(versionedSchema: ImageGallerySchemaV2.self),
        configurations: [ModelConfiguration(isStoredInMemoryOnly: true)]
    )
    ContentView(settings: UserSettings(), modelContext: previewContainer.mainContext)
        .frame(width: 1000, height: 700)
}
