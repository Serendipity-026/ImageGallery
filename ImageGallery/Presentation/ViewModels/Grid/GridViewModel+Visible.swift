//
//  GridViewModel+Visible.swift
//  ImageGallery
//
//  Visible photo derivation shared by grid, list, and timeline views.
//

import Foundation
import SwiftData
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
        let filter = dependencies.state.browsing.filterState()
        let computed = PhotoStats.filtered(
            allPhotos,
            folder: currentFolder,
            tag: currentTag,
            searchText: searchText,
            sortOption: sortOption,
            filterUnfiled: filterUnfiled,
            filterFavorites: filterFavorites,
            filterDuplicates: filterDuplicates,
            filterRecent7Days: filterRecent7Days,
            filterLargeFiles: filterLargeFiles,
            filterInTrash: filterInTrash,
            selectedFolderIDs: filter.folders,
            selectedTagIDs: filter.tags,
            selectedShapes: filter.shapes,
            minRating: filter.minRating,
            favoritesOnly: filter.favoritesOnly,
            // Smart-folder filter and toolbar filter are applied independently with AND semantics.
            smartFolderFilter: smartFolderFilter,
            metadataByPhotoID: metadataByPhotoID,
            metadataSearchTextByPhotoID: metadataSearchTextByPhotoID,
            albumIDsByPhotoID: albumIDsByPhotoID,
            albumNamesByPhotoID: albumNamesByPhotoID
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
        hasher.combine(filterFavorites)
        hasher.combine(filterDuplicates)
        hasher.combine(filterRecent7Days)
        hasher.combine(filterLargeFiles)
        hasher.combine(filterInTrash)
        let filter = dependencies.state.browsing.filterState()
        hasher.combine(filter.folders)
        hasher.combine(filter.tags)
        hasher.combine(filter.shapes)
        hasher.combine(filter.minRating)
        hasher.combine(filter.favoritesOnly)
        // Include viewMode defensively in case future modes affect filtering output.
        hasher.combine(dependencies.state.browsing.viewMode().rawValue)
        return hasher.finalize()
    }

    /// Replaces the SwiftData query snapshot and invalidates every cache whose
    /// result is derived from photo metadata.  Keeping this as one operation
    /// prevents a new snapshot from being paired with an old filtered result.
    func replaceAllPhotos(_ photos: [Photo]) {
        allPhotos = photos
        invalidatePhotoData()
    }

    func replaceAllMetadata(_ metadata: [PhotoMetadataSnapshot]) {
        let signpost = PerformanceSignposts.beginPhotoMetadataSnapshotBuild()
        defer { PerformanceSignposts.endPhotoMetadataSnapshotBuild(signpost) }
        metadataByPhotoID = Dictionary(uniqueKeysWithValues: metadata.map { ($0.photoID, $0) })
        metadataSearchTextByPhotoID = Dictionary(
            uniqueKeysWithValues: metadata.map { ($0.photoID, $0.searchableText) }
        )
        invalidatePhotoData()
    }

    /// Compatibility bridge for local mutation code and focused tests. The
    /// window cache still stores only the value snapshots built here.
    func replaceAllMetadata(_ metadata: [PhotoMetadata]) {
        replaceAllMetadata(metadata.map(PhotoMetadataSnapshot.init(metadata:)))
    }

    func replaceAlbumMemberships(_ memberships: [PhotoAlbumMembershipSnapshot]) {
        albumMemberships = memberships
        albumIDsByPhotoID = Dictionary(grouping: memberships, by: \.photoID)
            .mapValues { Set($0.map(\.albumID)) }
        photoIDsByAlbumID = Dictionary(grouping: memberships, by: \.albumID)
            .mapValues { Set($0.map(\.photoID)) }
        rebuildAlbumNames()
        invalidatePhotoData()
    }

    /// Refreshes value snapshots after a cross-entity transaction (for
    /// example duplicate cleanup) whose changed metadata cannot be inferred
    /// from the photo membership query alone.
    func refreshRelationSnapshots() {
        guard let context = dependencies.state.library.modelContext() else { return }
        if let metadata = try? context.fetch(FetchDescriptor<PhotoMetadata>()) {
            replaceAllMetadata(metadata.map(PhotoMetadataSnapshot.init(metadata:)))
        }
        if let memberships = try? context.fetch(FetchDescriptor<PhotoAlbumMembership>(
            sortBy: [SortDescriptor(\PhotoAlbumMembership.createdAt)]
        )) {
            replaceAlbumMemberships(memberships.map(PhotoAlbumMembershipSnapshot.init(membership:)))
        }
    }

    func replaceFolders(_ newFolders: [Folder]) {
        folders = newFolders
        rebuildAlbumNames()
        invalidatePhotoData()
    }

    private func rebuildAlbumNames() {
        let namesByID = Dictionary(uniqueKeysWithValues: folders.map { ($0.id, $0.name) })
        albumNamesByPhotoID = albumIDsByPhotoID.mapValues { albumIDs in
            albumIDs.compactMap { namesByID[$0] }.sorted()
        }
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
