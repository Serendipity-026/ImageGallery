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
        guard service.recycle(photo) else { return }
        grid.invalidatePhotoData()
        let capturedPhoto = photo
        let undo: () -> Bool = { [weak self] in
            guard let self, let modelContext = self.modelContext else { return false }
            let restored = RecycleBinService(
                storage: .shared,
                modelContext: modelContext,
                onError: { [weak self] error in
                    self?.present(GalleryError.recycleBinFailed(operation: "restore", underlying: error))
                }
            ).restore(capturedPhoto)
            self.grid.invalidatePhotoData()
            return restored
        }
        let redo: () -> Bool = { [weak self] in
            guard let self, let modelContext = self.modelContext else { return false }
            let recycled = RecycleBinService(
                storage: .shared,
                modelContext: modelContext,
                onError: { [weak self] error in
                    self?.present(GalleryError.recycleBinFailed(operation: "recycle", underlying: error))
                }
            ).recycle(capturedPhoto)
            self.grid.invalidatePhotoData()
            return recycled
        }
        undoManager.registerUndoOnlyResult(description: Copy.undoDeleteOne, undo: undo, redo: redo)
        enqueueToast(
            Copy.movedToRecycleBin(1, retentionDays: settings.trashRetentionDays),
            type: .info,
            duration: .normal,
            // Toast 与 ⌘Z 走同一个 undo stack，避免恢复后仍显示可撤销。
            undoAction: { [weak self] in self?.undoManager.undo() }
        )
    }

    /// Cleans expired recycle-bin items during startup.
    func purgeExpiredTrashOnStartup() {
        let signpost = PerformanceSignposts.beginStartupRecyclePurge()
        defer { PerformanceSignposts.endStartupRecyclePurge(signpost) }
        let days = TrashRetentionDays(rawValue: settings.trashRetentionDays) ?? .defaultValue
        guard let modelContext else { return }
        let service = RecycleBinService(storage: .shared, modelContext: modelContext)
        service.purgeExpired(retentionDays: days.rawValue)
    }
}
