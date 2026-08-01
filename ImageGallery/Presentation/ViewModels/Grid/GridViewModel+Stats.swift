//
//  GridViewModel+Stats.swift
//  ImageGallery
//
//  Status bar, detail panel, and library statistics derived from grid state.
//

import Foundation
import SwiftUI

extension GridViewModel {

    /// Selected photos that are currently visible, cached for action handlers and status UI.
    var selectedPhotosInVisible: [Photo] {
        let key = selectedInVisibleCacheKey()
        if selectedInVisibleCacheValid && key == cachedSelectedInVisibleKey {
            return cachedSelectedInVisible
        }
        let computed = selection.selectedPhotos(in: visiblePhotos)
        cachedSelectedInVisible = computed
        cachedSelectedInVisibleKey = key
        selectedInVisibleCacheValid = true
        return computed
    }

    /// Cache key combines selected IDs and visible-photo cache state.
    private func selectedInVisibleCacheKey() -> Int {
        var hasher = Hasher()
        hasher.combine(selection.selectedIDs)
        hasher.combine(cachedVisibleKey)
        hasher.combine(visibleCacheValid)
        return hasher.finalize()
    }

    /// 回收站视图 count + size。
    var trashedCount: Int { PhotoStats.trashed(allPhotos).count }

    // Library stats cache invalidates on count or content fingerprint changes.
    private var libraryStatsCurrentKey: Int {
        var hasher = Hasher()
        hasher.combine(photoDataRevision)
        return hasher.finalize()
    }
    var libraryStats: PhotoStatsSnapshot {
        let key = libraryStatsCurrentKey
        if let cached = cachedLibraryStats, libraryStatsCacheKey == key {
            return cached
        }
        let snapshot = PhotoStatsSnapshot.compute(
            allPhotos,
            metadataByPhotoID: metadataByPhotoID,
            albumIDsByPhotoID: albumIDsByPhotoID
        )
        cachedLibraryStats = snapshot
        libraryStatsCacheKey = key
        return snapshot
    }

    func inLibraryCount(for albumID: UUID) -> Int {
        let photoIDs = photoIDsByAlbumID[albumID] ?? []
        return allPhotos.lazy.filter { photoIDs.contains($0.id) && !$0.isInTrash }.count
    }

    /// 重复图 group / purgeable count / size，基于全库而不是当前筛选。
    var duplicateGroupCount: Int { PhotoStats.duplicateGroups(in: allPhotos).count }


    // MARK: - Key Photo

    /// DateGroup 代表图 (每组 1 张)
    /// 优先级 (从高到低):
    ///   1. group.photos.first 排除 trashed (避免代表图指向已删)
    ///   2. fallback 到 group.photos.first (即使全 trashed 也返回某张)
    ///   3. group.photos 为空 → nil
    /// 时间复杂度 O(n) (group 内 photos 数量, 实际 n ≤ 几十)
    /// group.photos 已按 importedAt 降序 (PhotoStats.groupByDate 实现)
    /// 全 trashed 时返 nil，调用方可走 text-only 分支。
    func representativePhoto(for group: DateGroup) -> Photo? {
        return group.photos.first(where: { !$0.isInTrash })
    }

    // MARK: - Formatted Status Strings

    /// 当前视图 subtitle，筛选激活时追加筛选计数。
    var currentViewSubtitle: String {
        let base = Copy.a11yGridPhotoCount(visiblePhotos.count)
        let filter = dependencies.state.browsing.filterState()
        guard filter.isActive else { return base }
        return base + Copy.statusFilteredSuffix(filter.activeCount)
    }

    /// 当前所有照片总大小 (格式化后)。
    var totalSizeFormatted: String {
        ByteCountFormatter.string(fromByteCount: PhotoStats.totalSize(allPhotos), countStyle: .file)
    }

    /// 选中照片总字节数 (无格式化)。
    var selectedTotalSize: Int64 {
        selectedPhotosInVisible.reduce(0) { $0 + $1.fileSize }
    }
}
