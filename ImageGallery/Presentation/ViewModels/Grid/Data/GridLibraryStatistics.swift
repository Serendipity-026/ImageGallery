//
//  GridLibraryStatistics.swift
//  ImageGallery
//
//  Library statistics derived from the grid's photo snapshot: counts for
//  sidebar menus, duplicate review groups, the status subtitle and size
//  summaries. Reach it through `grid.statistics`.
//

import Foundation
import SwiftUI

@MainActor
struct GridLibraryStatistics {
    let grid: GridViewModel

    /// Menu availability follows the same data revision as the sidebar.
    var trashedCount: Int { libraryStats.trashedCount }

    // Library stats cache invalidates on count or content fingerprint changes.
    private var libraryStatsCurrentKey: Int {
        var hasher = Hasher()
        hasher.combine(grid.photoDataRevision)
        return hasher.finalize()
    }
    var libraryStats: PhotoStatsSnapshot {
        let key = libraryStatsCurrentKey
        if let cached = grid.photoCache.libraryStats, grid.photoCache.libraryStatsKey == key {
            return cached
        }
        let recorder = PerformanceMetricsRecorder.shared
        let first = !grid.allPhotos.isEmpty && recorder.startupMilestone("FirstLibraryStatsStart")
        defer {
            if first { recorder.startupMilestone("FirstLibraryStatsEnd") }
        }
        let snapshot = PhotoStatsSnapshot.compute(
            grid.allPhotos,
            metadataByPhotoID: grid.metadataByPhotoID,
            albumIDsByPhotoID: grid.albumIndex.albumIDsByPhotoID
        )
        grid.photoCache.libraryStats = snapshot
        grid.photoCache.libraryStatsKey = key
        return snapshot
    }

    func inLibraryCount(for albumID: UUID) -> Int {
        grid.activePhotoCountByAlbumID[albumID, default: 0]
    }

    /// Duplicate review groups are derived once per photo-data revision.
    /// The review screen, sidebar count, and cleanup actions can then share a
    /// stable snapshot instead of each scanning and sorting the whole library.
    var duplicateGroups: [[Photo]] {
        let key = duplicateGroupsCurrentKey
        if grid.photoCache.isDuplicateGroupsValid && key == grid.photoCache.duplicateGroupsKey {
            return grid.photoCache.duplicateGroups
        }
        let signpost = PerformanceSignposts.beginDuplicateGroupDerivation()
        defer { PerformanceSignposts.endDuplicateGroupDerivation(signpost) }
        let groups = PhotoStats.duplicateGroups(in: grid.allPhotos)
        grid.photoCache.duplicateGroups = groups
        grid.photoCache.duplicateGroupsKey = key
        grid.photoCache.isDuplicateGroupsValid = true
        return groups
    }

    /// Duplicate review groups, purgeable count and size across the whole
    /// library rather than the current filter.
    var duplicateGroupCount: Int { duplicateGroups.count }

    private var duplicateGroupsCurrentKey: Int {
        var hasher = Hasher()
        hasher.combine(grid.photoDataRevision)
        hasher.combine(grid.allPhotos.count)
        return hasher.finalize()
    }


    // MARK: - Key Photo

    /// Representative photo for a DateGroup (one per group), in priority order:
    ///   1. first non-trashed photo in `group.photos`
    ///   2. fall back to the first photo even when every photo is trashed
    ///   3. nil when the group is empty
    /// O(n) in the group size; the provider already sorted photos by
    /// importedAt descending.
    func representativePhoto(for group: DateGroup) -> Photo? {
        return group.photos.first(where: { !$0.isInTrash })
    }

    // MARK: - Formatted Status Strings

    /// Subtitle for the current view, with a filter-count suffix while a
    /// toolbar filter is active.
    var currentViewSubtitle: String {
        let base = Copy.Accessibility.a11yGridPhotoCount(grid.visiblePhotos.count)
        let filter = grid.dependencies.state.browsing.filterState()
        guard filter.isActive else { return base }
        return base + Copy.Library.statusFilteredSuffix(filter.activeCount)
    }

    /// Total size of every photo in the library, formatted for display.
    var totalSizeFormatted: String {
        ByteCountFormatter.string(fromByteCount: PhotoStats.totalSize(grid.allPhotos), countStyle: .file)
    }

    /// Total bytes of the visible selected photos, unformatted.
    var selectedTotalSize: Int64 {
        grid.selectedPhotosInVisible.reduce(0) { $0 + $1.fileSize }
    }
}

extension GridViewModel {
    /// Library statistics bound to this grid model.
    var statistics: GridLibraryStatistics { GridLibraryStatistics(grid: self) }

    var trashedCount: Int { statistics.trashedCount }
    var libraryStats: PhotoStatsSnapshot { statistics.libraryStats }
    var duplicateGroups: [[Photo]] { statistics.duplicateGroups }
    var duplicateGroupCount: Int { statistics.duplicateGroupCount }
    var currentViewSubtitle: String { statistics.currentViewSubtitle }
    var totalSizeFormatted: String { statistics.totalSizeFormatted }
    var selectedTotalSize: Int64 { statistics.selectedTotalSize }
    func inLibraryCount(for albumID: UUID) -> Int { statistics.inLibraryCount(for: albumID) }
    func representativePhoto(for group: DateGroup) -> Photo? { statistics.representativePhoto(for: group) }
}
