//
//  GridPhotoDataCoordinator.swift
//  ImageGallery
//
//  Derived photo data for the grid: the visible-photo filter/sort pipeline,
//  value-snapshot replacement, collection overview indexes and cache
//  invalidation. Reach it through `grid.photoData`.
//

import Foundation
import SwiftData
import SwiftUI
import os

@MainActor
struct GridPhotoDataCoordinator {
    let grid: GridViewModel

    // MARK: - Visible photos (filtered and sorted)

    /// Filtered and sorted photos cached by every input that can affect visibility.
    var visiblePhotos: [Photo] {
        if case .diskFolder = grid.dependencies.state.browsing.sidebarSelection() { return [] }
        let key = visiblePhotosCacheKey()
        if grid.photoCache.isVisibleValid && key == grid.photoCache.visibleKey {
            return grid.photoCache.visiblePhotos
        }
        PerformanceMetricsRecorder.shared.sampleGridMemory("filterStart")
        let signpost = PerformanceSignposts.beginVisiblePhotoDerivation()
        defer { PerformanceSignposts.endVisiblePhotoDerivation(signpost) }
        let filter = grid.dependencies.state.browsing.filterState()
        let searchScopeKey = visiblePhotosCacheKey(includingSearchText: false)
        let searchQuery = grid.presentedSearchText
        let canReuseSearchResult = !grid.filterDuplicates
            && grid.photoCache.progressiveSearchScopeKey == searchScopeKey
            && grid.photoCache.progressiveSearchQuery.map {
                PhotoSearch.canNarrowKeywordSearch(from: $0, to: searchQuery)
            } == true
        // Reapplying ordinary filters and sorting to a prior keyword result is
        // idempotent. Duplicate detection is intentionally excluded because
        // its group counts depend on the complete pre-search candidate set.
        let sourcePhotos = canReuseSearchResult ? grid.photoCache.progressiveSearchResult : grid.allPhotos
        let scopedPhotos: [Photo]
        if case .media(let kind) = grid.dependencies.state.browsing.sidebarSelection() {
            scopedPhotos = sourcePhotos.filter { LibraryMediaKind.candidate(for: $0.fileURL) == kind }
        } else {
            scopedPhotos = sourcePhotos
        }
        let computed = PhotoStats.filtered(
            scopedPhotos,
            folder: grid.currentFolder,
            tag: grid.currentTag,
            searchText: searchQuery,
            sortOption: grid.sortOption,
            filterUnfiled: grid.filterUnfiled,
            filterDuplicates: grid.filterDuplicates,
            filterRecent7Days: grid.filterRecent7Days,
            filterLargeFiles: grid.filterLargeFiles,
            filterInTrash: grid.filterInTrash,
            selectedFolderIDs: filter.folders,
            selectedTagIDs: filter.tags,
            selectedTagMatchMode: filter.tagMatchMode,
            minRating: filter.minRating,
            unratedOnly: filter.unratedOnly,
            selectedMediaKinds: filter.mediaKinds,
            selectedColorLabels: filter.colorLabels,
            selectedSizeRange: filter.sizeRange,
            selectedDocumentFormats: filter.documentFormats,
            importedFrom: filter.importedFrom,
            importedBefore: filter.importedBefore,
            // Smart-folder filter and toolbar filter are applied independently with AND semantics.
            smartFolderFilter: grid.smartFolderFilter,
            metadataByPhotoID: grid.metadataByPhotoID,
            metadataSearchTextByPhotoID: grid.metadataSearchTextByPhotoID,
            albumIDsByPhotoID: grid.albumIndex.albumIDsByPhotoID,
            albumNamesByPhotoID: grid.albumIndex.albumNamesByPhotoID
        )
        PerformanceMetricsRecorder.shared.sampleGridMemory("filterDone")
        grid.photoCache.viewerSequence = nil
        grid.photoCache.visiblePhotos = computed
        grid.photoCache.visibleKey = key
        grid.photoCache.isVisibleValid = true
        grid.photoCache.visibleRevision &+= 1
        if !grid.filterDuplicates, PhotoSearch.isSingleKeywordQuery(searchQuery) {
            grid.photoCache.progressiveSearchQuery = searchQuery
            grid.photoCache.progressiveSearchScopeKey = searchScopeKey
            grid.photoCache.progressiveSearchResult = computed
        } else {
            resetProgressiveSearchCache()
        }
        return computed
    }

    /// Cache key for every filter/sort/view input that can affect visible photo output.
    private func visiblePhotosCacheKey(includingSearchText: Bool = true) -> Int {
        var hasher = Hasher()
        hasher.combine(grid.photoDataRevision)
        hasher.combine(grid.allPhotos.count)
        hasher.combine(grid.currentFolder?.id)
        hasher.combine(grid.currentTag?.id)
        hasher.combine(grid.currentSmartFolder?.id)
        // A smart project's criteria can change without changing its ID.
        hasher.combine(grid.currentSmartFolder?.filterData)
        if includingSearchText {
            hasher.combine(grid.presentedSearchText)
        }
        hasher.combine(grid.sortOption.rawValue)
        hasher.combine(grid.dependencies.state.browsing.sidebarSelection())
        hasher.combine(grid.filterUnfiled)
        hasher.combine(grid.filterDuplicates)
        hasher.combine(grid.filterRecent7Days)
        hasher.combine(grid.filterLargeFiles)
        hasher.combine(grid.filterInTrash)
        let filter = grid.dependencies.state.browsing.filterState()
        hasher.combine(filter.folders)
        hasher.combine(filter.tags)
        hasher.combine(filter.tagMatchMode)
        hasher.combine(filter.minRating)
        hasher.combine(filter.unratedOnly)
        hasher.combine(filter.mediaKinds)
        hasher.combine(filter.colorLabels)
        hasher.combine(filter.sizeRange)
        hasher.combine(filter.documentFormats)
        hasher.combine(filter.importedFrom)
        hasher.combine(filter.importedBefore)
        // Include viewMode defensively in case future modes affect filtering output.
        hasher.combine(grid.dependencies.state.browsing.viewMode().rawValue)
        return hasher.finalize()
    }

    /// Replaces the SwiftData query snapshot and invalidates every cache whose
    /// result is derived from photo metadata.  Keeping this as one operation
    /// prevents a new snapshot from being paired with an old filtered result.
    func replaceAllPhotos(_ photos: [Photo]) {
        grid.allPhotos = grid.removalTombstones.filter(photos)
        invalidatePhotoData()
    }

    /// Keeps a filter transition anchored to meaningful content. Preserve the
    /// current photo whenever it remains visible; otherwise let every
    /// browsing layout begin at the first new result instead of an obsolete
    /// scroll offset.
    func reconcileBrowsingAnchorToVisiblePhotos() {
        let visible = visiblePhotos
        if let anchorID = grid.scrollAnchorPhotoID.flatMap(UUID.init(uuidString:)),
           visible.contains(where: { $0.id == anchorID }) {
            return
        }
        grid.scrollAnchorPhotoID = visible.first?.id.uuidString
    }

    private func installMetadata(_ metadata: [PhotoMetadataSnapshot]) {
        grid.metadataByPhotoID = Dictionary(uniqueKeysWithValues: metadata.lazy.map { ($0.photoID, $0) })
        grid.metadataSearchTextByPhotoID = autoreleasepool {
            Dictionary(uniqueKeysWithValues: metadata.lazy.map { ($0.photoID, $0.searchableText) })
        }
    }

    private func installMemberships(_ memberships: [PhotoAlbumMembershipSnapshot]) {
        // Build the two indexes directly, without grouping full snapshots into
        // temporary arrays for each photo and album.
        var byPhoto = [UUID: Set<UUID>]()
        var byAlbum = [UUID: Set<UUID>]()
        for link in memberships {
            byPhoto[link.photoID, default: []].insert(link.albumID)
            byAlbum[link.albumID, default: []].insert(link.photoID)
        }
        grid.albumIndex.memberships = memberships
        grid.albumIndex.albumIDsByPhotoID = byPhoto
        grid.albumIndex.photoIDsByAlbumID = byAlbum
        rebuildAlbumNames()
    }

    func replaceAllMetadata(_ metadata: [PhotoMetadataSnapshot]) {
        let signpost = PerformanceSignposts.beginPhotoMetadataSnapshotBuild()
        defer { PerformanceSignposts.endPhotoMetadataSnapshotBuild(signpost) }
        let metadata = grid.removalTombstones.filterMetadata(metadata)
        installMetadata(metadata)
        invalidatePhotoData()
    }

    /// Compatibility bridge for local mutation code and focused tests. The
    /// window cache still stores only the value snapshots built here.
    func replaceAllMetadata(_ metadata: [PhotoMetadata]) {
        replaceAllMetadata(metadata.map(PhotoMetadataSnapshot.init(metadata:)))
    }

    func replaceAlbumMemberships(_ memberships: [PhotoAlbumMembershipSnapshot]) {
        let memberships = grid.removalTombstones.filterMemberships(memberships)
        installMemberships(memberships)
        invalidatePhotoData()
    }

    /// Metadata and album membership snapshots are fetched as one relation
    /// batch by the window. Commit both before invalidating so a large grid
    /// derives one fresh snapshot rather than two consecutive 50k snapshots.
    func replaceRelationSnapshots(
        metadata: [PhotoMetadataSnapshot],
        memberships: [PhotoAlbumMembershipSnapshot]
    ) {
        let metadata = grid.removalTombstones.filterMetadata(metadata)
        let memberships = grid.removalTombstones.filterMemberships(memberships)
        installMetadata(metadata)
        installMemberships(memberships)
        invalidatePhotoData()
    }

    /// Refreshes value snapshots after a cross-entity transaction (for
    /// example duplicate cleanup) whose changed metadata cannot be inferred
    /// from the photo membership query alone.
    func refreshRelationSnapshots() {
        guard let context = grid.dependencies.state.library.modelContext() else { return }
        do {
            let metadata = try context.fetch(FetchDescriptor<PhotoMetadata>())
            let memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>(
                sortBy: [SortDescriptor(\PhotoAlbumMembership.createdAt)]
            ))
            // Build both value snapshots before invalidating derived content.
            // Publishing only one successful fetch would combine a new
            // metadata map with stale album membership and make filtering or
            // collection counts appear to change at random.
            replaceRelationSnapshots(
                metadata: metadata.map(PhotoMetadataSnapshot.init(metadata:)),
                memberships: memberships.map(PhotoAlbumMembershipSnapshot.init(membership:))
            )
        } catch {
            // Keep the last complete relation snapshot on transient store
            // failures; a partial refresh is less trustworthy than the prior
            // coherent state and would obscure the underlying problem.
            Logger.swiftData.error(
                "Relation snapshot refresh failed; retaining prior snapshot: \(error.localizedDescription, privacy: .private)"
            )
        }
    }

    func replaceFolders(_ newFolders: [Folder]) {
        grid.folders = newFolders
        rebuildAlbumNames()
        invalidatePhotoData()
    }

    /// Shared lookup for collection overview cards. It is built once for a
    /// photo-data revision, rather than once per album card when resolving a
    /// cover image.
    var overviewPhotosByID: [UUID: Photo] {
        refreshCollectionOverviewIndexIfNeeded()
        return grid.collectionOverviewIndex.photosByID
    }

    /// Active tag counts are aggregated in the same pass as the cover lookup.
    /// This avoids the prior tags × photos relationship scan in TagOverview.
    var activePhotoCountByTagID: [UUID: Int] {
        refreshCollectionOverviewIndexIfNeeded()
        return grid.collectionOverviewIndex.activePhotoCountByTagID
    }

    /// Sidebar album rows use the same active-photo snapshot as collection
    /// overview cards. This avoids one full-library filter per visible row.
    var activePhotoCountByAlbumID: [UUID: Int] {
        refreshCollectionOverviewIndexIfNeeded()
        return grid.collectionOverviewIndex.activePhotoCountByAlbumID
    }

    private func rebuildAlbumNames() {
        let namesByID = Dictionary(uniqueKeysWithValues: grid.folders.map { ($0.id, $0.name) })
        grid.albumIndex.albumNamesByPhotoID = grid.albumIndex.albumIDsByPhotoID.mapValues { albumIDs in
            albumIDs.compactMap { namesByID[$0] }.sorted()
        }
    }

    /// Invalidates derived photo state after an in-place SwiftData mutation.
    /// Callers must use this after changing a `Photo` or its folder/tag
    /// relationships, because those changes retain the same model identity.
    func invalidatePhotoData() {
        grid.photoDataRevision &+= 1
        grid.photoCache.viewerSequence = nil
        grid.photoCache.isVisibleValid = false
        grid.selectionCache.isSelectedInVisibleValid = false
        grid.selectionCache.isResolvedSingleValid = false
        grid.photoCache.libraryStats = nil
        grid.photoCache.libraryStatsKey = 0
        grid.photoCache.duplicateGroups = []
        grid.photoCache.duplicateGroupsKey = 0
        grid.photoCache.isDuplicateGroupsValid = false
        resetProgressiveSearchCache()
    }

    private func resetProgressiveSearchCache() {
        grid.photoCache.progressiveSearchQuery = nil
        grid.photoCache.progressiveSearchScopeKey = nil
        grid.photoCache.progressiveSearchResult = []
    }

    private func refreshCollectionOverviewIndexIfNeeded() {
        guard grid.collectionOverviewIndex.photoDataRevision != grid.photoDataRevision else { return }

        var photosByID: [UUID: Photo] = [:]
        photosByID.reserveCapacity(grid.allPhotos.count)
        var activePhotoCountByAlbumID: [UUID: Int] = [:]
        var activePhotoCountByTagID: [UUID: Int] = [:]

        for photo in grid.allPhotos {
            let id = photo.id
            photosByID[id] = photo
            guard !photo.isInTrash else { continue }
            for albumID in grid.albumIndex.albumIDsByPhotoID[id] ?? [] {
                activePhotoCountByAlbumID[albumID, default: 0] += 1
            }
            for tag in photo.tags {
                activePhotoCountByTagID[tag.id, default: 0] += 1
            }
        }

        grid.collectionOverviewIndex.photosByID = photosByID
        grid.collectionOverviewIndex.activePhotoCountByAlbumID = activePhotoCountByAlbumID
        grid.collectionOverviewIndex.activePhotoCountByTagID = activePhotoCountByTagID
        grid.collectionOverviewIndex.photoDataRevision = grid.photoDataRevision
    }

    /// Metadata and album mutations should not make unrelated selected photos
    /// disappear from the user's working set. Keep the IDs that remain in the
    /// active result; if a filter removes every edited photo, clear the stale
    /// selection instead of letting it reappear when the user changes views.
    func reconcileSelectionToVisiblePhotos() {
        guard !grid.selection.isEmpty || grid.selection.lastSelectedID != nil else { return }
        let visibleIDs = Set(visiblePhotos.lazy.map(\.id))
        let reconciledSelection = grid.selection.retainingVisiblePhotoIDs(visibleIDs)
        guard reconciledSelection != grid.selection else { return }
        grid.selection = reconciledSelection
    }

    func refreshThumbnails(for photoIDs: [UUID]) {
        grid.thumbnailRefreshTracker.refresh(for: photoIDs)
    }

}

extension GridViewModel {
    /// Derived photo data bound to this grid model.
    var photoData: GridPhotoDataCoordinator { GridPhotoDataCoordinator(grid: self) }

    // Thin compatibility surface: call sites and observation keep the same
    // names while the derivation lives in `GridPhotoDataCoordinator`.
    var visiblePhotos: [Photo] { photoData.visiblePhotos }
    var overviewPhotosByID: [UUID: Photo] { photoData.overviewPhotosByID }
    var activePhotoCountByTagID: [UUID: Int] { photoData.activePhotoCountByTagID }
    var activePhotoCountByAlbumID: [UUID: Int] { photoData.activePhotoCountByAlbumID }

    func replaceAllPhotos(_ photos: [Photo]) { photoData.replaceAllPhotos(photos) }
    func reconcileBrowsingAnchorToVisiblePhotos() { photoData.reconcileBrowsingAnchorToVisiblePhotos() }
    func replaceAllMetadata(_ metadata: [PhotoMetadataSnapshot]) { photoData.replaceAllMetadata(metadata) }
    func replaceAllMetadata(_ metadata: [PhotoMetadata]) { photoData.replaceAllMetadata(metadata) }
    func replaceAlbumMemberships(_ memberships: [PhotoAlbumMembershipSnapshot]) {
        photoData.replaceAlbumMemberships(memberships)
    }
    func replaceRelationSnapshots(metadata: [PhotoMetadataSnapshot], memberships: [PhotoAlbumMembershipSnapshot]) {
        photoData.replaceRelationSnapshots(metadata: metadata, memberships: memberships)
    }
    func refreshRelationSnapshots() { photoData.refreshRelationSnapshots() }
    func replaceFolders(_ newFolders: [Folder]) { photoData.replaceFolders(newFolders) }
    func invalidatePhotoData() { photoData.invalidatePhotoData() }
    func reconcileSelectionToVisiblePhotos() { photoData.reconcileSelectionToVisiblePhotos() }
    func refreshThumbnails(for photoIDs: [UUID]) { photoData.refreshThumbnails(for: photoIDs) }
}
