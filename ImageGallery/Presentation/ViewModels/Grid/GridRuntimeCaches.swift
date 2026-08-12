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
    var visibleKey = 0
    var isVisibleValid = false
    var visibleRevision: UInt = 0
    var libraryStats: PhotoStatsSnapshot?
    var libraryStatsKey = 0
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
