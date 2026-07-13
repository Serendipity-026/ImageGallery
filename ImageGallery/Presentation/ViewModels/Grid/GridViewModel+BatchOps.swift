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
        let undo: () -> Void = { [weak self] in
            guard let self else { return }
            guard let modelContext = self.core?.modelContext else { return }
            RecycleBinService(storage: .shared, modelContext: modelContext).restore(capturedPhoto)
        }
        // 同步: undoManager push + toast undoAction (⌘Z + 点 [撤销] 都能恢复)
        undoManager.registerUndoOnly(description: Copy.undoDeleteOne, undo: undo)
        enqueueToastHandler(
            Copy.movedToRecycleBin(1, retentionDays: settings.trashRetentionDays),
            .info,
            .normal,
            undo
        )
    }

    /// 批量删除 = 移到回收站，并注册批量恢复 undo。
    func batchDelete() {
        // 提前 capture photos (performOnSelectedTrash 会清 selection)
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty else { return }
        let count = performOnSelectedTrash({ svc, photos in photos.forEach { svc.recycle($0) } })
        guard count > 0 else { return }
        NotificationCenter.default.post(name: .gridModelDidChange, object: nil)
        let capturedPhotos = photos
        let undo: () -> Void = { [weak self] in
            guard let self else { return }
            guard let modelContext = self.core?.modelContext else { return }
            let service = RecycleBinService(storage: .shared, modelContext: modelContext)
            for photo in capturedPhotos {
                service.restore(photo)
            }
            self.enqueueToastHandler(Copy.toastRestored(capturedPhotos.count), .success, .normal, nil)
        }
        // 同步: undoManager push + toast undoAction
        undoManager.registerUndoOnly(description: Copy.undoDeleteMany(count), undo: undo)
        enqueueToastHandler(
            Copy.toastMovedToRecycleBinCount(count),
            .info,
            .normal,
            undo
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
