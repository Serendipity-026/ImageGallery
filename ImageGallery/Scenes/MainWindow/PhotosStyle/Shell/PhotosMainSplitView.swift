import SwiftUI

struct PhotosMainSplitView: View {
    @Bindable var model: ContentViewModel
    let mode: MainWindowMode
    let gridLayoutState: NativePhotoGridLayoutState
    @Binding var isDropTargeted: Bool
    @Binding var showSidebar: Bool
    @Binding var isViewerSidebarPresented: Bool

    let folders: [Folder]
    let tags: [Tag]
    let smartFolders: [SmartFolder]
    @Binding var photoDetailCommands: PhotoDetailCommandTokens
    @Binding var isViewerInspectorPresented: Bool
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void

    @State private var columnVisibility: NavigationSplitViewVisibility = .automatic

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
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
        .onAppear {
            if mode.contentMode == .viewer {
                beginViewerSession()
            } else {
                synchronizeColumnVisibility(for: mode.contentMode)
            }
        }
        .onChange(of: mode.contentMode) { _, contentMode in
            if contentMode == .viewer {
                beginViewerSession()
            } else {
                synchronizeColumnVisibility(for: contentMode)
            }
        }
        .onChange(of: showSidebar) { _, isVisible in
            guard mode.contentMode == .library else { return }
            columnVisibility = isVisible ? .all : .detailOnly
        }
        .onChange(of: isViewerSidebarPresented) { _, isVisible in
            guard mode.contentMode == .viewer else { return }
            columnVisibility = isVisible ? .all : .detailOnly
        }
        .onChange(of: columnVisibility) { _, visibility in
            let isVisible = visibility != .detailOnly
            switch mode.contentMode {
            case .viewer:
                // The system-generated sidebar button writes directly to this
                // native visibility state. Mirror it only for Viewer session
                // bookkeeping; do not overwrite the Library preference.
                isViewerSidebarPresented = isVisible
            case .library:
                showSidebar = isVisible
                model.settings.showSidebar = isVisible
            }
        }
    }

    private func synchronizeColumnVisibility(for contentMode: MainWindowContentMode) {
        let shouldShow = ViewerSidebarPresentationPolicy.shouldShowSidebar(
            contentMode: contentMode,
            librarySidebarShown: showSidebar,
            viewerSidebarPresented: isViewerSidebarPresented
        )
        columnVisibility = shouldShow ? .all : .detailOnly
    }

    private func beginViewerSession() {
        // Snapshot the Library state exactly once at the mode boundary. Keeping
        // this write beside the native column update prevents competing
        // onChange handlers from restoring the previous Viewer session.
        isViewerSidebarPresented = showSidebar
        columnVisibility = showSidebar ? .all : .detailOnly
    }

    private var sidebar: some View {
        PhotosSidebar(
            selection: Binding(get: { model.sidebarSelection }, set: { model.sidebarSelection = $0 }),
            stats: model.grid.libraryStats,
            folders: folders,
            tags: tags,
            smartFolders: smartFolders,
            albumCount: { model.grid.inLibraryCount(for: $0) },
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

nonisolated enum ViewerSidebarPresentationPolicy {
    static func shouldShowSidebar(
        contentMode: MainWindowContentMode,
        librarySidebarShown: Bool,
        viewerSidebarPresented: Bool
    ) -> Bool {
        switch contentMode {
        case .library:
            return librarySidebarShown
        case .viewer:
            return viewerSidebarPresented
        }
    }

    static func persistsVisibilityChanges(contentMode: MainWindowContentMode) -> Bool {
        switch contentMode {
        case .library:
            return true
        case .viewer:
            return false
        }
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
