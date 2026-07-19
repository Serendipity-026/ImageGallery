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
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return 0 }
        // Operation string feeds GalleryError technical detail for diagnostics.
        let service = RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] error in
                self?.core?.present(GalleryError.recycleBinFailed(operation: "recycle", underlying: error))
            }
        )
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
    func emptyTrash() {
        let trashed = allPhotos.filter { $0.isInTrash }
        guard !trashed.isEmpty, let modelContext = core?.modelContext else { return }
        // Operation string feeds GalleryError technical detail for diagnostics.
        let service = RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] error in
                self?.core?.present(GalleryError.recycleBinFailed(operation: "purgeAll", underlying: error))
            }
        )
        guard let result = service.purgeAll(trashed) else {
            invalidatePhotoData()
            return
        }
        let count = result.deletedCount
        selection = .empty
        invalidatePhotoData()
        let message = result.cleanupErrors.isEmpty
            ? Copy.recycledBinEmptied(count)
            : Copy.recordsDeletedPendingCleanup(count)
        enqueueToastHandler(message, result.cleanupErrors.isEmpty ? .info : .warning, .normal, nil)
    }

    /// 从回收站恢复选中的 photo。
    func restoreSelectedFromTrash() {
        let photos = selectedPhotosInVisible.filter { $0.isInTrash }
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return }
        let service = RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] error in
                self?.core?.present(GalleryError.recycleBinFailed(operation: "restore", underlying: error))
            }
        )
        guard service.restore(photos) else {
            invalidatePhotoData()
            return
        }
        let count = photos.count
        selection = .empty
        invalidatePhotoData()
        enqueueToastHandler(Copy.restoredShort(count), .success, .normal, nil)
    }

    /// 永久删除选中的 photo (硬删)。
    func permanentDeleteSelected() {
        let photos = selectedPhotosInVisible.filter { $0.isInTrash }
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return }
        let service = RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] error in
                self?.core?.present(GalleryError.recycleBinFailed(operation: "purge", underlying: error))
            }
        )
        guard let result = service.purgeAll(photos) else {
            invalidatePhotoData()
            return
        }
        let count = result.deletedCount
        selection = .empty
        invalidatePhotoData()
        let message = result.cleanupErrors.isEmpty
            ? Copy.permanentlyDeleted(count)
            : Copy.recordsDeletedPendingCleanup(count)
        enqueueToastHandler(message, result.cleanupErrors.isEmpty ? .info : .warning, .normal, nil)
    }

    /// 每组重复 photo 保留最新一张，其余移到回收站。
    func keepNewestPerDuplicateGroup() {
        let toPurge = PhotoStats.duplicatesToPurge(in: allPhotos)
        guard !toPurge.isEmpty, let modelContext = core?.modelContext else { return }
        let service = RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] error in
                self?.core?.present(GalleryError.recycleBinFailed(operation: "recycle", underlying: error))
            }
        )
        guard service.recycle(toPurge) else {
            invalidatePhotoData()
            return
        }
        let count = toPurge.count
        invalidatePhotoData()
        enqueueToastHandler(Copy.movedDuplicates(count), .info, .normal, nil)
    }
}
