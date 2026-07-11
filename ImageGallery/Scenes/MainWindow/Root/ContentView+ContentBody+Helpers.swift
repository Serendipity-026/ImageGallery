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

        // Warm a small recent-photo thumbnail set after launch. The work runs at
        // background priority and ImageLoader skips missing or invalid files.
        await warmupRecentThumbnails(context: modelContext, count: 50, settings: model.settings)

        // Test-only auto import. Production launches are a no-op unless the
        // explicit XCUITest launch argument is present.
        await uitestAutoImportIfNeeded(model: model)
    }

    /// Parses the XCUITest import launch argument and imports images from it.
    @MainActor
    private static func uitestAutoImportIfNeeded(model: ContentViewModel) async {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-uitest-import-dir"),
              idx + 1 < args.count else { return }
        let dir = args[idx + 1]
        let dirURL = URL(fileURLWithPath: dir)
        let imageExts: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "bmp", "gif", "webp"]
        guard let contents = try? FileManager.default.contentsOfDirectory(at: dirURL, includingPropertiesForKeys: nil) else { return }
        let urls = contents.filter { imageExts.contains($0.pathExtension.lowercased()) }
        guard !urls.isEmpty else { return }
        // Import directly so automated tests are not blocked by duplicate-check dialogs.
        model.importVM.importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        Task { @MainActor in
            await model.importVM.importPhotos(urls: urls)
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
        await Task(priority: .background) {
            // Startup warmup can use a lower pixel size because it only primes cache.
            let cacheQuality = ThumbnailCacheQuality(rawValue: settings.thumbnailCacheQuality) ?? .medium
            let startupMaxPixelSize = CGFloat(cacheQuality.pixelSize) * 0.4
            await ImageLoader.warmupThumbnails(urls: urls, maxPixelSize: startupMaxPixelSize)
        }.value
    }
}
