//
//  GridViewModel+Trash.swift
//  ImageGallery
//
//  Trash and recycle-bin operations for grid selection.
//

import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
    /// 在 visiblePhotos ∩ selectedIDs 上执行 trash 操作，返回处理数量给 caller 生成反馈。
    func performOnSelectedTrash(
        _ operation: (RecycleBinService, [Photo]) -> Bool
    ) -> Int {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty,
              let service = dependencies.services.recycleBinService(operation: .recycle) else { return 0 }
        // Operation string feeds GalleryError technical detail for diagnostics.
        guard operation(service, photos) else {
            invalidatePhotoData()
            return 0
        }
        let count = photos.count
        selection = .empty
        invalidatePhotoData()
        return count
    }

    /// 清空回收站
    func emptyTrash() async {
        let trashed = allPhotos.filter { $0.isInTrash }
        await startPermanentDeletion(trashed, operation: .purgeAll, successMessage: { result in
            result.cleanupErrors.isEmpty
                ? Copy.recycledBinEmptied(result.deletedCount)
                : Copy.recordsDeletedPendingCleanup(result.deletedCount)
        })
    }

    /// 从回收站恢复选中的 photo。
    func restoreSelectedFromTrash() {
        let photos = selectedPhotosInVisible.filter { $0.isInTrash }
        guard !photos.isEmpty,
              let service = dependencies.services.recycleBinService(operation: .restore) else { return }
        guard service.restore(photos) else {
            invalidatePhotoData()
            return
        }
        let count = photos.count
        selection = .empty
        invalidatePhotoData()
        let restoredPhotos = photos
        let undo: () -> Bool = { [weak self] in
            guard let self,
                  let service = self.dependencies.services.recycleBinService(operation: .recycle) else { return false }
            let recycled = service.recycle(restoredPhotos)
            self.invalidatePhotoData()
            return recycled
        }
        let redo: () -> Bool = { [weak self] in
            guard let self,
                  let service = self.dependencies.services.recycleBinService(operation: .restore) else { return false }
            let restored = service.restore(restoredPhotos)
            self.invalidatePhotoData()
            return restored
        }
        undoManager.registerUndoOnlyResult(
            description: Copy.undoRestore(count),
            undo: undo,
            redo: redo
        )
        let manager = undoManager
        dependencies.actions.enqueueToast(
            Copy.restoredShort(count),
            .success,
            .normal,
            { [weak manager] in manager?.undo() }
        )
    }

    /// 永久删除选中的 photo (硬删)。
    func permanentDeleteSelected() async {
        let photos = selectedPhotosInVisible.filter { $0.isInTrash }
        await startPermanentDeletion(photos, operation: .purge, successMessage: { result in
            result.cleanupErrors.isEmpty
                ? Copy.permanentlyDeleted(result.deletedCount)
                : Copy.recordsDeletedPendingCleanup(result.deletedCount)
        })
    }

    /// 每组重复 photo 保留最新一张，其余移到回收站。
    func keepNewestPerDuplicateGroup() {
        let toPurge = PhotoStats.duplicatesToPurge(in: allPhotos)
        guard !toPurge.isEmpty,
              let service = dependencies.services.recycleBinService(operation: .recycle) else { return }
        guard service.recycle(toPurge) else {
            invalidatePhotoData()
            return
        }
        let count = toPurge.count
        invalidatePhotoData()
        dependencies.actions.enqueueToast(Copy.movedDuplicates(count), .info, .normal, nil)
    }

    /// Merges useful metadata into the chosen keeper for each duplicate group,
    /// then moves the remaining copies to Recently Deleted in one transaction.
    @discardableResult
    func cleanDuplicateGroups(keeping keeperByHash: [String: UUID]) -> DuplicateCleanupService.Result? {
        guard let container = dependencies.state.library.modelContext()?.container else { return nil }
        do {
            let result = try DuplicateCleanupService.clean(keeping: keeperByHash, in: container)
            selection = .empty
            refreshRelationSnapshots()
            invalidatePhotoData()
            dependencies.actions.enqueueToast(
                Copy.duplicateCleanupComplete(result.recycledCount, merged: result.mergedFieldCount),
                .success,
                .normal,
                nil
            )
            return result
        } catch {
            dependencies.actions.presentError(GalleryError.recycleBinFailed(operation: .duplicateCleanup, underlying: error))
            invalidatePhotoData()
            return nil
        }
    }

    private func startPermanentDeletion(
        _ photos: [Photo],
        operation: RecycleBinOperation,
        successMessage: @escaping (PermanentDeletionTransaction.Success) -> String
    ) async {
        let photoIDs = Set(photos.map(\.id))
        guard !photos.isEmpty,
              permanentDeletionInFlightIDs.isDisjoint(with: photoIDs),
              let service = dependencies.services.recycleBinService(operation: operation) else { return }
        permanentDeletionInFlightIDs.formUnion(photoIDs)

        defer { permanentDeletionInFlightIDs.subtract(photoIDs) }
        guard let result = await service.purgeAll(photos) else {
            invalidatePhotoData()
            return
        }
        selection = .empty
        invalidatePhotoData()
        dependencies.actions.enqueueToast(
            successMessage(result),
            result.cleanupErrors.isEmpty ? .info : .warning,
            .normal,
            nil
        )
    }
}
