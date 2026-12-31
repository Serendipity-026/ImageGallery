//
//  GridViewModel+AddTag.swift
//  ImageGallery
//
//  Batch tag operations for selected photos.
//

import Foundation
import SwiftUI
import SwiftData

extension GridViewModel {
    /// Applies a tag membership choice to the complete current selection.
    /// This is deliberately transactional: a failed save restores every
    /// relationship and does not publish an undo entry.
    @discardableResult
    func batchSetTagMembership(_ tag: Tag, shouldContain: Bool) -> Bool {
        setTagMembership(for: selectedPhotosInVisible, tag: tag, shouldContain: shouldContain)
    }

    @discardableResult
    func setTagMembership(for candidates: [Photo], tag: Tag, shouldContain: Bool) -> Bool {
        guard !candidates.isEmpty, let context = dependencies.state.library.modelContext() else { return false }
        let photos = candidates.filter { photo in
            photo.tags.contains(where: { $0.id == tag.id }) != shouldContain
        }
        guard !photos.isEmpty else { return true }
        let previousMembership = Array(repeating: !shouldContain, count: photos.count)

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
        reconcileSelectionToVisiblePhotos()

        let description = shouldContain ? Copy.Detail.undoAddTag(tag.name) : Copy.Detail.undoRemoveTag(tag.name)
        undoManager.registerUndoOnlyResult(
            description: description,
            affectedPhotoIDs: Set(photos.map(\.id)),
            undo: { [weak self] in
                guard let self, let context = self.dependencies.state.library.modelContext() else { return false }
                apply(previousMembership)
                guard context.saveWithLog() else {
                    apply(editedMembership)
                    return false
                }
                self.invalidatePhotoData()
                self.reconcileSelectionToVisiblePhotos()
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
                self.reconcileSelectionToVisiblePhotos()
                return true
            }
        )
        let undoAction = undoManager.undoActionForCurrentEntry()
        dependencies.actions.enqueueToast(
            Copy.Batch.toastTagMembership(photos.count, tagName: tag.name, isAdded: shouldContain),
            .success,
            .normal,
            undoAction,
            coalescingKey: "batch.tagMembership:\(tag.id)"
        )
        return true
    }

    @discardableResult
    func addDroppedPhotos(_ urls: [URL], tag: Tag) -> Bool {
        let photos = libraryPhotos(matchingDroppedFileURLs: urls)
        let actionablePhotos = photos.filter { photo in
            !photo.tags.contains(where: { $0.id == tag.id })
        }
        guard !actionablePhotos.isEmpty else { return false }
        return setTagMembership(for: actionablePhotos, tag: tag, shouldContain: true)
    }

    func actionableSelectedPhotoCount(forAdding tag: Tag) -> Int {
        selectedPhotosInVisible.count { photo in
            !photo.tags.contains(where: { $0.id == tag.id })
        }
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

        let addedCount = photos.count { photo in
            !photo.tags.contains(where: { $0.id == tag.id })
        }
        guard addedCount > 0 else { return 0 }
        return setTagMembership(for: photos, tag: tag, shouldContain: true) ? addedCount : 0
    }

    /// 给当前选中的 photo 加一个已存在的 tag。
    @discardableResult
    func batchAddTag(_ tag: Tag) -> Int {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty else { return 0 }
        let addedCount = photos.count { photo in
            !photo.tags.contains(where: { $0.id == tag.id })
        }
        guard addedCount > 0 else { return 0 }
        return setTagMembership(for: photos, tag: tag, shouldContain: true) ? addedCount : 0
    }
}
