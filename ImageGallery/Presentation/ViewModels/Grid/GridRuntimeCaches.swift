//
//  GridRuntimeCaches.swift
//  ImageGallery
//

import Foundation

/// Filtered-photo and sidebar-stat caches. These are deliberately not
/// observable: invalidation and the existing revision counters drive refreshes.
@MainActor
final class GridPhotoCache {
    var visiblePhotos: [Photo] = []
    var viewerSequence: [Photo]?
    var visibleKey = 0
    var isVisibleValid = false
    var visibleRevision: UInt = 0
    /// The last ordinary keyword result can safely become the candidate set
    /// while the user continues typing that same word. The array shares its
    /// storage with `visiblePhotos` until a later result actually changes it.
    var progressiveSearchQuery: String?
    var progressiveSearchScopeKey: Int?
    var progressiveSearchResult: [Photo] = []
    var libraryStats: PhotoStatsSnapshot?
    var libraryStatsKey = 0
    /// Duplicate review is a full-library grouping and sort. Keep its result
    /// alongside the other photo-data derived caches so an unrelated SwiftUI
    /// refresh does not repeat that work on the main actor.
    var duplicateGroups: [[Photo]] = []
    var duplicateGroupsKey = 0
    var isDuplicateGroupsValid = false
}

/// Selection-derived caches sharing the visible-photo snapshot's lifetime.
@MainActor
final class GridSelectionCache {
    var selectedInVisible: [Photo] = []
    var selectedInVisibleKey = 0
    var isSelectedInVisibleValid = false
    var resolvedSingle: (photo: Photo, visibleIndex: Int)?
    var resolvedSingleKey = 0
    var isResolvedSingleValid = false
}

/// Resolved sidebar entities and the smart-folder query snapshot.
@MainActor
final class GridSidebarEntityCache {
    var smartFolders: [SmartFolder] = []
    var currentFolder: Folder?
    var folderSelection: SidebarSelection?
    var currentTag: Tag?
    var tagSelection: SidebarSelection?
    var currentSmartFolder: SmartFolder?
    var smartFolderSelection: SidebarSelection?
}

/// Bidirectional album membership indexes used by filtering and batch changes.
@MainActor
final class GridAlbumIndex {
    var memberships: [PhotoAlbumMembershipSnapshot] = []
    var albumIDsByPhotoID: [UUID: Set<UUID>] = [:]
    var photoIDsByAlbumID: [UUID: Set<UUID>] = [:]
    var albumNamesByPhotoID: [UUID: [String]] = [:]
}

/// Overview-only indexes derived in one pass from the current photo snapshot.
/// Album covers and tag counts must not each scan the entire library from every
/// card or tag row.
@MainActor
final class GridCollectionOverviewIndex {
    var photoDataRevision: UInt?
    var photosByID: [UUID: Photo] = [:]
    var activePhotoCountByAlbumID: [UUID: Int] = [:]
    var activePhotoCountByTagID: [UUID: Int] = [:]
}
