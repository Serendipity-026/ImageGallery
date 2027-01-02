//
//  GridSelectionDerivation.swift
//  ImageGallery
//
//  Selection-derived state: visible selected photos, the resolved single
//  selection, and previous/next availability for keyboard and toolbar
//  navigation. Reach it through `grid.selectionDerivation`.
//

import Foundation
import SwiftUI

@MainActor
struct GridSelectionDerivation {
    let grid: GridViewModel

    /// Single selected photo and visible index, cached for repeated view reads.
    var resolvedSingle: (photo: Photo, visibleIndex: Int)? {
        let key = resolvedSingleCacheKey()
        if grid.selectionCache.isResolvedSingleValid && key == grid.selectionCache.resolvedSingleKey {
            return grid.selectionCache.resolvedSingle
        }
        guard let id = grid.selection.singleSelectedID,
              let idx = grid.visiblePhotos.firstIndex(where: { $0.id == id }) else {
            grid.selectionCache.resolvedSingle = nil
            grid.selectionCache.resolvedSingleKey = key
            grid.selectionCache.isResolvedSingleValid = true
            return nil
        }
        let result = (grid.visiblePhotos[idx], idx)
        grid.selectionCache.resolvedSingle = result
        grid.selectionCache.resolvedSingleKey = key
        grid.selectionCache.isResolvedSingleValid = true
        return result
    }

    /// Cache key combines grid.selection and visible-photo inputs.
    private func resolvedSingleCacheKey() -> Int {
        var hasher = Hasher()
        hasher.combine(grid.selection.singleSelectedID)
        hasher.combine(grid.photoCache.visibleKey)
        hasher.combine(grid.photoCache.isVisibleValid)
        return hasher.finalize()
    }

    var singleSelectedPhoto: Photo? { resolvedSingle?.photo }
    var currentIndex: Int { (resolvedSingle?.visibleIndex ?? -1) + 1 }
    /// Keyboard navigation keeps working after multi-select by using the last clicked item as its anchor.
    var navigationIndex: Int? {
        guard let id = grid.selection.singleSelectedID ?? grid.selection.lastSelectedID else { return nil }
        return grid.visiblePhotos.firstIndex(where: { $0.id == id })
    }

    var canPrev: Bool {
        if let immersiveID = grid.immersivePhotoID,
           let index = grid.immersivePhotos.firstIndex(where: { $0.id == immersiveID }) {
            return index > 0
        }
        guard let navigationIndex else { return false }
        return navigationIndex > 0
    }

    var canNext: Bool {
        if let immersiveID = grid.immersivePhotoID,
           let index = grid.immersivePhotos.firstIndex(where: { $0.id == immersiveID }) {
            return index < grid.immersivePhotos.count - 1
        }
        guard let navigationIndex else { return false }
        return navigationIndex < grid.visiblePhotos.count - 1
    }
    var isMultiSelect: Bool { grid.selection.isMultiSelect }

    /// Selected photos that are currently visible, cached for action handlers and status UI.
    var selectedPhotosInVisible: [Photo] {
        guard !grid.selection.isEmpty else { return [] }
        // Refresh the visible key before testing the selection cache. A search
        // can change between confirmation and execution without a grid render.
        let currentPhotos = grid.visiblePhotos
        let key = selectedInVisibleCacheKey()
        if grid.selectionCache.isSelectedInVisibleValid && key == grid.selectionCache.selectedInVisibleKey {
            return grid.selectionCache.selectedInVisible
        }
        let computed: [Photo]
        if grid.selection.singleSelectedID != nil {
            computed = resolvedSingle.map { [$0.photo] } ?? []
        } else {
            computed = grid.selection.selectedPhotos(in: currentPhotos)
        }
        grid.selectionCache.selectedInVisible = computed
        grid.selectionCache.selectedInVisibleKey = key
        grid.selectionCache.isSelectedInVisibleValid = true
        return computed
    }

    /// Cache key combines selected IDs and visible-photo cache state.
    private func selectedInVisibleCacheKey() -> Int {
        var hasher = Hasher()
        hasher.combine(grid.selection.selectedIDs)
        hasher.combine(grid.photoCache.visibleKey)
        hasher.combine(grid.photoCache.isVisibleValid)
        return hasher.finalize()
    }
}

extension GridViewModel {
    /// Selection-derived state bound to this grid model.
    var selectionDerivation: GridSelectionDerivation { GridSelectionDerivation(grid: self) }

    var selectedPhotosInVisible: [Photo] { selectionDerivation.selectedPhotosInVisible }
    var resolvedSingle: (photo: Photo, visibleIndex: Int)? { selectionDerivation.resolvedSingle }
    var singleSelectedPhoto: Photo? { selectionDerivation.singleSelectedPhoto }
    var currentIndex: Int { selectionDerivation.currentIndex }
    var navigationIndex: Int? { selectionDerivation.navigationIndex }
    var canPrev: Bool { selectionDerivation.canPrev }
    var canNext: Bool { selectionDerivation.canNext }
    var isMultiSelect: Bool { selectionDerivation.isMultiSelect }
}
