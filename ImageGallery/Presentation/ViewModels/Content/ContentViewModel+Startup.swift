//
//  ContentViewModel+Startup.swift
//  ImageGallery
//
//  Startup hooks for storage checks, URL handoff, and legacy migration warnings.
//

import os
import Foundation
import SwiftUI
import SwiftData

extension ContentViewModel {
    /// Checks that the app storage directory is writable.
    func checkStorage() {
        if photoStorage.verifyStorage() {
            storageErrorMessage = nil
        } else {
            present(GalleryError.storageUnavailable)
        }
    }

    /// Consumes a one-shot typed request written by URL or AppleScript handlers.
    func consumePendingPhotoId() {
        guard let request = PendingPhotoOpenRequestStore.consume() else { return }
        switch request {
        case .photoID(let photoID):
            if let photo = grid.allPhotos.first(where: { $0.id == photoID }) {
                grid.selection = grid.selection.selectingSingle(photo.id)
                Logger.app.info("Consumed pending photo ID \(photoID, privacy: .public)")
            } else {
                enqueueToast(Copy.Action.pendingPhotoNotFound, type: .warning)
                Logger.app.warning("Pending photo ID not found: \(photoID, privacy: .public)")
            }
        case .managedFileURL(let url):
            if !grid.openRecentPhoto(at: url) {
                enqueueToast(Copy.Action.pendingPhotoNotFound, type: .warning)
                Logger.app.warning("Pending managed file URL not found")
            }
        }
    }

    /// Shows a one-shot warning when a legacy import location could not be migrated.
    func checkLegacyMigrationFailed() {
        if settings.legacyMigrationFailed {
            settings.legacyMigrationFailed = false
            enqueueToast(Copy.Feedback.legacyImportLocationMigrationFailed, type: .warning, duration: .long, undoAction: nil)
        }
    }
}
