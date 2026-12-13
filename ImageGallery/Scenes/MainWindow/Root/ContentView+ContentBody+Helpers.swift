//
//  ContentView+ContentBody+Helpers.swift
//  ImageGallery
//
//  Startup helpers for the main-window body: model context handoff,
//  thumbnail warmup, and XCUITest auto-import support.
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
        model.startExternalFileMonitoring()

        // Warm a small recent-photo thumbnail set after launch. The work runs at
        // background priority and ImageLoader skips missing or invalid files.
        await warmupRecentThumbnails(context: modelContext, count: 50, settings: model.settings)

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

    /// Fetches recent photo URLs and warms their thumbnails off the critical path.
    ///
    /// Only `fileURL` is fetched to avoid materializing full SwiftData objects
    /// during startup; the warmup path does not need any other photo fields.
    @MainActor
    private static func warmupRecentThumbnails(context: ModelContext?, count: Int, settings: UserSettings) async {
        guard let context else { return }
        let descriptor = FetchDescriptor<Photo>(
            sortBy: [SortDescriptor(\Photo.importedAt, order: .reverse)]
        )
        var fetch = descriptor
        fetch.fetchLimit = count
        fetch.propertiesToFetch = [\Photo.fileURL]
        let photos = (try? context.fetch(fetch)) ?? []
        let urls = photos.map { $0.fileURL }
        guard !urls.isEmpty else { return }
        // Launching the window must not wait for cache maintenance. Capture
        // only value data, then let the bounded pipeline work in the
        // background while the restored page is immediately interactive.
        let cacheQuality = ThumbnailCacheQuality(rawValue: settings.thumbnailCacheQuality) ?? .medium
        let startupMaxPixelSize = CGFloat(cacheQuality.pixelSize) * 0.4
        Task.detached(priority: .background) {
            await ImageLoader.warmupThumbnails(urls: urls, maxPixelSize: startupMaxPixelSize)
        }
    }
}
