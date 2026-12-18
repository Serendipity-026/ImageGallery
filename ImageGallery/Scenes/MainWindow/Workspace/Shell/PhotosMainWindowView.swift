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
    let onToastDismiss: () -> Void
    let onRetryStorage: () -> Void
    let onDismissStorageError: () -> Void

    var overlayPreferences = OverlayPreferences()
    @State var showingMessages = false
    @State var messagesAnchorX: CGFloat?
    @State var showingFilter = false
    @State var showingSearch = false
    @State var isViewerInspectorPresented = false
    @State var isBatchInspectorPresented = false
    @State var isBatchInspectorDrawerPresented: Bool?
    @State var availableWorkspaceWidth: CGFloat = .zero
    @State var filterResizeWidth: CGFloat?
    @State var filterResizeStartWidth: CGFloat?
    @State var filterResizeCursorActive = false
    @State var filterOverlayPreviousResponder: NSResponder?
    @FocusState var isFilterOverlayFocused: Bool
    @FocusState var isMessagesFocused: Bool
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
                showingSearch = false
                isSearchFocused = false
                showingFilter = false
                isBatchInspectorPresented = false
                isBatchInspectorDrawerPresented = nil
            }
        }
        .onChange(of: model.sidebarSelection) { _, selection in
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
                            // Keep the suppression outside importMessages: applying
                            // focusEffectDisabled inside its focusable content crashes
                            // SwiftUI during popover presentation on macOS 27.
                            importMessages.focusEffectDisabled()
                        }
                        .position(x: min(max(0, messagesAnchorX ?? geometry.size.width), geometry.size.width), y: 0)
                }
            }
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

            if showingFilter && mode.contentMode == .library {
                filterInspectorDrawer(width: resolvedFilterInspectorWidth)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else if shouldUseBatchInspectorDrawer {
                batchInspectorDrawer
                    .transition(.move(edge: .trailing).combined(with: .opacity))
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
        .animation(
            Animations.resolved(Animations.panelTransition, reduceMotion: reduceMotion),
            value: isBatchInspectorPresented
        )
        .animation(
            Animations.resolved(Animations.panelTransition, reduceMotion: reduceMotion),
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
