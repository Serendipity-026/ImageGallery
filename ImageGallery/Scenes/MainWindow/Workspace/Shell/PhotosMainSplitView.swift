import SwiftUI

struct PhotosMainSplitView: View {
    @Bindable var model: ContentViewModel
    let mode: MainWindowMode
    let gridLayoutState: NativePhotoGridLayoutState
    @Binding var isDropTargeted: Bool
    @Binding var showSidebar: Bool
    @Binding var isSearchFocused: Bool
    @Binding var showingSearch: Bool
    @Binding var isViewerSidebarPresented: Bool

    let folders: [Folder]
    let tags: [Tag]
    let smartFolders: [SmartFolder]
    @Binding var photoDetailCommands: PhotoDetailCommandTokens
    @Binding var isViewerInspectorPresented: Bool
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void

    @State private var columnVisibility: NavigationSplitViewVisibility = .automatic
    @State private var availableWidth: CGFloat = .infinity
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            VStack(spacing: 0) {
                LibrarySidebar(model: model, folders: folders, tags: tags, smartFolders: smartFolders)
                    .equatable()
            }
                .background(Surface.chrome)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Surface.WorkspaceLayer.boundary)
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
                .overlay(alignment: .trailing) {
                    Rectangle()
                        .fill(Surface.WorkspaceLayer.boundary)
                        .frame(width: 1)
                        .accessibilityHidden(true)
                }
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
            if case .diskFolder(let id, let path) = model.sidebarSelection, mode.contentMode == .library {
                if let root = DiskFolders.shared.root(id) {
                    DiskBrowser(root: root, path: path, model: model, showingSearch: $showingSearch) { model.sidebarSelection = $0 }
                        .id(model.sidebarSelection)
                        .id(root)
                } else {
                    Color.clear.onAppear { model.sidebarSelection = .all }
                }
            } else {
                PhotosMainContentView(
                    model: model,
                    mode: mode,
                    gridLayoutState: gridLayoutState,
                    isDropTargeted: $isDropTargeted,
                    showingSearch: $showingSearch,
                    isSearchFocused: $isSearchFocused,
                    photoDetailCommands: $photoDetailCommands,
                    isViewerInspectorPresented: $isViewerInspectorPresented,
                    onDrop: onDrop,
                    onPhotoDoubleTap: onPhotoDoubleTap
                )
                .frame(
                    minWidth: mode.contentMode == .library
                        ? LayoutMetrics.mainContentMinWidthWithInspector : LayoutMetrics.mainContentMinWidth,
                    maxWidth: .infinity,
                    minHeight: LayoutMetrics.mainContentMinHeight,
                    maxHeight: .infinity
                )
            }
        }
        .onAppear {
            gridLayoutState.setViewerPresented(mode.contentMode == .viewer)
            if mode.contentMode == .viewer {
                beginViewerSession()
            } else {
                synchronizeColumnVisibility(for: mode.contentMode)
            }
        }
        .onChange(of: mode.contentMode) { _, contentMode in
            gridLayoutState.setViewerPresented(contentMode == .viewer)
            if contentMode == .viewer {
                beginViewerSession()
            } else {
                synchronizeColumnVisibility(for: contentMode)
            }
        }
        .onChange(of: showSidebar) { _, isVisible in
            guard mode.contentMode == .library else { return }
            setColumnVisibility(sidebarIsVisible: isVisible, animated: true)
        }
        .onChange(of: isViewerSidebarPresented) { _, isVisible in
            guard mode.contentMode == .viewer else { return }
            setColumnVisibility(sidebarIsVisible: isVisible, animated: true)
        }
        .onChange(of: columnVisibility) { _, visibility in
            if mode.contentMode == .library {
                gridLayoutState.beginSidebarTransition()
            }
            let isVisible = visibility != .detailOnly
            switch mode.contentMode {
            case .viewer:
                // The system-generated sidebar button writes directly to this
                // native visibility state. Mirror it only for Viewer session
                // bookkeeping; do not overwrite the Library preference.
                if isViewerSidebarPresented != isVisible {
                    isViewerSidebarPresented = isVisible
                }
            case .library:
                if showSidebar != isVisible {
                    showSidebar = isVisible
                }
                if model.settings.showSidebar != isVisible {
                    model.settings.showSidebar = isVisible
                }
            }
        }
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { updateViewerWidth(proxy.size.width) }
                    .onChange(of: proxy.size.width) { _, width in updateViewerWidth(width) }
            }
        }
    }

    private func synchronizeColumnVisibility(for contentMode: MainWindowContentMode) {
        let shouldShow = ViewerSidebarPresentationPolicy.shouldShowSidebar(
            contentMode: contentMode,
            librarySidebarShown: showSidebar,
            viewerSidebarPresented: isViewerSidebarPresented
        )
        setColumnVisibility(sidebarIsVisible: shouldShow)
    }

    private func beginViewerSession() {
        // Snapshot the Library state exactly once at the mode boundary. Keeping
        // this write beside the native column update prevents competing
        // onChange handlers from restoring the previous Viewer session.
        let shouldShowSidebar = ViewerSidebarPresentationPolicy.initialViewerSidebarVisibility(
            librarySidebarShown: showSidebar,
            prefersFocusedViewer: model.settings.viewerStartsFocused
        )
        if isViewerSidebarPresented != shouldShowSidebar {
            isViewerSidebarPresented = shouldShowSidebar
        }
        setColumnVisibility(sidebarIsVisible: shouldShowSidebar)
        updateViewerWidth(availableWidth)
    }

    private func updateViewerWidth(_ width: CGFloat) {
        availableWidth = width
        guard mode.contentMode == .viewer,
              isViewerSidebarPresented,
              !ViewerPresentationPolicy.shouldKeepSidebar(
                availableWidth: width,
                isCurrentlyVisible: isViewerSidebarPresented
              ) else { return }
        isViewerSidebarPresented = false
        setColumnVisibility(sidebarIsVisible: false)
    }

    private func setColumnVisibility(sidebarIsVisible: Bool, animated: Bool = false) {
        let target: NavigationSplitViewVisibility = sidebarIsVisible ? .all : .detailOnly
        guard columnVisibility != target else { return }
        if animated && mode.contentMode == .library {
            // Freeze the grid's column count before the first width change.
            gridLayoutState.beginSidebarTransition()
        }
        if animated {
            withAnimation(Animations.resolved(Animations.sidebarTransition, reduceMotion: reduceMotion)) {
                columnVisibility = target
            }
        } else {
            columnVisibility = target
        }
    }
}

// Viewer width, overlay and toolbar changes should not rebuild sidebar bindings
// or menus. The body still observes the model, settings and live SwiftData
// properties. Compare instance identity so replacement objects are never stale.
private struct LibrarySidebar: View, @MainActor Equatable {
    let model: ContentViewModel
    let folders: [Folder]
    let tags: [Tag]
    let smartFolders: [SmartFolder]

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.model === rhs.model
            && lhs.folders.elementsEqual(rhs.folders, by: { $0 === $1 })
            && lhs.tags.elementsEqual(rhs.tags, by: { $0 === $1 })
            && lhs.smartFolders.elementsEqual(rhs.smartFolders, by: { $0 === $1 })
    }

    var body: some View {
        let _ = PerformanceMetricsRecorder.shared.recordEvent("LibrarySidebarBuild")
        PhotosSidebar(
            selection: Binding(get: { model.sidebarSelection }, set: { destination in
                // A pending viewer return must not reclaim focus from sidebar navigation.
                model.grid.keyboardFocusedPhotoID = nil
                model.sidebarSelection = destination
            }),
            stats: model.grid.libraryStats,
            folders: orderedSidebarAlbums,
            albumFolderState: AlbumFolderState(data: model.settings.albumFolderStateData),
            tags: tags,
            activePhotoCountByTagID: model.grid.activePhotoCountByTagID,
            smartFolders: smartFolders,
            albumCount: { model.grid.inLibraryCount(for: $0) },
            onCreateAlbum: {
                model.grid.beginProjectCreation()
            },
            onCreateChildAlbum: { parent in
                model.grid.beginProjectCreation(parentID: parent.id)
            },
            onMoveAlbum: { folder, parentID in model.sidebarEditor.moveFolder(folder, to: parentID) },
            onCreateTag: {
                model.grid.newTagName = ""
                model.grid.showingNewTagAlert = true
            },
            onRenameAlbum: { folder in
                model.sidebarEditor.prepareRenameFolder(folder)
            },
            onRenameTag: { tag in
                model.sidebarEditor.prepareRenameTag(tag)
            },
            onDeleteAlbum: { folder in
                model.sidebarEditor.deleteFolder(folder)
            },
            onDeleteTag: { tag in
                model.sidebarEditor.deleteTag(tag)
            },
            onRenameSmartFolder: { smartFolder in
                model.sidebarEditor.prepareRenameSmartFolder(smartFolder)
            },
            onDeleteSmartFolder: { smartFolder in
                model.sidebarEditor.deleteSmartFolder(smartFolder)
            },
            onEmptyTrash: {
                model.grid.showingEmptyTrashConfirm = true
            },
            onDropToAlbum: { urls, album in
                model.grid.addDroppedPhotos(urls, to: album)
            },
            onDropToTag: { urls, tag in
                model.grid.metadataEditor.addDroppedPhotos(urls, tag: tag)
            },
            albumDropPreviewCount: { album in
                model.grid.actionableSelectedPhotoCount(forAddingTo: album)
            },
            tagDropPreviewCount: { tag in
                model.grid.metadataEditor.actionableSelectedPhotoCount(forAdding: tag)
            }
        )
    }

    private var orderedSidebarAlbums: [Folder] {
        let mode = AlbumSortMode(rawValue: model.settings.albumSortMode) ?? .manual
        let pinnedIDs = Set(model.settings.albumPinnedIDs.compactMap(UUID.init(uuidString:)))
        return AlbumPresentationPolicy.ordered(folders, mode: mode, pinnedIDs: pinnedIDs)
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

    /// Viewer focus is a session-specific preference: it may hide the
    /// Library's visible sidebar at entry, but never overwrites the Library
    /// preference or prevents the native sidebar toggle from revealing it.
    static func initialViewerSidebarVisibility(
        librarySidebarShown: Bool,
        prefersFocusedViewer: Bool
    ) -> Bool {
        librarySidebarShown && !prefersFocusedViewer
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
