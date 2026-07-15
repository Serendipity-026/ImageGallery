//
//  ContentViewModel+FileAvailability.swift
//  ImageGallery
//
//  Main-window coordination for external filesystem changes.
//

import Foundation
import SwiftData
import AppKit
import os

extension ContentViewModel {
    /// Starts one monitor for the app-owned library and immediately verifies
    /// all database records. The monitor never deletes metadata or files.
    func startExternalFileMonitoring() {
        guard fileMonitor == nil else { return }
        let monitor = PhotoLibraryFileMonitor()
        do {
            try monitor.start(directory: PhotoStorage.shared.photosDirectory) { [weak self] in
                Task { @MainActor [weak self] in
                    self?.scheduleExternalFileAvailabilityRefresh()
                }
            }
            fileMonitor = monitor
            scheduleExternalFileAvailabilityRefresh(immediately: true)
        } catch {
            Logger.app.error("图库目录监控未启动: \(error.localizedDescription, privacy: .public)")
            // A failed monitor must not hide an existing external-file problem.
            scheduleExternalFileAvailabilityRefresh(immediately: true)
        }
    }

    func stopExternalFileMonitoring() {
        fileAvailabilityTask?.cancel()
        fileAvailabilityTask = nil
        fileMonitor?.stop()
        fileMonitor = nil
    }

    func isPhotoFileUnavailable(_ photo: Photo) -> Bool {
        unavailablePhotoIDs.contains(photo.id)
    }

    /// Uses the native open panel only for the user gesture. The chosen file is
    /// copied back into app-managed storage, preserving the library's ownership
    /// model instead of retaining a fragile external reference.
    func relinkUnavailablePhoto(_ photo: Photo) {
        guard isPhotoFileUnavailable(photo) else { return }
        let panel = NSOpenPanel()
        panel.message = "请选择该照片的原片"
        panel.prompt = "选择原片"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let sourceURL = panel.url else { return }

        Task { @MainActor [weak self] in
            await self?.replaceUnavailablePhoto(photo, with: sourceURL)
        }
    }

    private func scheduleExternalFileAvailabilityRefresh(immediately: Bool = false) {
        fileAvailabilityTask?.cancel()
        fileAvailabilityTask = Task { @MainActor [weak self] in
            if !immediately {
                try? await Task.sleep(for: .milliseconds(250))
            }
            guard !Task.isCancelled else { return }
            await self?.refreshExternalFileAvailability()
        }
    }

    private func refreshExternalFileAvailability() async {
        guard let modelContext else { return }
        let records: [(id: UUID, url: URL)]
        do {
            records = try modelContext.fetch(FetchDescriptor<Photo>()).map { ($0.id, $0.fileURL) }
        } catch {
            Logger.swiftData.error("无法扫描外部文件变更: \(error.localizedDescription, privacy: .public)")
            return
        }

        let results = await Task.detached(priority: .utility) {
            PhotoFileAvailabilityScanner.scan(records)
        }.value
        guard !Task.isCancelled else { return }

        let unavailable = Set(results.compactMap { result in
            result.state == .unavailable ? result.photoID : nil
        })
        let newlyUnavailable = unavailable.subtracting(unavailablePhotoIDs)
        let restored = unavailablePhotoIDs.subtracting(unavailable)
        unavailablePhotoIDs = unavailable

        for photoID in newlyUnavailable.union(restored) {
            if let photo = records.first(where: { $0.id == photoID }) {
                ThumbnailCache.shared.invalidate(url: photo.url)
            }
        }
        guard !newlyUnavailable.isEmpty else { return }
        enqueueToast(
            "发现 \(newlyUnavailable.count) 张原片不可用；文件未被自动移除，可在 Finder 检查后移到回收站。",
            type: .warning,
            duration: .long
        )
    }

    private func replaceUnavailablePhoto(_ photo: Photo, with sourceURL: URL) async {
        guard let modelContext else { return }
        let storage = PhotoStorage.shared
        let destination: URL
        do {
            destination = try storage.makeImportDestination(for: sourceURL)
        } catch {
            present(GalleryError.importFailed(filename: sourceURL.lastPathComponent))
            return
        }

        let journal: ImportOperationJournal
        do {
            journal = try ImportOperationJournal(storage: storage)
            try await journal.recordPlannedDestination(destination)
            try storage.copyImportFile(from: sourceURL, to: destination)
        } catch {
            try? storage.delete(photoURL: destination)
            present(GalleryError.importFailed(filename: sourceURL.lastPathComponent))
            return
        }

        let previousURL = photo.fileURL
        let previousFilename = photo.filename
        photo.fileURL = destination
        photo.filename = sourceURL.lastPathComponent
        do {
            try modelContext.save()
        } catch {
            photo.fileURL = previousURL
            photo.filename = previousFilename
            try? storage.delete(photoURL: destination)
            try? await journal.complete()
            present(GalleryError.photoMetadataUpdateFailed(operation: .relink, underlying: error))
            return
        }

        // The metadata commit is now durable. If journal removal fails, retain
        // it for conservative startup recovery; never roll back committed data.
        do {
            try await journal.complete()
        } catch {
            Logger.app.error("重新定位原片后保留恢复日志: \(error.localizedDescription, privacy: .public)")
        }
        unavailablePhotoIDs.remove(photo.id)
        ThumbnailCache.shared.invalidate(url: previousURL)
        ThumbnailCache.shared.invalidate(url: destination)
        grid.refreshThumbnails(for: [photo.id])
        grid.invalidatePhotoData()
        enqueueToast("已重新定位原片", type: .success)
    }
}
