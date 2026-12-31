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

        Task { @MainActor [weak self] in
            await self?.replaceUnavailablePhoto(photo, with: sourceURL)
        }
    }

    private func replaceUnavailablePhoto(_ photo: Photo, with sourceURL: URL) async {
        guard let modelContext else { return }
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
                storage: photoStorage, container: modelContext.container,
                preferredTimeSource: DefaultTimeSource(rawValue: settings.defaultTimeSource) ?? .defaultValue,
                readsEXIF: settings.readEXIF,
                didCommit: { result in
                    result.publish(to: photo)
                    self.grid.refreshRelationSnapshots()
                    self.unavailablePhotoIDs.remove(photo.id)
                    ThumbnailCache.shared.invalidate(url: previousURL)
                    ThumbnailCache.shared.invalidate(url: result.identity.url)
                    PhotoEXIFReader.clearCache()
                    self.grid.refreshThumbnails(for: [photo.id])
                    self.grid.invalidatePhotoData()
                }
            )
            guard photo.fileURL.standardizedFileURL.path == result.identity.url.standardizedFileURL.path else { return }
            enqueueToast(Copy.Action.relinkSucceeded, type: .success)
        } catch is CancellationError {
            return
        } catch {
            present(GalleryError.photoMetadataUpdateFailed(operation: .relink, underlying: error))
        }
    }
}
