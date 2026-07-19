//
//  GridViewModel+Visible.swift
//  ImageGallery
//
//  Visible photo derivation shared by grid, list, and timeline views.
//

import Foundation
import SwiftUI

extension GridViewModel {
    // MARK: - 可见照片 (核心: 筛选 + 排序后)

    /// Filtered and sorted photos cached by every input that can affect visibility.
    var visiblePhotos: [Photo] {
        let key = visiblePhotosCacheKey()
        if visibleCacheValid && key == cachedVisibleKey {
            return cachedVisiblePhotos
        }
        let signpost = PerformanceSignposts.beginVisiblePhotoDerivation()
        defer { PerformanceSignposts.endVisiblePhotoDerivation(signpost) }
        let computed = PhotoStats.filtered(
            allPhotos,
            folder: currentFolder,
            tag: currentTag,
            searchText: searchText,
            sortOption: sortOption,
            filterUnfiled: filterUnfiled,
            filterDuplicates: filterDuplicates,
            filterRecent7Days: filterRecent7Days,
            filterLargeFiles: filterLargeFiles,
            filterInTrash: filterInTrash,
            selectedFolderIDs: core?.currentFilterState.folders ?? [],
            selectedTagIDs: core?.currentFilterState.tags ?? [],
            selectedShapes: core?.currentFilterState.shapes ?? [],
            minRating: core?.currentFilterState.minRating ?? 0,
            // Smart-folder filter and toolbar filter are applied independently with AND semantics.
            smartFolderFilter: smartFolderFilter
        )
        cachedVisiblePhotos = computed
        cachedVisibleKey = key
        visibleCacheValid = true
        visiblePhotosRevision &+= 1
        return computed
    }

    /// Cache key for every filter/sort/view input that can affect visible photo output.
    private func visiblePhotosCacheKey() -> Int {
        var hasher = Hasher()
        hasher.combine(photoDataRevision)
        hasher.combine(allPhotos.count)
        hasher.combine(currentFolder?.id)
        hasher.combine(currentTag?.id)
        hasher.combine(currentSmartFolder?.id)
        hasher.combine(searchText)
        hasher.combine(sortOption.rawValue)
        hasher.combine(filterUnfiled)
        hasher.combine(filterDuplicates)
        hasher.combine(filterRecent7Days)
        hasher.combine(filterLargeFiles)
        hasher.combine(filterInTrash)
        hasher.combine(core?.currentFilterState.folders)
        hasher.combine(core?.currentFilterState.tags)
        hasher.combine(core?.currentFilterState.shapes)
        hasher.combine(core?.currentFilterState.minRating)
        // Include viewMode defensively in case future modes affect filtering output.
        hasher.combine(core?.viewMode.rawValue)
        return hasher.finalize()
    }

    /// Replaces the SwiftData query snapshot and invalidates every cache whose
    /// result is derived from photo metadata.  Keeping this as one operation
    /// prevents a new snapshot from being paired with an old filtered result.
    func replaceAllPhotos(_ photos: [Photo]) {
        allPhotos = photos
        invalidatePhotoData()
    }

    /// Invalidates derived photo state after an in-place SwiftData mutation.
    /// Callers must use this after changing a `Photo` or its folder/tag
    /// relationships, because those changes retain the same model identity.
    func invalidatePhotoData() {
        photoDataRevision &+= 1
        visibleCacheValid = false
        selectedInVisibleCacheValid = false
        resolvedSingleCacheValid = false
        cachedLibraryStats = nil
        libraryStatsCacheKey = 0
    }

    func refreshThumbnails(for photoIDs: [UUID]) {
        for id in photoIDs {
            thumbnailRefreshTokens[id, default: 0] &+= 1
        }
        thumbnailRefreshRevision &+= 1
    }
}
