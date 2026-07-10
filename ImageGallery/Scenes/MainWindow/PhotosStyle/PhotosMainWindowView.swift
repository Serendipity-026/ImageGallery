import SwiftUI

struct PhotosMainWindowView: View {
    @Bindable var model: ContentViewModel
    @Binding var showSidebar: Bool
    @Binding var isDropTargeted: Bool

    let folders: [Folder]
    let tags: [Tag]
    let smartFolders: [SmartFolder]
    let photoDetailCommands: PhotoDetailCommandTokens
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void
    let onToastDismiss: () -> Void
    let onRetryStorage: () -> Void
    let onDismissStorageError: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            PhotosToolbar(
                showSidebar: $showSidebar,
                searchText: Binding(get: { model.grid.searchText }, set: { model.grid.searchText = $0 }),
                thumbnailSize: Binding(get: { model.grid.thumbnailSize }, set: { model.grid.thumbnailSize = $0 }),
                sortOption: Binding(get: { model.grid.sortOption }, set: { model.grid.sortOption = $0 }),
                viewMode: Binding(get: { model.viewMode }, set: { model.viewMode = $0 }),
                filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
                folders: folders,
                tags: tags,
                title: title,
                selectedCount: model.grid.selection.selectedIDs.count,
                isInDuplicatesMode: model.grid.filterDuplicates,
                onSearchSubmit: { model.grid.recordRecentSearch($0) },
                onMergeDuplicates: { model.grid.keepNewestPerDuplicateGroup() },
                onRevealInFinder: revealSelectionInFinder,
                onRotateLeft: { model.grid.rotateSelected(clockwise: false) },
                onRotateRight: { model.grid.rotateSelected(clockwise: true) },
                onMarkup: { model.grid.showingMarkupSheet = true }
            )

            Divider()

            HStack(spacing: 0) {
                if showSidebar {
                    PhotosSidebar(
                        selection: Binding(get: { model.sidebarSelection }, set: { model.sidebarSelection = $0 }),
                        stats: model.grid.libraryStats,
                        folders: folders,
                        tags: tags,
                        smartFolders: smartFolders,
                        retentionDays: model.settings.trashRetentionDays
                    )
                    .frame(minWidth: 190, idealWidth: 228, maxWidth: 300)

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
        .background(.bar)
        .overlay(alignment: .top) {
            if let storageError = model.storageErrorMessage {
                StorageErrorBanner(
                    message: storageError,
                    onRetry: onRetryStorage,
                    onDismiss: onDismissStorageError
                )
                .padding(.top, 56)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay(alignment: .top) {
            if let toast = model.toastQueue.first {
                ToastView(
                    message: toast.message,
                    type: toast.type,
                    duration: toast.duration.seconds,
                    onDismiss: onToastDismiss,
                    undoAction: toast.undoAction
                )
                .padding(.top, Spacing.md)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(Animations.springGentle, value: model.storageErrorMessage)
        .animation(Animations.springGentle, value: model.toastQueue.first)
    }

    private var title: String {
        switch model.sidebarSelection {
        case nil:
            return "全部"
        case .all:
            return "全部"
        case .unfiled:
            return "待整理"
        case .duplicates:
            return "重复图"
        case .recent7Days:
            return "最近 7 天"
        case .largeFiles:
            return "大图"
        case .recentlyDeleted:
            return "最近删除"
        case .folder(let id):
            return folders.first(where: { $0.id == id })?.name ?? "相簿"
        case .tag(let id):
            return tags.first(where: { $0.id == id })?.name ?? "标签"
        case .smartFolder(let id):
            return smartFolders.first(where: { $0.id == id })?.name ?? "智能文件夹"
        }
    }

    private func revealSelectionInFinder() {
        let urls = model.grid.selection.selectedPhotos(in: model.grid.visiblePhotos).map(\.fileURL)
        if !urls.isEmpty {
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        }
    }
}
