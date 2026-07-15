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
        NotificationCenter.default.post(name: .gridModelDidChange, object: nil)
        let capturedPhoto = photo
        let undo: () -> Bool = { [weak self] in
            guard let self, let modelContext = self.core?.modelContext else { return false }
            let restored = RecycleBinService(
                storage: .shared,
                modelContext: modelContext,
                onError: { [weak self] error in
                    self?.core?.present(GalleryError.recycleBinFailed(operation: "restore", underlying: error))
                }
            ).restore(capturedPhoto)
            self.invalidatePhotoData()
            return restored
        }
        let redo: () -> Bool = { [weak self] in
            guard let self, let modelContext = self.core?.modelContext else { return false }
            let recycled = RecycleBinService(
                storage: .shared,
                modelContext: modelContext,
                onError: { [weak self] error in
                    self?.core?.present(GalleryError.recycleBinFailed(operation: "recycle", underlying: error))
                }
            ).recycle(capturedPhoto)
            self.invalidatePhotoData()
            return recycled
        }
        // Toast 和 ⌘Z 必须通过同一个 manager 消费 entry，才能保持 redo 状态一致。
        undoManager.registerUndoOnlyResult(description: Copy.undoDeleteOne, undo: undo, redo: redo)
        let manager = undoManager
        enqueueToastHandler(
            Copy.movedToRecycleBin(1, retentionDays: settings.trashRetentionDays),
            .info,
            .normal,
            { [weak manager] in manager?.undo() }
        )
    }

    /// 批量删除 = 移到回收站，并注册批量恢复 undo。
    func batchDelete() {
        // 提前 capture photos (performOnSelectedTrash 会清 selection)
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty else { return }
        let count = performOnSelectedTrash({ svc, photos in svc.recycle(photos) })
        guard count > 0 else { return }
        NotificationCenter.default.post(name: .gridModelDidChange, object: nil)
        let capturedPhotos = photos
        let undo: () -> Bool = { [weak self] in
            guard let self, let modelContext = self.core?.modelContext else { return false }
            let restored = RecycleBinService(
                storage: .shared,
                modelContext: modelContext,
                onError: { [weak self] error in
                    self?.core?.present(GalleryError.recycleBinFailed(operation: "restore", underlying: error))
                }
            ).restore(capturedPhotos)
            self.invalidatePhotoData()
            if restored {
                self.enqueueToastHandler(Copy.toastRestored(capturedPhotos.count), .success, .normal, nil)
            }
            return restored
        }
        let redo: () -> Bool = { [weak self] in
            guard let self, let modelContext = self.core?.modelContext else { return false }
            let recycled = RecycleBinService(
                storage: .shared,
                modelContext: modelContext,
                onError: { [weak self] error in
                    self?.core?.present(GalleryError.recycleBinFailed(operation: "recycle", underlying: error))
                }
            ).recycle(capturedPhotos)
            self.invalidatePhotoData()
            return recycled
        }
        // Toast 和 ⌘Z 必须通过同一个 manager 消费 entry，才能保持 redo 状态一致。
        undoManager.registerUndoOnlyResult(description: Copy.undoDeleteMany(count), undo: undo, redo: redo)
        let manager = undoManager
        enqueueToastHandler(
            Copy.toastMovedToRecycleBinCount(count),
            .info,
            .normal,
            { [weak manager] in manager?.undo() }
        )
    }

    /// 批量移动到文件夹，并注册可撤销操作。
    func batchMove(to folder: Folder?) {
        let photosToMove = selectedPhotosInVisible
        guard !photosToMove.isEmpty, let modelContext = core?.modelContext else { return }
        let oldFolders = photosToMove.map { $0.folder }
        let count = photosToMove.count
        let folderName = folder?.name ?? Copy.folderNameUnfiledFallback

        // Coalesce rapid consecutive move operations into one undo step.
        undoManager.registerAction(
            description: Copy.undoMoveToFolder(count, folderName: folderName),
            action: { [weak self] in
                for photo in photosToMove {
                    photo.folder = folder
                }
                self?.invalidatePhotoData()
                modelContext.saveWithLog { [weak self] error in
                    self?.core?.present(GalleryError.photoFolderMoveFailed(
                        operation: .assign,
                        folderName: folder?.name ?? Copy.folderNameUnfiledFallback,
                        underlying: error
                    ))
                }
                self?.selection = .empty
            },
            undo: { [weak self] in
                for (photo, oldFolder) in zip(photosToMove, oldFolders) {
                    photo.folder = oldFolder
                }
                self?.invalidatePhotoData()
                modelContext.saveWithLog { [weak self] error in
                    self?.core?.present(GalleryError.photoFolderMoveFailed(
                        operation: .assign,
                        folderName: nil,
                        underlying: error
                    ))
                }
                _ = self  // 强引用 self 进闭包, 防止 self 释放时 undo 操作失败
            },
            coalesceId: "move"
        )
    }

}
