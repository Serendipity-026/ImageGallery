//
//  GridViewModel+Selection.swift
//  ImageGallery
//
//  Selection-derived state for current photo navigation and multi-select checks.
//

import Foundation
import SwiftUI

extension GridViewModel {
    /// Single selected photo and visible index, cached for repeated view reads.
    var resolvedSingle: (photo: Photo, visibleIndex: Int)? {
        let key = resolvedSingleCacheKey()
        if selectionCache.isResolvedSingleValid && key == selectionCache.resolvedSingleKey {
            return selectionCache.resolvedSingle
        }
        guard let id = selection.singleSelectedID,
              let idx = visiblePhotos.firstIndex(where: { $0.id == id }) else {
            selectionCache.resolvedSingle = nil
            selectionCache.resolvedSingleKey = key
            selectionCache.isResolvedSingleValid = true
            return nil
        }
        let result = (visiblePhotos[idx], idx)
        selectionCache.resolvedSingle = result
        selectionCache.resolvedSingleKey = key
        selectionCache.isResolvedSingleValid = true
        return result
    }

    /// Cache key combines selection and visible-photo inputs.
    private func resolvedSingleCacheKey() -> Int {
        var hasher = Hasher()
        hasher.combine(selection.singleSelectedID)
        hasher.combine(photoCache.visibleKey)
        hasher.combine(photoCache.isVisibleValid)
        return hasher.finalize()
    }

    var singleSelectedPhoto: Photo? { resolvedSingle?.photo }
    var currentIndex: Int { (resolvedSingle?.visibleIndex ?? -1) + 1 }
    /// Keyboard navigation keeps working after multi-select by using the last clicked item as its anchor.
    var navigationIndex: Int? {
        guard let id = selection.singleSelectedID ?? selection.lastSelectedID else { return nil }
        return visiblePhotos.firstIndex(where: { $0.id == id })
    }

    var canPrev: Bool {
        if let immersivePhotoID,
           let index = immersivePhotos.firstIndex(where: { $0.id == immersivePhotoID }) {
            return index > 0
        }
        guard let navigationIndex else { return false }
        return navigationIndex > 0
    }

    var canNext: Bool {
        if let immersivePhotoID,
           let index = immersivePhotos.firstIndex(where: { $0.id == immersivePhotoID }) {
            return index < immersivePhotos.count - 1
        }
        guard let navigationIndex else { return false }
        return navigationIndex < visiblePhotos.count - 1
    }
    var isMultiSelect: Bool { selection.isMultiSelect }
}
