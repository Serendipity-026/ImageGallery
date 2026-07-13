import SwiftUI

struct PhotosMainSplitView: View {
    @Bindable var model: ContentViewModel
    @Binding var isDropTargeted: Bool
    @Binding var showSidebar: Bool

    let folders: [Folder]
    let tags: [Tag]
    let smartFolders: [SmartFolder]
    let photoDetailCommands: PhotoDetailCommandTokens
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void

    var body: some View {
        NavigationSplitView(columnVisibility: columnVisibility) {
            sidebar
                .navigationSplitViewColumnWidth(min: 190, ideal: 228, max: 300)
        } detail: {
            PhotosMainContentView(
                model: model,
                isDropTargeted: $isDropTargeted,
                photoDetailCommands: photoDetailCommands,
                onDrop: onDrop,
                onPhotoDoubleTap: onPhotoDoubleTap
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var columnVisibility: Binding<NavigationSplitViewVisibility> {
        Binding(
            get: { showSidebar ? .all : .detailOnly },
            set: { visibility in
                switch visibility {
                case .detailOnly:
                    showSidebar = false
                default:
                    showSidebar = true
                }
            }
        )
    }

    private var sidebar: some View {
        PhotosSidebar(
            selection: Binding(get: { model.sidebarSelection }, set: { model.sidebarSelection = $0 }),
            stats: model.grid.libraryStats,
            folders: folders,
            tags: tags,
            smartFolders: smartFolders,
            onCreateAlbum: {
                model.grid.newFolderName = ""
                model.grid.showingNewFolderAlert = true
            },
            onCreateTag: {
                model.grid.newTagName = ""
                model.grid.showingNewTagAlert = true
            },
            onRenameAlbum: { folder in
                model.prepareRenameFolder(folder)
            },
            onRenameTag: { tag in
                model.prepareRenameTag(tag)
            },
            onDeleteAlbum: { folder in
                model.deleteFolder(folder)
            },
            onDeleteTag: { tag in
                model.deleteTag(tag)
            }
        )
    }
}
