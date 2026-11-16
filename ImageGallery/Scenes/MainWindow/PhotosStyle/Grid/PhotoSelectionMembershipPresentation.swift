import Foundation

/// Shared membership language for batch Album and Tag controls.
/// A mixed selection always offers the forward action first: add the missing
/// members, then a second invocation removes the membership once it is common.
nonisolated enum PhotoSelectionMembershipState: Equatable {
    case none
    case some
    case all

    static func resolve(memberCount: Int, selectionCount: Int) -> Self {
        guard memberCount > 0 else { return .none }
        return memberCount == selectionCount ? .all : .some
    }

    var shouldContainAfterToggle: Bool {
        self != .all
    }
}

/// Builds the album/tag rows shared by the right-click menu and the toolbar's
/// batch-action menu from one pass over the live selection. Keeping a single
/// resolver makes checkmarks identical in both places.
@MainActor
enum PhotoSelectionContextPresentation {
    static func albums(
        folders: [Folder],
        albumIDsByPhotoID: [UUID: Set<UUID>],
        selected: [Photo]
    ) -> [NativePhotoContextMenuAlbum] {
        var counts: [UUID: Int] = [:]
        for photo in selected {
            for id in albumIDsByPhotoID[photo.id, default: []] {
                counts[id, default: 0] += 1
            }
        }
        return folders.map { folder in
            NativePhotoContextMenuAlbum(
                id: folder.id,
                name: folder.name,
                iconName: folder.icon,
                membershipState: .resolve(
                    memberCount: counts[folder.id, default: 0],
                    selectionCount: selected.count
                )
            )
        }
    }

    static func tags(allTags: [Tag], selected: [Photo]) -> [NativePhotoContextMenuTag] {
        var counts: [UUID: Int] = [:]
        for photo in selected {
            for tag in photo.tags {
                counts[tag.id, default: 0] += 1
            }
        }
        return allTags.map { tag in
            NativePhotoContextMenuTag(
                id: tag.id,
                name: tag.name,
                membershipState: .resolve(
                    memberCount: counts[tag.id, default: 0],
                    selectionCount: selected.count
                )
            )
        }
    }
}
