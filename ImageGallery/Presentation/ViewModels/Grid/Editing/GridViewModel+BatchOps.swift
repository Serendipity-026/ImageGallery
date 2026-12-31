import SwiftUI
import os

extension GridViewModel {
    // MARK: - 批量 + Trash 操作

    /// 切换侧栏 section 时清选中。
    func clearSelectionOnFilterChange() {
        if !selection.isEmpty {
            selection = .empty
        }
    }

    /// 删除单张 = 移到回收站，并注册恢复 undo。
    func deleteSinglePhoto() {
        guard let photo = singleSelectedPhoto else { return }
        let count = performOnSelectedTrash({ svc, photos in svc.recycle(photos[0]) })
        guard count > 0 else { return }
        let capturedPhoto = photo
        let undo: () -> Bool = { [weak self] in
            guard let self,
                  let service = self.dependencies.services.recycleBinService(operation: .restore) else { return false }
            let restored = service.restore(capturedPhoto)
            self.invalidatePhotoData()
            return restored
        }
        let redo: () -> Bool = { [weak self] in
            guard let self,
                  let service = self.dependencies.services.recycleBinService(operation: .recycle) else { return false }
            let recycled = service.recycle(capturedPhoto)
            self.invalidatePhotoData()
            return recycled
        }
        // Toast 和 ⌘Z 必须通过同一个 manager 消费 entry，才能保持 redo 状态一致。
        undoManager.registerUndoOnlyResult(description: Copy.Batch.undoDeleteOne, affectedPhotoIDs: [photo.id], undo: undo, redo: redo)
        let undoAction = undoManager.undoActionForCurrentEntry()
        dependencies.actions.enqueueToast(
            Copy.Action.movedToRecycleBin(retentionDays: settings.trashRetentionDays),
            .info,
            .normal,
            undoAction
        )
    }

    /// 批量删除 = 移到回收站，并注册批量恢复 undo。
    func batchDelete() {
        // 提前 capture photos (performOnSelectedTrash 会清 selection)
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty else { return }
        let count = performOnSelectedTrash({ svc, photos in svc.recycle(photos) })
        guard count > 0 else { return }
        let capturedPhotos = photos
        let undo: () -> Bool = { [weak self] in
            guard let self,
                  let service = self.dependencies.services.recycleBinService(operation: .restore) else { return false }
            let restored = service.restore(capturedPhotos)
            self.invalidatePhotoData()
            if restored {
                self.dependencies.actions.enqueueToast(Copy.Batch.toastRestored(capturedPhotos.count), .success, .normal, nil)
            }
            return restored
        }
        let redo: () -> Bool = { [weak self] in
            guard let self,
                  let service = self.dependencies.services.recycleBinService(operation: .recycle) else { return false }
            let recycled = service.recycle(capturedPhotos)
            self.invalidatePhotoData()
            return recycled
        }
        // Toast 和 ⌘Z 必须通过同一个 manager 消费 entry，才能保持 redo 状态一致。
        undoManager.registerUndoOnlyResult(description: Copy.Batch.undoDeleteMany(count), affectedPhotoIDs: Set(photos.map(\.id)), undo: undo, redo: redo)
        let undoAction = undoManager.undoActionForCurrentEntry()
        dependencies.actions.enqueueToast(
            Copy.Batch.toastMovedToRecycleBinCount(count),
            .info,
            .normal,
            undoAction
        )
    }

}
