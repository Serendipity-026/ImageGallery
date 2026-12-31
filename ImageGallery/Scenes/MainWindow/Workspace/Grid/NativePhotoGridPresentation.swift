import AppKit
import SwiftUI

/// Everything that changes how the grid paints its cells. Closures stay out
/// of the refresh identity so fresh SwiftUI actions alone never rebuild
/// every on-screen AppKit cell.
struct NativePhotoGridPresentation {
    var thumbnailSize: CGFloat = ThumbnailSizingPolicy.defaultSize
    var spacing: CGFloat = 8
    var cornerRadius: CGFloat = 8
    var showFilename = false
    var showKindBadges = true
    var showImageKindBadges = false
    var thumbnailCacheQuality: ThumbnailCacheQuality = .defaultValue
    var thumbnailRefreshTokens: [UUID: UInt] = [:]
    var thumbnailRefreshRevision: UInt = 0
    var unavailablePhotoIDs: Set<UUID> = []
    var contextMenuActions = NativePhotoContextMenuActions.disabled
    var onOpen: (Photo) -> Void = { _ in }
    var onRelink: (Photo) -> Void = { _ in }

    /// Keep closures out of the refresh identity. They are recreated
    /// by SwiftUI body updates but do not change already visible cell
    /// pixels or their contextual menu data.
    var visibleItemPresentation: NativePhotoGridVisibleItemPresentation {
        NativePhotoGridVisibleItemPresentation(
            cornerRadius: cornerRadius,
            showFilename: showFilename,
            showKindBadges: showKindBadges,
            showImageKindBadges: showImageKindBadges,
            thumbnailCacheQuality: thumbnailCacheQuality,
            thumbnailRefreshRevision: thumbnailRefreshRevision,
            unavailablePhotoIDs: unavailablePhotoIDs,
            contextMenuAlbums: contextMenuActions.albums
        )
    }
}

/// The part of grid presentation that can change a visible item's content.
/// Keeping this value-semantic prevents unrelated SwiftUI state (selection,
/// toolbar state and fresh action closures) from repeatedly rebuilding every
/// on-screen AppKit cell while the user scrolls.
struct NativePhotoGridVisibleItemPresentation: Equatable {
    let cornerRadius: CGFloat
    let showFilename: Bool
    let showKindBadges: Bool
    let showImageKindBadges: Bool
    let thumbnailCacheQuality: ThumbnailCacheQuality
    let thumbnailRefreshRevision: UInt
    let unavailablePhotoIDs: Set<UUID>
    let contextMenuAlbums: [NativePhotoContextMenuAlbum]
}

/// A single-pass identity map for the AppKit grid. At 50k items this avoids
/// three independent temporary arrays while retaining the exact snapshot order.
@MainActor
struct NativePhotoGridDataMap {
    let orderedIDs: [UUID]
    let photosByID: [UUID: Photo]

    init(photos: [Photo]) {
        var orderedIDs: [UUID] = []
        orderedIDs.reserveCapacity(photos.count)
        var photosByID: [UUID: Photo] = [:]
        photosByID.reserveCapacity(photos.count)
        for photo in photos {
            let id = photo.id
            orderedIDs.append(id)
            photosByID[id] = photo
        }
        self.orderedIDs = orderedIDs
        self.photosByID = photosByID
    }
}
