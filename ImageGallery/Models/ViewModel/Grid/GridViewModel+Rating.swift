//
//  GridViewModel+Rating.swift
//  ImageGallery
//
//  V6.139.2: 抽 批量评分 (batchSetRating) → GridViewModel+Rating.swift
//    抽 1 段 (L13-L39, 27 行) — V5.12 批量评分业务
//    V6.35.3: 加 undo + coalesceId="rate" — 1s 内连续评分合并 (Photos.app 行为)
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - GridViewModel (主 file + 跨 file extension) — batchSetRating 是 GridViewModel 成员
//    - selectedPhotosInVisible (GridViewModel) — 取选中 photo
//    - core?.modelContext (GridViewModel) — SwiftData 持久化
//    - undoManager (GridViewModel) — 单步撤销整批
//    - Copy.undoRate(rating) (i18n) — 撤销描述
//

import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
    /// V5.12: 批量评分
    /// V6.35.3: 加 undo + coalesceId="rate" — 1s 内连续评分合并 (Photos.app 行为)
    func batchSetRating(_ rating: Int) {
        let photosToRate = selectedPhotosInVisible
        guard !photosToRate.isEmpty, let modelContext = core?.modelContext else { return }
        // V6.35.3: capture 原 rating — undo 还原用
        let originalRatings = photosToRate.map { $0.rating }
        BatchSetRatingMath.applyRating(rating, count: photosToRate.count) { index, r in
            photosToRate[index].rating = r
        }
        // V6.367 (P2 #2 修真根因 #6): save 失败走 present(GalleryError.photoMetadataUpdateFailed) 修真根因
        //   之前 V6.35.3: 走 enqueueToastHandler("批量评分失败", ...) 散点 (丢 i18n 丢 Error type)
        //   修真根因: 走 C21 错误处理统一, .transient severity → 5s toast 走 GalleryError.userMessage
        //   范式: 跟 folderOperationFailed/tagOperationFailed/smartFolderOperationFailed 一致
        modelContext.saveWithLog(onError: { [weak self] error in
            self?.core?.present(GalleryError.photoMetadataUpdateFailed(operation: .setRating, underlying: error))
        })
        // V6.35.3: register undo (coalesceId="rate" — 1s 窗合并连续评分)
        let capturedPhotos = photosToRate
        let capturedOriginals = originalRatings
        let undo: () -> Void = { [weak self] in
            guard let self else { return }
            for (index, photo) in capturedPhotos.enumerated() where index < capturedOriginals.count {
                photo.rating = capturedOriginals[index]
            }
            if let modelContext = self.core?.modelContext {
                modelContext.saveWithLog { _ in }
            }
        }
        undoManager.registerUndoOnly(description: Copy.undoRate(rating), undo: undo, coalesceId: "rate")
    }
}
