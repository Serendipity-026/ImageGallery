//
//  GridViewModel+AddTag.swift
//  ImageGallery
//
//  Batch tag operations for selected photos.
//

import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
    /// 给当前选中的 photo 加一个 tag；tag 不存在时先创建。
    @discardableResult
    func batchAddTag(_ name: String) -> Int {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return 0 }
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = dependencies.state.library.modelContext() else { return 0 }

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
            invalidatePhotoData()
            modelContext.saveWithLog(onError: { [weak self] error in
                self?.dependencies.actions.presentError(GalleryError.photoMetadataUpdateFailed(operation: .addTag, underlying: error))
            })
            Logger.app.info("batchAddTag \(trimmed, privacy: .public) -> \(addedCount) 张")
        }
        return addedCount
    }

    /// 给当前选中的 photo 加一个已存在的 tag。
    @discardableResult
    func batchAddTag(_ tag: Tag) -> Int {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = dependencies.state.library.modelContext() else { return 0 }
        var addedCount = 0
        for photo in photos where !photo.tags.contains(where: { $0.id == tag.id }) {
            photo.tags.append(tag)
            addedCount += 1
        }
        if addedCount > 0 {
            invalidatePhotoData()
            modelContext.saveWithLog(onError: { [weak self] error in
                self?.dependencies.actions.presentError(GalleryError.photoMetadataUpdateFailed(operation: .addTag, underlying: error))
            })
            Logger.app.info("batchAddTag \(tag.name, privacy: .public) -> \(addedCount) 张")
        }
        return addedCount
    }
}
