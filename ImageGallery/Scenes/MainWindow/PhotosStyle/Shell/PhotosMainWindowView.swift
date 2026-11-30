import SwiftUI

struct PhotosMainWindowView: View {
    @Bindable var model: ContentViewModel
    let mode: MainWindowMode
    @Binding var showSidebar: Bool
    @Binding var isDropTargeted: Bool
    @Binding var isSearchFocused: Bool

    let folders: [Folder]
    let tags: [Tag]
    let smartFolders: [SmartFolder]
    @Binding var photoDetailCommands: PhotoDetailCommandTokens
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void
    let onToastDismiss: () -> Void
    let onRetryStorage: () -> Void
    let onDismissStorageError: () -> Void

    @State var showingMessages = false
    @State var showingFilter = false
    @State var isViewerInspectorPresented = false
    @State var isBatchInspectorPresented = false
    @State var isBatchInspectorDrawerPresented: Bool?
    @State var availableWorkspaceWidth: CGFloat = .zero
    @State var isViewerSidebarPresented = false
    @AppStorage(UserDefaultsKeys.viewerFilmstripVisible) var isViewerFilmstripVisible = true
    /// Makes custom AppKit accessibility preferences observable to SwiftUI
    /// presentation modes as soon as macOS changes them.
    @State var accessibilityDisplayPreferencesRevision = 0
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency

    var body: some View {
        // The revision is intentionally read here so grid/list children
        // recompute their contrast and motion tokens after the AppDelegate
        // receives macOS's accessibility display preference notification.
        let _ = accessibilityDisplayPreferencesRevision

        toolbarRoutedContent
        // The result snapshot is intentionally delayed while the user types.
        // Keep selection stable for that same interval, then retain only the
        // photos that remain in the newly presented result.
        .onChange(of: model.grid.presentedSearchText) { _, _ in
            model.grid.reconcileSelectionToVisiblePhotos()
            model.grid.reconcileBrowsingAnchorToVisiblePhotos()
        }
        .onChange(of: isSearchFocused) { _, focused in
            if focused && mode.contentMode == .library && !showSidebar {
                showSidebar = true
                model.settings.showSidebar = true
            }
        }
        .onChange(of: showingFilter) { _, isPresented in
            model.grid.nativeGridLayoutState.beginSidebarTransition()
            if isPresented {
                isBatchInspectorPresented = false
                isBatchInspectorDrawerPresented = nil
            }
        }
        .onChange(of: model.filterState) { _, _ in
            model.grid.reconcileSelectionToVisiblePhotos()
            model.grid.reconcileBrowsingAnchorToVisiblePhotos()
        }
        .onChange(of: model.grid.selection.selectedIDs) { _, selectedIDs in
            if selectedIDs.count < 2 {
                isBatchInspectorPresented = false
                isBatchInspectorDrawerPresented = nil
            }
        }
        .onChange(of: photoDetailCommands.openBatchInspector) { _, _ in
            guard model.grid.selectedPhotosInVisible.count > 1 else { return }
            isBatchInspectorPresented = true
        }
        .onChange(of: isBatchInspectorPresented) { _, isPresented in
            if isPresented { showingFilter = false }
            synchronizeBatchInspectorPresentation()
        }
        .onChange(of: mode.contentMode) { _, contentMode in
            if contentMode != .library {
                showingFilter = false
                isBatchInspectorPresented = false
                isBatchInspectorDrawerPresented = nil
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .imageGalleryAccessibilityDisplayPreferencesDidChange
            )
        ) { _ in
            accessibilityDisplayPreferencesRevision &+= 1
        }
        .overlay {
            feedbackOverlay
        }
        .overlay(alignment: .bottomTrailing) {
            if AppRuntimeEnvironment.isUITesting() {
                let state = "increaseContrast=\(increaseContrastOverride);reduceMotion=\(reduceMotionOverride)"
                Text(verbatim: state)
                    .font(.system(size: 1))
                    .frame(width: 1, height: 1)
                    .opacity(0.001)
                    .accessibilityLabel(Text(verbatim: state))
                    .accessibilityIdentifier("uiTestAccessibilityDisplayState")
            }
        }
    }

    private var mainSplitView: some View {
        PhotosMainSplitView(
            model: model,
            mode: mode,
            gridLayoutState: model.grid.nativeGridLayoutState,
            isDropTargeted: $isDropTargeted,
            showSidebar: $showSidebar,
            isSearchFocused: $isSearchFocused,
            isViewerSidebarPresented: $isViewerSidebarPresented,
            folders: folders,
            tags: tags,
            smartFolders: smartFolders,
            photoDetailCommands: $photoDetailCommands,
            isViewerInspectorPresented: $isViewerInspectorPresented,
            onDrop: onDrop,
            onPhotoDoubleTap: onPhotoDoubleTap
        )
    }

    /// Keep the NavigationSplitView host stable while its toolbar contents
    /// follow the window mode. Replacing the modifier host rebuilt the entire
    /// split view during Viewer dismissal, producing a visible window flash
    /// and occasionally leaving a stale collection element after round trips.
    private var toolbarRoutedContent: some View {
        workspaceContent
            .toolbarBackground(Surface.canvas, for: .windowToolbar)
            .toolbarBackgroundVisibility(.visible, for: .windowToolbar)
            .background(SidebarToolbarReplacement(isVisible: isCurrentSidebarVisible) {
                if mode.contentMode == .viewer {
                    isViewerSidebarPresented.toggle()
                } else {
                    showSidebar.toggle()
                    model.settings.showSidebar = showSidebar
                }
            })
            // The title reservation is separate from the customizable actions.
            .toolbar {
                if #available(macOS 26.0, *) {
                    ToolbarItem(id: "sidebar.titleSpacing", placement: .navigation) {
                        Color.clear.frame(width: SidebarToolbarMetrics.titleReservation, height: 1)
                            .accessibilityHidden(true)
                    }
                    .sharedBackgroundVisibility(.hidden)
                    .customizationBehavior(.disabled)
                } else {
                    ToolbarItem(id: "sidebar.titleSpacing", placement: .navigation) {
                        Color.clear.frame(width: SidebarToolbarMetrics.titleReservation, height: 1)
                            .accessibilityHidden(true)
                    }
                    .customizationBehavior(.disabled)
                }
            }
            .toolbar(id: "imageGallery.mainToolbar") {
                routedToolbar
                if mode.toolbarMode != .library || usesContextWorkspaceToolbar {
                    importMessagesToolbarItem
                }
            }
    }

    private var isCurrentSidebarVisible: Bool {
        mode.contentMode == .viewer ? isViewerSidebarPresented : showSidebar
    }

    private var workspaceContent: some View {
        HStack(spacing: 0) {
            mainSplitView
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if showingFilter && mode.contentMode == .library {
                filterInspectorDrawer
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else if shouldUseBatchInspectorDrawer {
                batchInspectorDrawer
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { updateAvailableWorkspaceWidth(proxy.size.width) }
                    .onChange(of: proxy.size.width) { _, width in
                        updateAvailableWorkspaceWidth(width)
                    }
            }
        }
        .background {
            PhotoInfoInspectorPanelHost(
                isPresented: shouldPresentFloatingBatchInspector,
                configuration: .batch,
                content: { batchInspectorContent(showsHeader: false) },
                onDismiss: { isBatchInspectorPresented = false }
            )
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
        }
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: isBatchInspectorPresented
        )
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: showingFilter
        )
    }

    var usesContextWorkspaceToolbar: Bool {
        switch model.sidebarSelection {
        case .albums, .tags, .duplicates:
            true
        default:
            false
        }
    }

}
