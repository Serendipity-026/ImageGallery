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
        if resolvedSingleCacheValid && key == cachedResolvedSingleKey {
            return cachedResolvedSingle
        }
        guard let id = selection.singleSelectedID,
              let idx = visiblePhotos.firstIndex(where: { $0.id == id }) else {
            cachedResolvedSingle = nil
            cachedResolvedSingleKey = key
            resolvedSingleCacheValid = true
            return nil
        }
        let result = (visiblePhotos[idx], idx)
        cachedResolvedSingle = result
        cachedResolvedSingleKey = key
        resolvedSingleCacheValid = true
        return result
    }

    /// Cache key combines selection and visible-photo inputs.
    private func resolvedSingleCacheKey() -> Int {
        var hasher = Hasher()
        hasher.combine(selection.singleSelectedID)
        hasher.combine(cachedVisibleKey)
        hasher.combine(visibleCacheValid)
        return hasher.finalize()
    }

    var singleSelectedPhoto: Photo? { resolvedSingle?.photo }
    var currentIndex: Int { (resolvedSingle?.visibleIndex ?? -1) + 1 }
    var canPrev: Bool { currentIndex > 1 }
    var canNext: Bool { currentIndex > 0 && currentIndex < visiblePhotos.count }
    var isMultiSelect: Bool { selection.isMultiSelect }
}
