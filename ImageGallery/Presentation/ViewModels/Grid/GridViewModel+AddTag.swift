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
    /// Applies a tag membership choice to the complete current selection.
    /// This is deliberately transactional: a failed save restores every
    /// relationship and does not publish an undo entry.
    @discardableResult
    func batchSetTagMembership(_ tag: Tag, shouldContain: Bool) -> Bool {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let context = dependencies.state.library.modelContext() else { return false }
        let previousMembership = photos.map { photo in
            photo.tags.contains(where: { $0.id == tag.id })
        }
        guard previousMembership.contains(where: { $0 != shouldContain }) else { return true }

        func apply(_ membership: [Bool]) {
            for (photo, shouldHaveTag) in zip(photos, membership) {
                let hasTag = photo.tags.contains(where: { $0.id == tag.id })
                if shouldHaveTag, !hasTag {
                    photo.tags.append(tag)
                } else if !shouldHaveTag, hasTag {
                    photo.tags.removeAll { $0.id == tag.id }
                }
            }
        }

        let editedMembership = Array(repeating: shouldContain, count: photos.count)
        apply(editedMembership)
        guard context.saveWithLog(onError: { [weak self] error in
            self?.dependencies.actions.presentError(
                GalleryError.photoMetadataUpdateFailed(operation: .addTag, underlying: error)
            )
        }) else {
            apply(previousMembership)
            return false
        }
        invalidatePhotoData()

        let description = shouldContain ? Copy.undoAddTag(tag.name) : Copy.undoRemoveTag(tag.name)
        undoManager.registerUndoOnlyResult(
            description: description,
            undo: { [weak self] in
                guard let self, let context = self.dependencies.state.library.modelContext() else { return false }
                apply(previousMembership)
                guard context.saveWithLog() else {
                    apply(editedMembership)
                    return false
                }
                self.invalidatePhotoData()
                return true
            },
            redo: { [weak self] in
                guard let self, let context = self.dependencies.state.library.modelContext() else { return false }
                apply(editedMembership)
                guard context.saveWithLog() else {
                    apply(previousMembership)
                    return false
                }
                self.invalidatePhotoData()
                return true
            }
        )
        guard photos.count > 1 else { return true }
        let manager = undoManager
        dependencies.actions.enqueueToast(
            description,
            .success,
            .normal,
            { [weak manager] in manager?.undo() },
            coalescingKey: "batch.tagMembership:\(tag.id)"
        )
        return true
    }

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
            Logger.app.info("batchAddTag \(trimmed, privacy: .private) -> \(addedCount) 张")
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
            Logger.app.info("batchAddTag \(tag.name, privacy: .private) -> \(addedCount) 张")
        }
        return addedCount
    }
}
