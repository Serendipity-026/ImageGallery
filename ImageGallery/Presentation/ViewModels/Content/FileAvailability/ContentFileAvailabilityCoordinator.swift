//
//  ContentFileAvailabilityCoordinator.swift
//  ImageGallery
//
//  Main-window coordination for external filesystem changes: directory
//  monitoring, availability refresh, and relinking a missing original. Reach
//  it through `content.fileAvailability`.
//

import Foundation
import AppKit
import SwiftData
import os
import UniformTypeIdentifiers

@MainActor
struct ContentFileAvailabilityCoordinator {
    let model: ContentViewModel

    // MARK: - Monitoring and availability

    /// Starts one monitor for the app-owned library and immediately verifies
    /// all database records. The monitor never deletes metadata or files.
    func startExternalFileMonitoring() {
        guard model.lifecycle.fileMonitor == nil else { return }
        let monitor = PhotoLibraryFileMonitor()
        do {
            try monitor.start(directory: model.photoStorage.photosDirectory) { [weak model] in
                Task { @MainActor [weak model] in
                    model?.fileAvailability.scheduleExternalFileAvailabilityRefresh()
                }
            }
            model.lifecycle.fileMonitor = monitor
            scheduleExternalFileAvailabilityRefresh(immediately: true)
        } catch {
            Logger.app.error("图库目录监控未启动: \(error.localizedDescription, privacy: .private)")
            // A failed monitor must not hide an existing external-file problem.
            scheduleExternalFileAvailabilityRefresh(immediately: true)
        }
    }

    func stopExternalFileMonitoring() {
        model.lifecycle.stopAll()
    }

    func stopLifecycleResources() {
        model.lifecycle.stopAll()
        model.importVM.stopForWindowTeardown()
    }

    func isPhotoFileUnavailable(_ photo: Photo) -> Bool {
        model.unavailablePhotoIDs.contains(photo.id)
    }

    private func scheduleExternalFileAvailabilityRefresh(immediately: Bool = false) {
        model.lifecycle.fileAvailabilityTask?.cancel()
        model.lifecycle.fileAvailabilityTask = Task { @MainActor [weak model] in
            if !immediately {
                try? await Task.sleep(for: .milliseconds(250))
            }
            guard !Task.isCancelled else { return }
            await model?.fileAvailability.refreshExternalFileAvailability()
        }
    }

    private func refreshExternalFileAvailability() async {
        guard let modelContext = model.modelContext else { return }
        PerformanceMetricsRecorder.shared.startupMilestone("StartupToAvailabilityStart")
        let container = modelContext.container
        let previous = model.unavailablePhotoIDs
        let snapshot: ExternalFileAvailabilitySnapshot
        do {
            snapshot = try await LibraryFileScan.shared.read {
                try ExternalFileAvailabilitySnapshot.scan(container: container, previous: previous)
            }
        } catch is CancellationError {
            return
        } catch {
            Logger.swiftData.error("无法扫描外部文件变更: \(error.localizedDescription, privacy: .private)")
            return
        }
        guard !Task.isCancelled else { return }
        PerformanceMetricsRecorder.shared.startupMilestone("StartupToAvailabilityEnd")
        let unavailable = snapshot.unavailable
        let newlyUnavailable = unavailable.subtracting(model.unavailablePhotoIDs)
        let restored = model.unavailablePhotoIDs.subtracting(unavailable)
        model.unavailablePhotoIDs = unavailable

        for photoID in newlyUnavailable.union(restored) {
            if let url = snapshot.urlsByPhotoID[photoID] {
                ThumbnailCache.shared.invalidate(url: url)
            }
        }
        if !newlyUnavailable.isEmpty {
            model.enqueueToast(
                Copy.Action.unavailableOriginalsFound(newlyUnavailable.count),
                type: .warning,
                duration: .long
            )
        } else if !restored.isEmpty {
            model.enqueueToast(
                Copy.Action.availableOriginalsRestored(restored.count),
                type: .success,
                duration: .normal
            )
        }
    }

    // MARK: - Relinking

    /// Copies the replacement into app-managed storage, preserving library
    /// ownership instead of retaining a fragile external reference.
    func relinkUnavailablePhoto(_ photo: Photo) {
        guard isPhotoFileUnavailable(photo) else { return }
        let panel = NSOpenPanel()
        panel.message = "\(Copy.Action.relinkPanelMessage) · \(photo.filename)"
        panel.prompt = Copy.Action.relinkPanelPrompt
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if LibraryMediaKind.viewerKind(for: photo.fileURL) == .image {
            panel.allowedContentTypes = [.image]
        } else {
            panel.allowedContentTypes = ImageImporter.supportedFileExtensions.sorted().compactMap { ext in
                let candidate = photo.fileURL.deletingPathExtension().appendingPathExtension(ext)
                guard PhotoRelinkingService.acceptsReplacement(for: photo.fileURL, candidate: candidate)
                else { return nil }
                return UTType(filenameExtension: ext)
            }
        }
        guard panel.runModal() == .OK, let sourceURL = panel.url else { return }

        Task { @MainActor [weak model] in
            await model?.fileAvailability.replaceUnavailablePhoto(photo, with: sourceURL)
        }
    }

    private func replaceUnavailablePhoto(_ photo: Photo, with sourceURL: URL) async {
        guard let modelContext = model.modelContext else { return }
        let previousURL = photo.fileURL
        do {
            let result = try await PhotoRelinkingService.replace(
                photoID: photo.id, expectedURL: previousURL, sourceURL: sourceURL,
                validate: { sourceURL in
                    switch LibraryMediaKind.candidate(for: sourceURL) {
                    case .image?, nil:
                        return try ImageContentValidator.validate(
                            at: sourceURL, supportedExtensions: ImageImporter.supportedImageExtensions
                        ).preferredExtension
                    case .video?, .audio?, .document?, .webLink?:
                        _ = try await MediaFileValidator.validate(at: sourceURL)
                        return sourceURL.pathExtension.lowercased()
                    }
                },
                storage: model.photoStorage, container: modelContext.container,
                preferredTimeSource: DefaultTimeSource(rawValue: model.settings.defaultTimeSource) ?? .defaultValue,
                readsEXIF: model.settings.readEXIF,
                didCommit: { [model] result in
                    result.publish(to: photo)
                    model.grid.refreshRelationSnapshots()
                    model.unavailablePhotoIDs.remove(photo.id)
                    ThumbnailCache.shared.invalidate(url: previousURL)
                    ThumbnailCache.shared.invalidate(url: result.identity.url)
                    PhotoEXIFReader.clearCache()
                    model.grid.refreshThumbnails(for: [photo.id])
                    model.grid.invalidatePhotoData()
                }
            )
            guard photo.fileURL.standardizedFileURL.path == result.identity.url.standardizedFileURL.path else { return }
            model.enqueueToast(Copy.Action.relinkSucceeded, type: .success)
        } catch is CancellationError {
            return
        } catch {
            model.present(GalleryError.photoMetadataUpdateFailed(operation: .relink, underlying: error))
        }
    }
}

extension ContentViewModel {
    /// External-file monitoring and relinking bound to this model.
    var fileAvailability: ContentFileAvailabilityCoordinator {
        ContentFileAvailabilityCoordinator(model: self)
    }
}

nonisolated struct ExternalFileAvailabilitySnapshot: Sendable {
    private(set) var urlsByPhotoID: [UUID: URL] = [:]
    private(set) var unavailable: Set<UUID> = []

    static func scan(container: ModelContainer, previous: Set<UUID>) throws -> Self {
        try Task.checkCancellation()
        let batchSize = 512
        var snapshot = Self()
        let recorder = PerformanceMetricsRecorder.shared
        // Freeze membership once. Offset pagination can skip records when an
        // import or deletion commits between pages. Keep only persistent IDs
        // across batches, never a context retaining every fault in the store.
        let identifiers = try autoreleasepool {
            let fetch = PerformanceSignposts.beginExternalFileAvailabilityFetch()
            defer { PerformanceSignposts.endExternalFileAvailabilityFetch(fetch) }
            return try ModelContext(container).fetchIdentifiers(FetchDescriptor<Photo>())
        }
        recorder.startupMilestone("AvailabilityIdentifiers")
        var scanned = 0
        for start in stride(from: 0, to: identifiers.count, by: batchSize) {
            try Task.checkCancellation()
            let files = try autoreleasepool {
                let fetch = PerformanceSignposts.beginExternalFileAvailabilityFetch()
                defer { PerformanceSignposts.endExternalFileAvailabilityFetch(fetch) }
                let ids = Array(identifiers[start..<min(start + batchSize, identifiers.count)])
                var descriptor = FetchDescriptor<Photo>(
                    predicate: #Predicate { ids.contains($0.persistentModelID) }
                )
                descriptor.propertiesToFetch = [\Photo.id, \Photo.fileURL]
                let context = ModelContext(container)
                return try context.fetch(descriptor).map { (id: $0.id, url: $0.fileURL) }
            }
            try Task.checkCancellation()
            if start == 0 { recorder.startupMilestone("AvailabilityFirstBatch") }
            guard !files.isEmpty else { continue }
            scanned += files.count
            let scan = PerformanceSignposts.beginExternalFileAvailabilityScan()
            autoreleasepool { snapshot.append(files, previous: previous) }
            PerformanceSignposts.endExternalFileAvailabilityScan(scan)
        }
        recorder.recordEvent("AvailabilityRows", count: scanned)
        recorder.startupMilestone("AvailabilityWorkerDone")
        return snapshot
    }

    // Only changes need URLs for cache invalidation. Do not retain all
    // successful paths or send a full array back to the main actor.
    mutating func append(_ files: [(id: UUID, url: URL)], previous: Set<UUID>) {
        for (file, result) in zip(files, PhotoFileAvailabilityScanner.scan(files)) {
            let missing = result.state == .unavailable
            if missing { unavailable.insert(file.id) }
            if missing != previous.contains(file.id) { urlsByPhotoID[file.id] = file.url }
        }
    }
}
