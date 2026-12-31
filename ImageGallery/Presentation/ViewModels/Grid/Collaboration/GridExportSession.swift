//
//  GridExportSession.swift
//  ImageGallery
//
//  Owns one batch export: the progress driving the banner and the background
//  copy task. GridViewModel only resolves the selection and presents the
//  destination panel, then hands the work to this session.
//

import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class GridExportSession {
    /// Non-nil while a batch export is running; drives the progress banner.
    var progress: ExportProgress?
    @ObservationIgnored private var task: Task<Void, Never>?

    /// A session accepts a new batch only after the previous task finished.
    var isRunning: Bool { task != nil }

    /// Cancels the active batch. Copies already started finish; pending ones stop.
    func cancel() {
        task?.cancel()
        progress?.isCancelling = true
    }

    /// Starts copying `photos` into `destination` and streams progress back.
    func start(
        photos: [Photo],
        destination: URL,
        actions: GridViewModel.Dependencies.Actions
    ) {
        progress = ExportProgress(total: photos.count)
        task = Task { @MainActor [weak self] in
            await self?.performExport(photos: photos, destination: destination, actions: actions)
        }
    }

    /// Background copy loop. The main actor yields at every `await` while
    /// `copyItem` runs on a detached utility task, so large exports never
    /// freeze the window.
    private func performExport(
        photos: [Photo],
        destination: URL,
        actions: GridViewModel.Dependencies.Actions
    ) async {
        defer {
            progress = nil
            task = nil
        }
        var successCount = 0
        var failureCount = 0
        for (index, photo) in photos.enumerated() {
            guard !Task.isCancelled else { return }
            progress?.current = index + 1
            progress?.currentFilename = photo.filename
            do {
                try await Self.copyOne(
                    fileURL: photo.fileURL,
                    filename: photo.filename,
                    destination: destination
                )
                successCount += 1
                progress?.successCount = successCount
            } catch is CancellationError {
                return
            } catch {
                failureCount += 1
                progress?.failureCount = failureCount
                actions.presentError(GalleryError.exportFailed(filename: photo.filename))
            }
        }
        if successCount > 0 {
            actions.enqueueToastAction(
                Copy.Action.exported(successCount),
                .success,
                .normal,
                ToastAction(
                    title: Copy.Navigation.revealInFinder,
                    accessibilityIdentifier: "toastRevealExportDestination",
                    handler: { NSWorkspace.shared.activateFileViewerSelecting([destination]) }
                )
            )
        }
    }

    /// Copies one file on a detached utility task. `FileManager.copyItem` is
    /// synchronous and blocking, so it must not run on the main actor.
    private nonisolated static func copyOne(
        fileURL: URL,
        filename: String,
        destination: URL
    ) async throws {
        try await Task.detached(priority: .utility) { () throws -> Void in
            let destURL = destination.appendingPathComponent(filename)
            if FileManager.default.fileExists(atPath: destURL.path) {
                let unique = Self.uniqueDestinationForBatchExport(for: destURL)
                try FileManager.default.copyItem(at: fileURL, to: unique)
            } else {
                try FileManager.default.copyItem(at: fileURL, to: destURL)
            }
        }.value
    }

    /// Avoids filename collisions while exporting (pure function, safe off the main actor).
    nonisolated static func uniqueDestinationForBatchExport(for url: URL) -> URL {
        let dir = url.deletingLastPathComponent()
        let baseName = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        var counter = 1
        while true {
            let newName = ext.isEmpty ? "\(baseName)_\(counter)" : "\(baseName)_\(counter).\(ext)"
            let candidate = dir.appendingPathComponent(newName)
            if !FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
            counter += 1
        }
    }
}
