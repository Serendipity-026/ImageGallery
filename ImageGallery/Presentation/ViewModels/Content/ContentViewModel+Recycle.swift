//
//  ContentViewModel+Recycle.swift
//  ImageGallery
//
//  Recycle-bin operations owned by the main content model.
//

import Foundation
import SwiftUI
import SwiftData

extension ContentViewModel {
    // Deletes the current immersive photo without depending on grid selection state.
    func immersiveDelete(photo: Photo) {
        guard let modelContext else { return }
        let service = RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] err in
                self?.present(GalleryError.recycleBinFailed(operation: "recycle", underlying: err))
            }
        )
        service.recycle(photo)
        // Recycle failure rolls trashedAt back to nil; skip success toast and undo in that case.
        guard photo.trashedAt != nil else { return }
        let capturedPhoto = photo
        let undo: () -> Void = { [weak self] in
            guard let self else { return }
            guard let modelContext = self.modelContext else { return }
            RecycleBinService(storage: .shared, modelContext: modelContext).restore(capturedPhoto)
        }
        undoManager.registerUndoOnly(description: Copy.undoDeleteOne, undo: undo)
        enqueueToast(
            Copy.movedToRecycleBin(1, retentionDays: settings.trashRetentionDays),
            type: .info,
            duration: .normal,
            undoAction: undo
        )
    }

    /// Cleans expired recycle-bin items during startup.
    func purgeExpiredTrashOnStartup() {
        let days = TrashRetentionDays(rawValue: settings.trashRetentionDays) ?? .defaultValue
        guard let modelContext else { return }
        let service = RecycleBinService(storage: .shared, modelContext: modelContext)
        service.purgeExpired(retentionDays: days.rawValue)
    }
}
