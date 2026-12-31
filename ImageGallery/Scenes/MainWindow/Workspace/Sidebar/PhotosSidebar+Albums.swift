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
                Label(Copy.Library.albumCreateChild, systemImage: "folder.badge.plus")
            }
            Menu(Copy.Library.albumMoveToParent) {
                Button(Copy.Library.albumFolderTopLevel) { onMoveAlbum(folder, nil) }
                AlbumMoveDestinations(source: folder, folders: folders) { parent in
                    expandedAlbumFolderIDs.insert(parent.id)
                    onMoveAlbum(folder, parent.id)
                }
            }
            Button { onRenameAlbum(folder) } label: {
                Label(Copy.Navigation.renameAlbum, systemImage: "pencil")
            }
            Button(role: .destructive) { onDeleteAlbum(folder) } label: {
                Label(Copy.Navigation.deleteAlbum, systemImage: "trash")
            }
        }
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

// Resolve candidate ancestry in the menu content, not while constructing
// every sidebar row. Read parent links once and preserve the displayed order.
private struct AlbumMoveDestinations: View {
    let source: Folder
    let folders: [Folder]
    let move: (Folder) -> Void

    var body: some View {
        let _ = PerformanceMetricsRecorder.shared.recordEvent("SidebarMoveMenuBuild")
        let destinations = SidebarAlbumMovePolicy.destinations(for: source, in: folders)
        ForEach(destinations) { parent in
            Button(parent.name) { move(parent) }
        }
    }
}

enum SidebarAlbumMovePolicy {
    static func destinations(for source: Folder, in folders: [Folder]) -> [Folder] {
        var parents: [UUID: UUID] = [:]
        for folder in folders { parents[folder.id] = folder.parentID }
        var allowed = [source.id: false]
        return folders.filter { candidate in
            var current = candidate.id
            var path = Set<UUID>()
            while allowed[current] == nil, let parent = parents[current] {
                guard path.insert(current).inserted else {
                    allowed[current] = false
                    break
                }
                current = parent
            }
            let result = allowed[current] ?? true
            for id in path { allowed[id] = result }
            return result
        }
    }
}
