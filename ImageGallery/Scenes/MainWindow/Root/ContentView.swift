//
//  ContentView.swift
//  ImageGallery
//
//  Thin root for the main window. Layout, modifiers, actions, and preview
//  scaffolding live in sibling files under Root.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @State var isDropTargeted = false
    @State var photoDetailCommands = PhotoDetailCommandTokens()
    @State var isSearchFocused = false
    @State var showSidebar: Bool
    @State var hasPurgedExpiredTrash = false
    @State var relationSnapshots = MainWindowRelationSnapshotState()

    @Query(sort: StandardSortDescriptors.photoByImportedDesc) var allPhotos: [Photo]
    @Query(sort: StandardSortDescriptors.folderByUserOrder) var folders: [Folder]
    @Query(sort: StandardSortDescriptors.tagByUserOrder) var allTags: [Tag]
    @Query(sort: StandardSortDescriptors.smartFolderByUserOrder) var smartFolders: [SmartFolder]

    @Environment(\.modelContext) var modelContext

    let settings: UserSettings

    @State var model: ContentViewModel

    init(settings: UserSettings, modelContext: ModelContext) {
        self.settings = settings
        self._showSidebar = State(initialValue: settings.showSidebar)
        self._model = State(initialValue: ContentViewModel(settings: settings, modelContext: modelContext))
    }

    var body: some View {
        let mode = mainWindowMode
        bodyContent
            // Keep the test-only fixture import on the root view lifecycle.
            // This avoids relying on lower modifier-pipeline task scheduling.
            .onAppear {
                PerformanceSignposts.mainWindowPresented()
                #if DEBUG
                if AppRuntimeEnvironment.isUITesting(),
                   ProcessInfo.processInfo.arguments.contains("-uitest-smart-folder-dialog") {
                    var testFilter = FilterState.empty
                    testFilter.minRating = 1
                    model.grid.pendingSmartFolderFilter = testFilter
                    model.grid.showingNewSmartFolderSheet = true
                }
                #endif
                Task { @MainActor in
                    await Self.uitestAutoImportIfNeeded(model: model)
                }
            }
            .mainWindowImportProgressTitle(model.importVM.importProgress, baseTitle: mode.title)
    }
}
