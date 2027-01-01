import AppKit
import SwiftUI

@Observable
@MainActor
final class WorkspaceToolbarState {
    var isManualOrderEditorPresented = false
    var isFolderManagerPresented = false
    var duplicateKeepers: [String: UUID] = [:]
    var duplicateRecommendations: [String: DuplicateKeepRecommendation] = [:]
    var showingDuplicateConfirmation = false
    var duplicateCleanupTask: Task<Void, Never>?
    var duplicateCleanupToken: UUID?
}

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
    let onToastDismiss: (UUID) -> Void
    let onRetryStorage: () -> Void
    let onDismissStorageError: () -> Void

    var overlayPreferences = OverlayPreferences()
    @State var showingMessages = false
    @State var messagesAnchorX: CGFloat?
    enum Drawer { case filter, batch }
    @State var libraryDrawer: Drawer?
    var showingFilter: Bool { libraryDrawer == .filter }

    // A disappearing panel must never close the panel that replaced it.
    func dismissDrawer(_ drawer: Drawer) {
        if libraryDrawer == drawer { libraryDrawer = nil }
    }

    @State var filterScrollMemory = PanelScrollMemory()
    @State var filterShowsAllTags = false
    @State var filterMoreExpanded = false
    @State private var searchStartedInGrid = false
    @State var showingSearch = false
    @State var isViewerInspectorPresented = false
    @State var isBatchInspectorDrawerPresented: Bool?
    @State var availableWorkspaceWidth: CGFloat = .zero
    @State var filterResizeWidth: CGFloat?
    @State var filterResizeStartWidth: CGFloat?
    @State var filterResizeCursorActive = false
    @State var filterOverlayPreviousResponder: NSResponder?
    @FocusState var isFilterOverlayFocused: Bool
    @State var isViewerSidebarPresented = false
    @State private var libraryMinimumActive = true
    @State var workspaceToolbarState = WorkspaceToolbarState()
    @StateObject var viewerZoom = ViewerZoomBridge()
    @AppStorage(UserDefaultsKeys.viewerFilmstripVisible) var isViewerFilmstripVisible = true
    /// Makes custom AppKit accessibility preferences observable to SwiftUI
    /// presentation modes as soon as macOS changes them.
    @State var accessibilityDisplayPreferencesRevision = 0
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        // The revision is intentionally read here so grid/list children
        // recompute their contrast and motion tokens after the AppDelegate
        // receives macOS's accessibility display preference notification.
        let _ = accessibilityDisplayPreferencesRevision
        // Observe the viewer zoom so the toolbar slider follows wheel/pinch
        // zoom, not just its own drags.
        let _ = viewerZoom.scale

        toolbarRoutedContent
        // The result snapshot is intentionally delayed while the user types.
        // Keep selection stable for that same interval, then retain only the
        // photos that remain in the newly presented result.
        .onChange(of: model.grid.presentedSearchText) { _, _ in
            model.grid.reconcileSelectionToVisiblePhotos()
            model.grid.reconcileBrowsingAnchorToVisiblePhotos()
        }
        .onChange(of: isSearchFocused) { _, focused in
            if focused && mode.contentMode == .library { showingSearch = true }
        }
        .onChange(of: showingSearch) { _, presented in
            let grid = model.grid.nativeGridLayoutState.gridView as? NativePhotoCollectionView
            if presented {
                searchStartedInGrid = grid != nil && grid?.window?.firstResponder === grid
                isFilterOverlayFocused = false
            } else {
                isSearchFocused = false
                defer { searchStartedInGrid = false }
                guard mode.contentMode == .library, !model.grid.showingNewFolderAlert,
                      !model.grid.showingNewTagAlert else { return }
                if showingFilter {
                    isFilterOverlayFocused = true
                } else if searchStartedInGrid, let grid, let window = grid.window, window.isKeyWindow {
                    window.makeFirstResponder(grid)
                }
            }
        }
        .onChange(of: libraryDrawer) { _, drawer in
            model.grid.nativeGridLayoutState.beginSidebarTransition()
            if drawer != .filter { isFilterOverlayFocused = false }
            synchronizeBatchInspectorPresentation()
        }
        .task(id: libraryDrawer) {
            // Switching drawer content should not steal focus for the grid.
            guard libraryDrawer == nil, let responder = filterOverlayPreviousResponder else { return }
            await Task.yield()
            guard !Task.isCancelled else { return }
            filterOverlayPreviousResponder = nil
            guard !showingSearch, mode.contentMode == .library,
                  let view = responder as? NSView, let window = view.window,
                  window.isKeyWindow, window.attachedSheet == nil, !view.isHiddenOrHasHiddenAncestor,
                  !MainWindowKeyboardFocusPolicy.isTextInputResponder(window.firstResponder) else { return }
            window.makeFirstResponder(view)
        }
        .onChange(of: model.filterState) { _, _ in
            model.grid.reconcileSelectionToVisiblePhotos()
            model.grid.reconcileBrowsingAnchorToVisiblePhotos()
        }
        .onChange(of: model.grid.selection.selectedIDs) { _, selectedIDs in
            if selectedIDs.count < 2 {
                dismissDrawer(.batch)
            }
        }
        .onChange(of: photoDetailCommands.openBatchInspector) { _, _ in
            guard model.grid.selectedPhotosInVisible.count > 1 else { return }
            libraryDrawer = .batch
        }
        .onChange(of: mode.contentMode) { _, contentMode in
            if contentMode != .library {
                showingSearch = false
                isSearchFocused = false
                libraryDrawer = nil
            }
        }
        .onChange(of: model.sidebarSelection) { _, selection in
            if selection?.isDiskFolder == true { libraryDrawer = nil }
            searchStartedInGrid = false
            filterScrollMemory = PanelScrollMemory()
            filterShowsAllTags = false
            filterMoreExpanded = false
            showingSearch = false
            isSearchFocused = false
            if selection != .albums {
                workspaceToolbarState.isManualOrderEditorPresented = false
                workspaceToolbarState.isFolderManagerPresented = false
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .imageGalleryAccessibilityDisplayPreferencesDidChange
            )
        ) { _ in
            accessibilityDisplayPreferencesRevision &+= 1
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
            showingSearch: $showingSearch,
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
            .overlay {
                // Anchor consistently to the window content: toolbar items
                // are replaced between Library, Viewer, and Recently Deleted.
                GeometryReader { geometry in
                    Color.clear
                        .frame(width: 1, height: 1)
                        .popover(isPresented: $showingMessages) {
                            // Keep the suppression outside the message center: applying
                            // focusEffectDisabled inside its focusable content crashes
                            // SwiftUI during popover presentation on macOS 27.
                            PhotosMessagesCenter(
                                model: model,
                                showingMessages: $showingMessages,
                                reduceMotion: reduceMotion,
                                overlayPreferences: overlayPreferences,
                                onToastDismiss: onToastDismiss,
                                onRetryStorage: onRetryStorage,
                                onDismissStorageError: onDismissStorageError
                            )
                            .focusEffectDisabled()
                        }
                        .position(x: min(max(0, messagesAnchorX ?? geometry.size.width), geometry.size.width), y: 0)
                }
            }
            .environment(\.messageCenterPresentation, $showingMessages)
            .environment(\.viewerZoomBridge, viewerZoom)
            .environment(workspaceToolbarState)
            .background {
                WindowToolbarSidebarToggleStyler(onToggle: toggleSidebar)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
            .toolbarBackground(Surface.chrome, for: .windowToolbar)
            .toolbarBackgroundVisibility(.visible, for: .windowToolbar)
            // Versioned identifier: bump whenever the item set changes so a stale
            // NSToolbar customization is not replayed against a different default
            // item list (macOS 27 traps inside AppKitToolbarStrategy).
            .toolbar(id: "imageGallery.mainToolbar.v6") {
                routedToolbar
                if mode.toolbarMode != .library || usesContextWorkspaceToolbar {
                    importMessagesToolbarItem
                }
                if mode.contentMode == .library && model.sidebarSelection != .recentlyDeleted {
                    searchToolbarItem
                }
            }
    }

    private var workspaceContent: some View {
        HStack(spacing: 0) {
            mainSplitView
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if mode.contentMode == .library, let libraryDrawer {
                ZStack(alignment: .trailing) {
                    switch libraryDrawer {
                    case .filter: filterInspectorDrawer(width: resolvedFilterInspectorWidth)
                    case .batch: batchInspectorDrawer
                    }
                }
                .transition(.move(edge: .trailing))
            }
        }
        // Restore the sidebar before enforcing the combined Library minimum.
        // Otherwise AppKit treats the 690 pt minimum as the detail width and
        // adds the sidebar width again when returning from a focused Viewer.
        .frame(minWidth: mode.contentMode == .library && libraryMinimumActive
            ? LayoutMetrics.mainContentMinWidth + PhotosSidebarWidthPolicy.minimum : nil)
        .task(id: mode.contentMode) {
            if mode.contentMode == .viewer {
                libraryMinimumActive = false
            } else if !libraryMinimumActive {
                await Task.yield()
                guard !Task.isCancelled else { return }
                libraryMinimumActive = true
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
        // Only crossing the edge of the workspace moves the drawer.
        // Replacing its contents and entering Viewer never replay that motion.
        .animation(
            mode.contentMode == .library
                ? Animations.resolved(Animations.panelTransition, reduceMotion: reduceMotion) : nil,
            value: libraryDrawer != nil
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
