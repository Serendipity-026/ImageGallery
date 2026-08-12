//
//  ContentViewModel+FileRelinking.swift
//  ImageGallery
//

import Foundation
import AppKit
import SwiftData
import os
import UniformTypeIdentifiers

extension ContentViewModel {
    /// Copies the replacement into app-managed storage, preserving library
    /// ownership instead of retaining a fragile external reference.
    func relinkUnavailablePhoto(_ photo: Photo) {
        guard isPhotoFileUnavailable(photo) else { return }
        let panel = NSOpenPanel()
        panel.message = Copy.relinkPanelMessage
        panel.prompt = Copy.relinkPanelPrompt
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK, let sourceURL = panel.url else { return }

        Task { @MainActor [weak self] in
            await self?.replaceUnavailablePhoto(photo, with: sourceURL)
        }
    }

    private func replaceUnavailablePhoto(_ photo: Photo, with sourceURL: URL) async {
        guard let modelContext else { return }
        let storage = photoStorage
        do {
            _ = try ImageContentValidator.validate(
                at: sourceURL,
                supportedExtensions: ImageImporter.supportedImageExtensions
            )
        } catch {
            present(GalleryError.importFailed(filename: sourceURL.lastPathComponent))
            return
        }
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

        do {
            try await journal.complete()
        } catch {
            Logger.app.error("重新定位原片后保留恢复日志: \(error.localizedDescription, privacy: .private)")
        }
        unavailablePhotoIDs.remove(photo.id)
        ThumbnailCache.shared.invalidate(url: previousURL)
        ThumbnailCache.shared.invalidate(url: destination)
        grid.refreshThumbnails(for: [photo.id])
        grid.invalidatePhotoData()
        enqueueToast(Copy.relinkSucceeded, type: .success)
    }
}
