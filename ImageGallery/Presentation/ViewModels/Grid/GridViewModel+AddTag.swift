//
//  GridViewModel+AddTag.swift
//  ImageGallery
//
//  V6.139.3: 抽 批量加 tag (batchAddTag) → GridViewModel+AddTag.swift
//    抽 1 段 (L14-L51, 38 行) — V6.95.53 (V-8 P2) AppleScript "add tag" 复用
//    跟 batchSetRating 同样 pattern: selectedPhotosInVisible + core.modelContext + saveWithLog
//    tag 不存在 → 先创建 (跟 Finder/Photos 真版范式一致)
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - GridViewModel (主 file + 跨 file extension) — batchAddTag 是 GridViewModel 成员
//    - selectedPhotosInVisible (GridViewModel) — 取选中 photo
//    - core?.modelContext (GridViewModel) — SwiftData 持久化
//    - Tag (SwiftData @Model) — 不存在则先建
//    - AppleScriptCommands+AddTag.swift (V6.138.7) — 跨调用方 (AppleScript add tag 桥接)
//

import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
    /// V6.95.53 (V-8 P2): AppleScript "add tag" — 给当前选中的 photo 加一个 tag
    ///   跟 batchSetRating 同样 pattern: selectedPhotosInVisible + core.modelContext + saveWithLog
    ///   tag 不存在 → 先创建 (跟 Finder/Photos 真版范式一致)
    ///   失败: 无选中 / modelContext nil → return 0
    ///   返回: 加了 tag 的 photo 数
    @discardableResult
    func batchAddTag(_ name: String) -> Int {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return 0 }
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return 0 }

        // 1) 查或建 tag (跟 existing tag 系统走 case-insensitive 匹配)
        let tag: Tag
        if let existing = allTags.first(where: { $0.name.lowercased() == trimmed.lowercased() }) {
            tag = existing
        } else {
            tag = Tag(name: trimmed)
            modelContext.insert(tag)
            // 同步 allTags 缓存 (后续 .first(where:) 调用能查到)
            allTags.append(tag)
        }

        // 2) 给每张选中的 photo 加 tag (去重, 避免重复加)
        var addedCount = 0
        for photo in photos where !photo.tags.contains(where: { $0.id == tag.id }) {
            photo.tags.append(tag)
            addedCount += 1
        }

        if addedCount > 0 {
            // V6.367 (P2 #2 修复 #6): 跟 batchSetRating 同范式 — 修正 enqueueToastHandler 散点
            //   之前 V6.95.53: 走 enqueueToastHandler("批量加 tag 失败", ...) 散点 (丢 i18n 丢 Error type)
            //   修正: 走 C21 错误处理统一, .transient severity → 5s toast 走 GalleryError.userMessage
            //   范式: 跟 folderOperationFailed/tagOperationFailed/smartFolderOperationFailed/photoMetadataUpdateFailed(setRating) 一致
            modelContext.saveWithLog(onError: { [weak self] error in
                self?.core?.present(GalleryError.photoMetadataUpdateFailed(operation: .addTag, underlying: error))
            })
            Logger.app.info("V6.95.53: batchAddTag \(trimmed, privacy: .public) -> \(addedCount) 张")
        }
        return addedCount
    }

    /// V6.166.13: batchAddTag(_ tag: Tag) 重载 — 测试 ContentViewModelBatchTests 期望接 Tag 实例
    ///   场景: tag 已通过 context.insert + save 持久化, 不需要查/建
    ///   等价于 batchAddTag(tag.name) 但跳过查/建步骤, 直接给选中的 photo 加 tag
    @discardableResult
    func batchAddTag(_ tag: Tag) -> Int {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return 0 }
        var addedCount = 0
        for photo in photos where !photo.tags.contains(where: { $0.id == tag.id }) {
            photo.tags.append(tag)
            addedCount += 1
        }
        if addedCount > 0 {
            modelContext.saveWithLog(onError: { [weak self] error in
                self?.core?.present(GalleryError.photoMetadataUpdateFailed(operation: .addTag, underlying: error))
            })
            Logger.app.info("V6.166.13: batchAddTag \(tag.name, privacy: .public) -> \(addedCount) 张")
        }
        return addedCount
    }
}
