//
//  ContentViewModel+Recycle.swift
//  ImageGallery
//
//  Recycle-bin operations owned by the main content model.
//

import Foundation
import SwiftData
import SwiftUI

extension ContentViewModel {
    func makeRecycleBinService(operation: RecycleBinOperation) -> RecycleBinService? {
        guard let modelContext else { return nil }
        return RecycleBinService(
            storage: photoStorage,
            modelContext: modelContext,
            onError: { [weak self] error in
                self?.present(
                    GalleryError.recycleBinFailed(
                        operation: operation,
                        underlying: error
                    )
                )
            }
        )
    }

    // Deletes the current immersive photo without depending on grid selection state.
    func immersiveDelete(photo: Photo) {
        guard let service = makeRecycleBinService(operation: .recycle) else { return }
        guard service.recycle(photo) else { return }
        grid.invalidatePhotoData()
        let capturedPhoto = photo
        let undo: () -> Bool = { [weak self] in
            guard let self,
                let service = self.makeRecycleBinService(operation: .restore)
            else { return false }
            let restored = service.restore(capturedPhoto)
            self.grid.invalidatePhotoData()
            return restored
        }
        let redo: () -> Bool = { [weak self] in
            guard let self,
                let service = self.makeRecycleBinService(operation: .recycle)
            else { return false }
            let recycled = service.recycle(capturedPhoto)
            self.grid.invalidatePhotoData()
            return recycled
        }
        undoManager.registerUndoOnlyResult(
            description: Copy.Batch.undoDeleteOne, affectedPhotoIDs: [photo.id], undo: undo, redo: redo)
        enqueueToast(
            Copy.Action.movedToRecycleBin(retentionDays: settings.trashRetentionDays),
            type: .info,
            duration: .normal,
            // Toast and ⌘Z share the same undo stack, so a restored item is no longer shown as undoable.
            undoAction: undoManager.undoActionForCurrentEntry()
        )
    }

    /// Cleans expired recycle-bin items during startup.
    func purgeExpiredTrashOnStartup() {
        let signpost = PerformanceSignposts.beginStartupRecyclePurge()
        let days = TrashRetentionDays(rawValue: settings.trashRetentionDays) ?? .defaultValue
        guard let service = makeRecycleBinService(operation: .purgeExpired) else {
            PerformanceSignposts.endStartupRecyclePurge(signpost)
            return
        }
        Task { @MainActor [weak self] in
            defer { PerformanceSignposts.endStartupRecyclePurge(signpost) }
            if await service.purgeExpired(retentionDays: days.rawValue) > 0 {
                self?.grid.invalidatePhotoData()
            }
        }
    }
}
