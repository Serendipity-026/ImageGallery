//
//  GridViewModel+Trash.swift
//  ImageGallery
//
//  V6.139.5: 抽 回收站 (performOnSelectedTrash + emptyTrash) → GridViewModel+Trash.swift
//    抽 1 段 (L16-L61, 46 行) — 回收站业务
//    含: performOnSelectedTrash (V5.13 注入 onError / V6.29.1 不显示 toast) + emptyTrash
//    V6.161 (C21 错误处理统一): 改走 present(GalleryError.recycleBinFailed) 替代 inline 文案
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - GridViewModel (主 file + 跨 file extension) — 2 func 是 GridViewModel 成员
//    - selectedPhotosInVisible (GridViewModel) — performOnSelectedTrash 取选中 photo
//    - allPhotos (GridViewModel) — emptyTrash 取所有 trash
//    - RecycleBinService (Service layer) — 2 func 调
//    - GalleryError.recycleBinFailed (主 file) — 错误 toast 收口
//    - core?.modelContext (GridViewModel) — SwiftData 持久化
//    - enqueueToastHandler (GridViewModel) — emptyTrash 成功 toast
//

import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
    /// 在 visiblePhotos ∩ selectedIDs 上执行 trash 操作
    /// V5.13: 注入 onError
    /// V6.29.1: 不显示 toast, 由 caller 自己决定 (e.g. batchDelete 走 undo toast, permanentDeleteSelected 走普通 toast)
    ///   返回操作的照片数 (caller 用来生成 toast message / undo description)
    /// V6.185.3 (P2 polish): 删 @discardableResult — caller 实际用返回值 (let count = ...),
    ///   跟 V6.185.3 静态扫报 discardable_result_let_assign 一致, 修范式冲突
    func performOnSelectedTrash(
        _ operation: (RecycleBinService, [Photo]) -> Void
    ) -> Int {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return 0 }
        // V6.161 (C21 错误处理统一): 改走 present(GalleryError.recycleBinFailed) 替代 enqueueToastHandler
        //   旧 V6.95.0: 走 Copy.recycleBinOperationFailed(error.localizedDescription) 拼文案
        //   新: present(_:) 收口 1 行, .transient severity → enqueueToast, 走 GalleryError.userMessage
        //   operation 字符串 (e.g. "recycle" / "restore") 走 technicalDetail, 便于 log 定位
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
        // V6.161 (C21 错误处理统一): 改走 present(GalleryError.recycleBinFailed) 替代 inline 文案
        //   旧 V6.95.0: inline "清空回收站失败：\(error.localizedDescription)" 拼文案 (丢 i18n)
        //   新: present(_:) 走 GalleryError.recycleBinFailed → Copy.recycleBinOperationFailed (i18n)
        //   operation: "purgeAll" 让 technicalDetail 包含具体操作, 便于 log 定位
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

    /// V6.166.13: 从回收站恢复选中的 photo — 测试 ContentViewModelRecycleBinTests 期望
    ///   行为: 把 selectedPhotosInVisible 中 trashed 的 photo trashedAt 设 nil
    ///   类似 batchDelete 但操作 restore 而非 recycle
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

    /// V6.166.13: 永久删除选中的 photo (硬删) — 测试 ContentViewModelRecycleBinTests 期望
    ///   行为: 走 RecycleBinService.purge (从 context + filesystem 都删)
    ///   类似 emptyTrash 但只针对选中的 photo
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

    /// V6.166.13: 每组重复 photo 保留最新一张, 其余移到回收站 — 测试期望
    ///   行为: 走 PhotoStats.duplicatesToPurge 拿到可清理列表, 全部 recycle
    ///   找不到 duplicate group → no-op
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
