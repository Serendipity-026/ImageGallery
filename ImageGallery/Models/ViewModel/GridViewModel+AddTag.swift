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
            modelContext.saveWithLog { [weak self] _ in
                self?.enqueueToastHandler("批量加 tag 失败", .error, .long, nil)
            }
            Logger.app.info("V6.95.53: batchAddTag \(trimmed, privacy: .public) -> \(addedCount) 张")
        }
        return addedCount
    }
}
