import SwiftUI

struct PhotosMainSplitView: View {
    @Bindable var model: ContentViewModel
    let mode: MainWindowMode
    let gridLayoutState: NativePhotoGridLayoutState
    @Binding var isDropTargeted: Bool
    @Binding var showSidebar: Bool

    let folders: [Folder]
    let tags: [Tag]
    let smartFolders: [SmartFolder]
    @Binding var photoDetailCommands: PhotoDetailCommandTokens
    @Binding var isViewerInspectorPresented: Bool
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void

    var body: some View {
        NavigationSplitView(columnVisibility: columnVisibility) {
            sidebar
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: PhotosSidebarWidthPreferenceKey.self,
                            value: proxy.size.width
                        )
                    }
                }
                .navigationSplitViewColumnWidth(
                    min: PhotosSidebarWidthPolicy.minimum,
                    ideal: PhotosSidebarWidthPolicy.clamp(model.sidebarColumnWidth),
                    max: PhotosSidebarWidthPolicy.maximum
                )
                .onPreferenceChange(PhotosSidebarWidthPreferenceKey.self) { width in
                    guard showSidebar,
                          PhotosSidebarWidthPolicy.isPersistable(width),
                          abs(model.sidebarColumnWidth - width) >= 0.5 else { return }
                    model.sidebarColumnWidth = PhotosSidebarWidthPolicy.clamp(width)
                }
        } detail: {
            PhotosMainContentView(
                model: model,
                mode: mode,
                gridLayoutState: gridLayoutState,
                isDropTargeted: $isDropTargeted,
                photoDetailCommands: $photoDetailCommands,
                isViewerInspectorPresented: $isViewerInspectorPresented,
                onDrop: onDrop,
                onPhotoDoubleTap: onPhotoDoubleTap
            )
            .frame(
                minWidth: LayoutMetrics.mainContentMinWidth,
                maxWidth: .infinity,
                minHeight: LayoutMetrics.mainContentMinHeight,
                maxHeight: .infinity
            )
        }
    }

    private var columnVisibility: Binding<NavigationSplitViewVisibility> {
        Binding(
            get: { showSidebar ? .all : .detailOnly },
            set: { visibility in
                switch visibility {
                case .detailOnly:
                    showSidebar = false
                    model.settings.showSidebar = false
                default:
                    showSidebar = true
                    model.settings.showSidebar = true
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

nonisolated enum PhotosSidebarWidthPolicy {
    static let minimum: CGFloat = 190
    static let defaultIdeal: CGFloat = 220
    static let maximum: CGFloat = 420

    static func clamp(_ width: CGFloat) -> CGFloat {
        guard width.isFinite else { return defaultIdeal }
        return min(maximum, max(minimum, width))
    }

    static func isPersistable(_ width: CGFloat) -> Bool {
        width.isFinite && width >= minimum && width <= maximum
    }
}

private struct PhotosSidebarWidthPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}
