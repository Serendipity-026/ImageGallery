import SwiftUI

/// The selectable rows in visual order, used by arrow-key navigation.
extension PhotosSidebar {
    var sidebarKeyboardOrder: [SidebarSelection] {
        var order: [SidebarSelection] = []

        if isBrowseExpanded {
            order += [.all, .recent7Days, .largeFiles]
        }

        if diskFoldersExpanded { order += diskTree.rows(diskHierarchy).map(\.id) }

        // File types have no disclosure state; they are always visible.
        order += [
            .media(.image),
            .media(.video),
            .media(.audio),
            .media(.document),
            .media(.webLink),
        ]

        if isOrganizeExpanded {
            order += [.unfiled, .duplicates, .recentlyDeleted]
        }

        if isAlbumsExpanded {
            order.append(.albums)
            appendVisibleAlbumFolderSelections(parentID: nil, path: [], into: &order)
            appendProjectSelections(in: nil, path: [], into: &order)
        }

        if isSmartFoldersExpanded {
            order.append(contentsOf: smartFolders.map { .smartFolder($0.id) })
        }

        if isTagsExpanded {
            order.append(.tags)
            order.append(contentsOf: tags.map { .tag($0.id) })
        }

        return order
    }

    private func appendVisibleAlbumFolderSelections(
        parentID: UUID?,
        path: Set<UUID>,
        into order: inout [SidebarSelection]
    ) {
        for albumFolder in albumFolderState.folders(in: parentID) {
            guard !path.contains(albumFolder.id),
                expandedAlbumFolderIDs.contains(albumFolder.id)
            else { continue }
            let nextPath = path.union([albumFolder.id])
            appendVisibleAlbumFolderSelections(parentID: albumFolder.id, path: nextPath, into: &order)
            appendProjectSelections(in: albumFolder.id, path: nextPath, into: &order)
        }
    }

    private func appendProjectSelections(
        in albumFolderID: UUID?,
        path: Set<UUID>,
        into order: inout [SidebarSelection]
    ) {
        let roots = folders.filter {
            $0.parentID == nil && albumFolderState.albumFolderID(for: $0.id) == albumFolderID
        }
        for folder in roots {
            appendProjectRow(folder, path: path, into: &order)
        }
    }

    private func appendProjectRow(
        _ folder: Folder,
        path: Set<UUID>,
        into order: inout [SidebarSelection]
    ) {
        guard !path.contains(folder.id) else { return }
        order.append(.folder(folder.id))
        guard expandedAlbumFolderIDs.contains(folder.id) else { return }
        let nextPath = path.union([folder.id])
        for child in folders where child.parentID == folder.id {
            appendProjectRow(child, path: nextPath, into: &order)
        }
    }
}
