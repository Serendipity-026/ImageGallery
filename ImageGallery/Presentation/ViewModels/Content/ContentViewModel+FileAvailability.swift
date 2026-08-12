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
        let container = modelContext.container
        let scanTask = Task.detached(priority: .utility) { () -> ExternalFileAvailabilitySnapshot? in
            let scanContext = ModelContext(container)
            var descriptor = FetchDescriptor<Photo>()
            descriptor.propertiesToFetch = [\Photo.id, \Photo.fileURL]
            let fetchSignpost = PerformanceSignposts.beginExternalFileAvailabilityFetch()
            let records: [(id: UUID, url: URL)]
            do {
                records = try scanContext.fetch(descriptor).map { ($0.id, $0.fileURL) }
            } catch {
                PerformanceSignposts.endExternalFileAvailabilityFetch(fetchSignpost)
                Logger.swiftData.error(
                    "无法扫描外部文件变更: \(error.localizedDescription, privacy: .private)"
                )
                return nil
            }
            PerformanceSignposts.endExternalFileAvailabilityFetch(fetchSignpost)

            let scanSignpost = PerformanceSignposts.beginExternalFileAvailabilityScan()
            let results = PhotoFileAvailabilityScanner.scan(records)
            PerformanceSignposts.endExternalFileAvailabilityScan(scanSignpost)
            return ExternalFileAvailabilitySnapshot(
                urlsByPhotoID: Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0.url) }),
                results: results
            )
        }
        guard let snapshot = await scanTask.value else { return }
        guard !Task.isCancelled else { return }

        let unavailable = Set(snapshot.results.compactMap { result in
            result.state == .unavailable ? result.photoID : nil
        })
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
                Copy.unavailableOriginalsFound(newlyUnavailable.count),
                type: .warning,
                duration: .long
            )
        } else if !restored.isEmpty {
            enqueueToast(
                Copy.availableOriginalsRestored(restored.count),
                type: .success,
                duration: .normal
            )
        }
    }

}

private struct ExternalFileAvailabilitySnapshot: Sendable {
    let urlsByPhotoID: [UUID: URL]
    let results: [PhotoFileAvailability]
}
