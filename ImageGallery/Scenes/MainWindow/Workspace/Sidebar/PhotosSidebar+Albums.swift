import SwiftUI

/// Album and project hierarchy rows for the photos sidebar.
extension PhotosSidebar {
    func albumFolderRows(parentID: UUID?) -> AnyView {
        AnyView(ForEach(albumFolderState.folders(in: parentID)) { albumFolder in
            DisclosureGroup(isExpanded: expansionBinding(for: albumFolder.id)) {
                albumFolderRows(parentID: albumFolder.id)
                albumRows(in: albumFolder.id)
            } label: {
                Label(albumFolder.name, systemImage: "folder.fill")
                    .font(Typography.body.weight(.medium))
                    .lineLimit(1)
                    .help(albumFolderState.displayPath(for: albumFolder))
            }
            .accessibilityIdentifier("albumFolder-\(albumFolder.id.uuidString)")
        })
    }

    @ViewBuilder
    func albumRows(in albumFolderID: UUID?) -> some View {
        ForEach(folders.filter { $0.parentID == nil && albumFolderState.albumFolderID(for: $0.id) == albumFolderID }) { folder in
            projectRow(folder, ancestors: [])
        }
    }

    func projectRow(_ folder: Folder, ancestors: Set<UUID>) -> AnyView {
        let path = ancestors.union([folder.id])
        let children = folders.filter { $0.parentID == folder.id && !path.contains($0.id) }
        return AnyView(Group {
            if children.isEmpty {
                projectLabel(folder)
            } else {
                DisclosureGroup(isExpanded: expansionBinding(for: folder.id)) {
                    ForEach(children) { child in
                        projectRow(child, ancestors: path)
                    }
                } label: {
                    projectLabel(folder)
                }
            }
        })
    }

    func projectLabel(_ folder: Folder) -> some View {
        organizationDropRow(
            row(folder.name, systemImage: "folder", count: albumCount(folder.id), tag: .folder(folder.id)),
            target: .album(folder.id),
            previewCount: { albumDropPreviewCount(folder) },
            onDrop: { onDropToAlbum($0, folder) }
        )
        .contextMenu {
            Button {
                expandedAlbumFolderIDs.insert(folder.id)
                onCreateChildAlbum(folder)
            } label: {
                Label(Copy.albumCreateChild, systemImage: "folder.badge.plus")
            }
            Menu(Copy.albumMoveToParent) {
                Button(Copy.albumFolderTopLevel) { onMoveAlbum(folder, nil) }
                ForEach(folders.filter { canMove(folder, under: $0) }) { parent in
                    Button(parent.name) {
                        expandedAlbumFolderIDs.insert(parent.id)
                        onMoveAlbum(folder, parent.id)
                    }
                }
            }
            Button { onRenameAlbum(folder) } label: {
                Label(Copy.renameAlbum, systemImage: "pencil")
            }
            Button(role: .destructive) { onDeleteAlbum(folder) } label: {
                Label(Copy.deleteAlbum, systemImage: "trash")
            }
        }
    }

    func canMove(_ folder: Folder, under candidate: Folder) -> Bool {
        var current: UUID? = candidate.id
        var visited: Set<UUID> = []
        while let id = current {
            guard visited.insert(id).inserted, id != folder.id else { return false }
            current = folders.first(where: { $0.id == id })?.parentID
        }
        return true
    }

    func expansionBinding(for id: UUID) -> Binding<Bool> {
        Binding(
            get: { expandedAlbumFolderIDs.contains(id) },
            set: { isExpanded in
                if isExpanded {
                    expandedAlbumFolderIDs.insert(id)
                } else {
                    expandedAlbumFolderIDs.remove(id)
                }
            }
        )
    }
}
