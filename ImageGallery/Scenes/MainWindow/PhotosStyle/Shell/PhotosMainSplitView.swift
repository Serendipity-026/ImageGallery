import SwiftUI

struct PhotosMainSplitView: View {
    @Bindable var model: ContentViewModel
    @Binding var isDropTargeted: Bool

    let showSidebar: Bool
    let folders: [Folder]
    let tags: [Tag]
    let smartFolders: [SmartFolder]
    let photoDetailCommands: PhotoDetailCommandTokens
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void

    var body: some View {
        HStack(spacing: 0) {
            if showSidebar {
                sidebar

                Divider()
            }

            PhotosMainContentView(
                model: model,
                isDropTargeted: $isDropTargeted,
                photoDetailCommands: photoDetailCommands,
                onDrop: onDrop,
                onPhotoDoubleTap: onPhotoDoubleTap
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
    }

    private var sidebar: some View {
        PhotosSidebar(
            selection: Binding(get: { model.sidebarSelection }, set: { model.sidebarSelection = $0 }),
            stats: model.grid.libraryStats,
            folders: folders,
            tags: tags,
            smartFolders: smartFolders,
            retentionDays: model.settings.trashRetentionDays
        )
        .frame(minWidth: 190, idealWidth: 228, maxWidth: 300)
    }
}
