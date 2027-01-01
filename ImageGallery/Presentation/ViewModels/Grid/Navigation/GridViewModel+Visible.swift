//
//  GridViewModel+Visible.swift
//  ImageGallery
//
//  Visible photo derivation shared by grid and list views.
//

import Foundation
import SwiftData
import SwiftUI
import os

extension GridViewModel {
    // MARK: - 可见照片 (核心: 筛选 + 排序后)

    /// Filtered and sorted photos cached by every input that can affect visibility.
    var visiblePhotos: [Photo] {
        if case .diskFolder = dependencies.state.browsing.sidebarSelection() { return [] }
        let key = visiblePhotosCacheKey()
        if photoCache.isVisibleValid && key == photoCache.visibleKey {
            return photoCache.visiblePhotos
        }
        PerformanceMetricsRecorder.shared.sampleGridMemory("filterStart")
        let signpost = PerformanceSignposts.beginVisiblePhotoDerivation()
        defer { PerformanceSignposts.endVisiblePhotoDerivation(signpost) }
        let filter = dependencies.state.browsing.filterState()
        let searchScopeKey = visiblePhotosCacheKey(includingSearchText: false)
        let searchQuery = presentedSearchText
        let canReuseSearchResult = !filterDuplicates
            && photoCache.progressiveSearchScopeKey == searchScopeKey
            && photoCache.progressiveSearchQuery.map {
                PhotoSearch.canNarrowKeywordSearch(from: $0, to: searchQuery)
            } == true
        // Reapplying ordinary filters and sorting to a prior keyword result is
        // idempotent. Duplicate detection is intentionally excluded because
        // its group counts depend on the complete pre-search candidate set.
        let sourcePhotos = canReuseSearchResult ? photoCache.progressiveSearchResult : allPhotos
        let scopedPhotos: [Photo]
        if case .media(let kind) = dependencies.state.browsing.sidebarSelection() {
            scopedPhotos = sourcePhotos.filter { LibraryMediaKind.candidate(for: $0.fileURL) == kind }
        } else {
            scopedPhotos = sourcePhotos
        }
        let computed = PhotoStats.filtered(
            scopedPhotos,
            folder: currentFolder,
            tag: currentTag,
            searchText: searchQuery,
            sortOption: sortOption,
            filterUnfiled: filterUnfiled,
            filterDuplicates: filterDuplicates,
            filterRecent7Days: filterRecent7Days,
            filterLargeFiles: filterLargeFiles,
            filterInTrash: filterInTrash,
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
            smartFolderFilter: smartFolderFilter,
            metadataByPhotoID: metadataByPhotoID,
            metadataSearchTextByPhotoID: metadataSearchTextByPhotoID,
            albumIDsByPhotoID: albumIndex.albumIDsByPhotoID,
            albumNamesByPhotoID: albumIndex.albumNamesByPhotoID
        )
        PerformanceMetricsRecorder.shared.sampleGridMemory("filterDone")
        photoCache.viewerSequence = nil
        photoCache.visiblePhotos = computed
        photoCache.visibleKey = key
        photoCache.isVisibleValid = true
        photoCache.visibleRevision &+= 1
        if !filterDuplicates, PhotoSearch.isSingleKeywordQuery(searchQuery) {
            photoCache.progressiveSearchQuery = searchQuery
            photoCache.progressiveSearchScopeKey = searchScopeKey
            photoCache.progressiveSearchResult = computed
        } else {
            resetProgressiveSearchCache()
        }
        return computed
    }

    /// Cache key for every filter/sort/view input that can affect visible photo output.
    private func visiblePhotosCacheKey(includingSearchText: Bool = true) -> Int {
        var hasher = Hasher()
        hasher.combine(photoDataRevision)
        hasher.combine(allPhotos.count)
        hasher.combine(currentFolder?.id)
        hasher.combine(currentTag?.id)
        hasher.combine(currentSmartFolder?.id)
        // A smart project's criteria can change without changing its ID.
        hasher.combine(currentSmartFolder?.filterData)
        if includingSearchText {
            hasher.combine(presentedSearchText)
        }
        hasher.combine(sortOption.rawValue)
        hasher.combine(dependencies.state.browsing.sidebarSelection())
        hasher.combine(filterUnfiled)
        hasher.combine(filterDuplicates)
        hasher.combine(filterRecent7Days)
        hasher.combine(filterLargeFiles)
        hasher.combine(filterInTrash)
        let filter = dependencies.state.browsing.filterState()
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
        hasher.combine(dependencies.state.browsing.viewMode().rawValue)
        return hasher.finalize()
    }

    /// Replaces the SwiftData query snapshot and invalidates every cache whose
    /// result is derived from photo metadata.  Keeping this as one operation
    /// prevents a new snapshot from being paired with an old filtered result.
    func replaceAllPhotos(_ photos: [Photo]) {
        allPhotos = removalTombstones.filter(photos)
        invalidatePhotoData()
    }

    /// Keeps a filter transition anchored to meaningful content. Preserve the
    /// current photo whenever it remains visible; otherwise let every
    /// browsing layout begin at the first new result instead of an obsolete
    /// scroll offset.
    func reconcileBrowsingAnchorToVisiblePhotos() {
        let visible = visiblePhotos
        if let anchorID = scrollAnchorPhotoID.flatMap(UUID.init(uuidString:)),
           visible.contains(where: { $0.id == anchorID }) {
            return
        }
        scrollAnchorPhotoID = visible.first?.id.uuidString
    }

    private func installMetadata(_ metadata: [PhotoMetadataSnapshot]) {
        metadataByPhotoID = Dictionary(uniqueKeysWithValues: metadata.lazy.map { ($0.photoID, $0) })
        metadataSearchTextByPhotoID = autoreleasepool {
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
        albumIndex.memberships = memberships
        albumIndex.albumIDsByPhotoID = byPhoto
        albumIndex.photoIDsByAlbumID = byAlbum
        rebuildAlbumNames()
    }

    func replaceAllMetadata(_ metadata: [PhotoMetadataSnapshot]) {
        let signpost = PerformanceSignposts.beginPhotoMetadataSnapshotBuild()
        defer { PerformanceSignposts.endPhotoMetadataSnapshotBuild(signpost) }
        let metadata = removalTombstones.filterMetadata(metadata)
        installMetadata(metadata)
        invalidatePhotoData()
    }

    /// Compatibility bridge for local mutation code and focused tests. The
    /// window cache still stores only the value snapshots built here.
    func replaceAllMetadata(_ metadata: [PhotoMetadata]) {
        replaceAllMetadata(metadata.map(PhotoMetadataSnapshot.init(metadata:)))
    }

    func replaceAlbumMemberships(_ memberships: [PhotoAlbumMembershipSnapshot]) {
        let memberships = removalTombstones.filterMemberships(memberships)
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
        let metadata = removalTombstones.filterMetadata(metadata)
        let memberships = removalTombstones.filterMemberships(memberships)
        installMetadata(metadata)
        installMemberships(memberships)
        invalidatePhotoData()
    }

    /// Refreshes value snapshots after a cross-entity transaction (for
    /// example duplicate cleanup) whose changed metadata cannot be inferred
    /// from the photo membership query alone.
    func refreshRelationSnapshots() {
        guard let context = dependencies.state.library.modelContext() else { return }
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
        folders = newFolders
        rebuildAlbumNames()
        invalidatePhotoData()
    }

    /// Shared lookup for collection overview cards. It is built once for a
    /// photo-data revision, rather than once per album card when resolving a
    /// cover image.
    var overviewPhotosByID: [UUID: Photo] {
        refreshCollectionOverviewIndexIfNeeded()
        return collectionOverviewIndex.photosByID
    }

    /// Active tag counts are aggregated in the same pass as the cover lookup.
    /// This avoids the prior tags × photos relationship scan in TagOverview.
    var activePhotoCountByTagID: [UUID: Int] {
        refreshCollectionOverviewIndexIfNeeded()
        return collectionOverviewIndex.activePhotoCountByTagID
    }

    /// Sidebar album rows use the same active-photo snapshot as collection
    /// overview cards. This avoids one full-library filter per visible row.
    var activePhotoCountByAlbumID: [UUID: Int] {
        refreshCollectionOverviewIndexIfNeeded()
        return collectionOverviewIndex.activePhotoCountByAlbumID
    }

    private func rebuildAlbumNames() {
        let namesByID = Dictionary(uniqueKeysWithValues: folders.map { ($0.id, $0.name) })
        albumIndex.albumNamesByPhotoID = albumIndex.albumIDsByPhotoID.mapValues { albumIDs in
            albumIDs.compactMap { namesByID[$0] }.sorted()
        }
    }

    /// Invalidates derived photo state after an in-place SwiftData mutation.
    /// Callers must use this after changing a `Photo` or its folder/tag
    /// relationships, because those changes retain the same model identity.
    func invalidatePhotoData() {
        photoDataRevision &+= 1
        photoCache.viewerSequence = nil
        photoCache.isVisibleValid = false
        selectionCache.isSelectedInVisibleValid = false
        selectionCache.isResolvedSingleValid = false
        photoCache.libraryStats = nil
        photoCache.libraryStatsKey = 0
        photoCache.duplicateGroups = []
        photoCache.duplicateGroupsKey = 0
        photoCache.isDuplicateGroupsValid = false
        resetProgressiveSearchCache()
    }

    private func resetProgressiveSearchCache() {
        photoCache.progressiveSearchQuery = nil
        photoCache.progressiveSearchScopeKey = nil
        photoCache.progressiveSearchResult = []
    }

    private func refreshCollectionOverviewIndexIfNeeded() {
        guard collectionOverviewIndex.photoDataRevision != photoDataRevision else { return }

        var photosByID: [UUID: Photo] = [:]
        photosByID.reserveCapacity(allPhotos.count)
        var activePhotoCountByAlbumID: [UUID: Int] = [:]
        var activePhotoCountByTagID: [UUID: Int] = [:]

        for photo in allPhotos {
            let id = photo.id
            photosByID[id] = photo
            guard !photo.isInTrash else { continue }
            for albumID in albumIndex.albumIDsByPhotoID[id] ?? [] {
                activePhotoCountByAlbumID[albumID, default: 0] += 1
            }
            for tag in photo.tags {
                activePhotoCountByTagID[tag.id, default: 0] += 1
            }
        }

        collectionOverviewIndex.photosByID = photosByID
        collectionOverviewIndex.activePhotoCountByAlbumID = activePhotoCountByAlbumID
        collectionOverviewIndex.activePhotoCountByTagID = activePhotoCountByTagID
        collectionOverviewIndex.photoDataRevision = photoDataRevision
    }

    /// Metadata and album mutations should not make unrelated selected photos
    /// disappear from the user's working set. Keep the IDs that remain in the
    /// active result; if a filter removes every edited photo, clear the stale
    /// selection instead of letting it reappear when the user changes views.
    func reconcileSelectionToVisiblePhotos() {
        guard !selection.isEmpty || selection.lastSelectedID != nil else { return }
        let visibleIDs = Set(visiblePhotos.lazy.map(\.id))
        let reconciledSelection = selection.retainingVisiblePhotoIDs(visibleIDs)
        guard reconciledSelection != selection else { return }
        selection = reconciledSelection
    }

    func refreshThumbnails(for photoIDs: [UUID]) {
        thumbnailRefreshTracker.refresh(for: photoIDs)
    }
}
