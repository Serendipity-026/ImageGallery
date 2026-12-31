//
//  ContentViewModel+FileAvailability.swift
//  ImageGallery
//
//  Main-window coordination for external filesystem changes.
//

import Foundation
import SwiftData
import os

extension ContentViewModel {
    /// Starts one monitor for the app-owned library and immediately verifies
    /// all database records. The monitor never deletes metadata or files.
    func startExternalFileMonitoring() {
        guard lifecycle.fileMonitor == nil else { return }
        let monitor = PhotoLibraryFileMonitor()
        do {
            try monitor.start(directory: photoStorage.photosDirectory) { [weak self] in
                Task { @MainActor [weak self] in
                    self?.scheduleExternalFileAvailabilityRefresh()
                }
            }
            lifecycle.fileMonitor = monitor
            scheduleExternalFileAvailabilityRefresh(immediately: true)
        } catch {
            Logger.app.error("图库目录监控未启动: \(error.localizedDescription, privacy: .private)")
            // A failed monitor must not hide an existing external-file problem.
            scheduleExternalFileAvailabilityRefresh(immediately: true)
        }
    }

    func stopExternalFileMonitoring() {
        lifecycle.stopAll()
    }

    func stopLifecycleResources() {
        lifecycle.stopAll()
        importVM.stopForWindowTeardown()
    }

    func isPhotoFileUnavailable(_ photo: Photo) -> Bool {
        unavailablePhotoIDs.contains(photo.id)
    }

    private func scheduleExternalFileAvailabilityRefresh(immediately: Bool = false) {
        lifecycle.fileAvailabilityTask?.cancel()
        lifecycle.fileAvailabilityTask = Task { @MainActor [weak self] in
            if !immediately {
                try? await Task.sleep(for: .milliseconds(250))
            }
            guard !Task.isCancelled else { return }
            await self?.refreshExternalFileAvailability()
        }
    }

    private func refreshExternalFileAvailability() async {
        guard let modelContext else { return }
        PerformanceMetricsRecorder.shared.startupMilestone("StartupToAvailabilityStart")
        let container = modelContext.container
        let previous = unavailablePhotoIDs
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
        let newlyUnavailable = unavailable.subtracting(unavailablePhotoIDs)
        let restored = unavailablePhotoIDs.subtracting(unavailable)
        unavailablePhotoIDs = unavailable

        for photoID in newlyUnavailable.union(restored) {
            if let url = snapshot.urlsByPhotoID[photoID] {
                ThumbnailCache.shared.invalidate(url: url)
            }
        }
        if !newlyUnavailable.isEmpty {
            enqueueToast(
                Copy.Action.unavailableOriginalsFound(newlyUnavailable.count),
                type: .warning,
                duration: .long
            )
        } else if !restored.isEmpty {
            enqueueToast(
                Copy.Action.availableOriginalsRestored(restored.count),
                type: .success,
                duration: .normal
            )
        }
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
