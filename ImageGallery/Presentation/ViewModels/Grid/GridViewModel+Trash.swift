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
        _ operation: (RecycleBinService, [Photo]) -> Void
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
        operation(service, photos)
        let count = photos.count
        selection = .empty
        return count
    }

    /// 清空回收站
    func emptyTrash() {
        let trashed = allPhotos.filter { $0.isInTrash }
        guard !trashed.isEmpty, let modelContext = core?.modelContext else { return }
        // Operation string feeds GalleryError technical detail for diagnostics.
        RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] error in
                self?.core?.present(GalleryError.recycleBinFailed(operation: "purgeAll", underlying: error))
            }
        ).purgeAll(trashed)
        let count = trashed.count
        selection = .empty
        enqueueToastHandler("已清空回收站（\(count) 张）", .info, .normal, nil)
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
        for photo in photos {
            service.restore(photo)
        }
        let count = photos.count
        selection = .empty
        enqueueToastHandler("已恢复 \(count) 张", .success, .normal, nil)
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
        for photo in photos {
            service.purge(photo)
        }
        let count = photos.count
        selection = .empty
        enqueueToastHandler("已永久删除 \(count) 张", .info, .normal, nil)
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
        for photo in toPurge {
            service.recycle(photo)
        }
        let count = toPurge.count
        enqueueToastHandler("已移到回收站 \(count) 张重复", .info, .normal, nil)
    }
}
