//
//  ContentView+ContentBody+Helpers.swift
//  ImageGallery
//
//  Startup helpers for the main-window body: model context handoff,
//  and XCUITest auto-import support.
//

import Foundation
import SwiftUI
import SwiftData
import os
extension View {
    static func onAppearTask(
        model: ContentViewModel,
        modelContext: ModelContext
    ) async {
        // Keep the model context handoff idempotent so older call sites and
        // SwiftUI task timing still converge on the same model state.
        model.modelContext = modelContext
        guard AppRuntimeEnvironment.shouldRunMainWindowStartupEffects() else { return }
        model.fileAvailability.startExternalFileMonitoring()

        // Test-only auto import. Production launches are a no-op unless the
        // explicit XCUITest launch argument is present.
        await uitestAutoImportIfNeeded(model: model)
    }

    /// Parses the XCUITest import launch argument and imports images from it.
    @MainActor
    static func uitestAutoImportIfNeeded(model: ContentViewModel) async {
        guard AppRuntimeEnvironment.isUITesting(), !model.lifecycle.hasStartedUITestAutoImport else { return }
        model.lifecycle.hasStartedUITestAutoImport = true
        let fixtureURLs = AppRuntimeEnvironment.uiTestImportFixtureURLs()
        guard !fixtureURLs.isEmpty else {
            Logger.app.error("UI 测试 fixture 不可用: \(AppRuntimeEnvironment.uiTestConfigurationSummary(), privacy: .private)")
            return
        }
        // Import directly so automated tests are not blocked by duplicate-check dialogs.
        // Await the import in the startup task: an unstructured child task here
        // could outlive its caller, making the fixture's visibility timing
        // nondeterministic for UI tests.
        model.importVM.importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        await model.importVM.importPhotos(urls: fixtureURLs)
        if let unavailableURL = AppRuntimeEnvironment.uiTestUnavailableMediaURL(),
           let context = model.modelContext,
           let photo = try? context.fetch(FetchDescriptor<Photo>()).first {
            photo.fileURL = unavailableURL
            try? context.save()
        }
    }
}
