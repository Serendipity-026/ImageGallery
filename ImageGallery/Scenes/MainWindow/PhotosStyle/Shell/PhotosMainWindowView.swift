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

    @State private var showingMessages = false
    @State private var showingFilter = false
    @State private var isViewerInspectorPresented = false
    @State private var isBatchInspectorPresented = false
    @State private var isBatchInspectorDrawerPresented: Bool?
    @State private var availableWorkspaceWidth: CGFloat = .zero
    @State private var isViewerSidebarPresented = false
    @AppStorage(UserDefaultsKeys.viewerFilmstripVisible) private var isViewerFilmstripVisible = true
    /// Makes custom AppKit accessibility preferences observable to SwiftUI
    /// presentation modes as soon as macOS changes them.
    @State private var accessibilityDisplayPreferencesRevision = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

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

    private var importMessagesToolbarItem: some CustomizableToolbarContent {
        PhotosToolbarGroupItem(id: "import.messages") {
            PhotosToolbarCluster {
                Button { showingMessages.toggle() } label: {
                    Label("消息", systemImage: "bell")
                        .photosToolbarSymbol()
                        .overlay(alignment: .topTrailing) {
                            let count = model.importVM.sessionState.unreadReportIDs.count
                            if count > 0 {
                                Text(count > 99 ? "99+" : "\(count)")
                                    .font(Typography.caption2.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 4).padding(.vertical, 2)
                                    .background(.red, in: Capsule())
                                    .offset(x: 8, y: -7)
                            }
                        }
                    }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .accessibilityLabel("消息")
                .help("导入消息")
                .accessibilityIdentifier("importMessagesButton")
                .popover(isPresented: $showingMessages) { importMessages }
            }
        }
    }

    /// The inspector belongs to the same task surface as the selection it
    /// describes. Keeping it in-window avoids the detached utility panel and
    /// makes the grid remain available while a batch edit is in progress.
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

    /// Reserves the same trailing space and visual treatment as Viewer details.
    private var filterInspectorDrawer: some View {
        FilterPanelView(
            filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
            folders: folders,
            tags: tags,
            onCreateSmartFolder: {
                model.grid.pendingSmartFolderFilter = model.filterState
                model.grid.showingNewSmartFolderSheet = true
                showingFilter = false
            },
            onClose: { showingFilter = false },
            isSidebar: true
        )
        .frame(width: PhotoInfoInspectorMetrics.idealWidth)
        .frame(maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                .fill(reduceTransparency ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor)) : AnyShapeStyle(.regularMaterial))
        }
        .overlay {
            RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                .strokeBorder(.primary.opacity(increaseContrastOverride ? 0.9 : 0.12), lineWidth: increaseContrastOverride ? BorderWidth.standard : 1)
        }
        .shadow(color: Elevation.elevated.color, radius: Elevation.elevated.radius, x: Elevation.elevated.x, y: Elevation.elevated.y)
        .padding(Spacing.md)
        .frame(width: PhotoInfoInspectorMetrics.floatingDrawerWidth)
        .frame(maxHeight: .infinity)
    }

    /// Batch edits use the same edge-attached inspector treatment as Viewer
    /// details. Keeping it flush with the window's trailing edge lets the
    /// system material and divider establish hierarchy without introducing a
    /// second floating-card language beside the Library grid.
    private var batchInspectorDrawer: some View {
        batchInspectorContent(showsHeader: true)
            .frame(
                minWidth: PhotoInfoInspectorMetrics.minimumWidth,
                idealWidth: PhotoInfoInspectorMetrics.idealWidth,
                maxWidth: PhotoInfoInspectorMetrics.maximumWidth,
                maxHeight: .infinity
            )
            .background(.regularMaterial)
            .overlay(alignment: .leading) {
                Divider()
            }
            .frame(width: PhotoInfoInspectorMetrics.idealWidth)
            .frame(maxHeight: .infinity)
    }

    @ToolbarContentBuilder
    private var routedToolbar: some CustomizableToolbarContent {
        switch mode.toolbarMode {
        case .library:
            if !usesContextWorkspaceToolbar {
                // Each action is its own customizable toolbar item.
                PhotosToolbarGroupItem(id: "library.import") {
                    Button(action: { model.importVM.startImport() }) {
                        Label(Copy.toolbarImport, systemImage: IconNames.squareAndArrowDown).photosToolbarSymbol()
                    }
                    .photosToolbarButtonControl().photosToolbarClusterControl()
                    .help(Copy.toolbarImport).accessibilityLabel(Copy.toolbarImport)
                    .accessibilityIdentifier("libraryToolbarImport")
                }
                PhotosToolbarGroupItem(id: "library.export") {
                    Button(action: { model.grid.batchExport() }) {
                        Label(Copy.toolbarExport, systemImage: IconNames.squareAndArrowUp).photosToolbarSymbol()
                    }
                    .photosToolbarButtonControl().photosToolbarClusterControl()
                    .disabled(model.grid.selectedPhotosInVisible.isEmpty)
                    .help(Copy.toolbarExport).accessibilityLabel(Copy.toolbarExport)
                    .accessibilityIdentifier("libraryToolbarExport")
                }

                PhotosToolbarGroupItem(id: "library.delete") {
                    PhotosToolbarDeleteAction(
                        hasSelection: !model.grid.selectedPhotosInVisible.isEmpty,
                        onDelete: { model.grid.handleDelete() }
                    )
                }

                importMessagesToolbarItem

                LibraryToolbar(
                    thumbnailSize: Binding(get: { model.grid.thumbnailSize }, set: { model.grid.thumbnailSize = $0 }),
                    sortOption: Binding(get: { model.grid.sortOption }, set: { model.grid.sortOption = $0 }),
                    viewMode: Binding(get: { model.viewMode }, set: { model.viewMode = $0 }),
                    filterState: Binding(get: { model.filterState }, set: { model.filterState = $0 }),
                    showingFilter: $showingFilter,
                    folders: folders,
                    tags: tags,
                    onCreateSmartFolder: {
                        model.grid.pendingSmartFolderFilter = model.filterState
                        model.grid.showingNewSmartFolderSheet = true
                        showingFilter = false
                    },
                    zoomIn: { model.grid.zoomIn() },
                    zoomOut: { model.grid.zoomOut() }
                )

                // Selection actions stay mounted while their enabled state changes.
                let selectedCount = model.grid.selectedPhotosInVisible.count
                PhotosToolbarGroupItem(id: "library.selectionInfo") {
                    NativePhotosToolbarSelectionControls(
                        control: .info,
                        actions: .make(for: model) {
                            photoDetailCommands.openBatchInspector += 1
                        },
                        selectedCount: selectedCount,
                        isInDuplicatesMode: model.sidebarSelection == .duplicates,
                        albums: PhotoSelectionContextPresentation.albums(
                            folders: model.grid.folders,
                            albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
                            selected: model.grid.selectedPhotosInVisible
                        ),
                        tags: PhotoSelectionContextPresentation.tags(
                            allTags: model.grid.allTags,
                            selected: model.grid.selectedPhotosInVisible
                        )
                    )
                }
                PhotosToolbarGroupItem(id: "library.selectionMore") {
                    NativePhotosToolbarSelectionControls(
                        control: .more,
                        actions: .make(for: model) {
                            photoDetailCommands.openBatchInspector += 1
                        },
                        selectedCount: selectedCount,
                        isInDuplicatesMode: model.sidebarSelection == .duplicates,
                        albums: PhotoSelectionContextPresentation.albums(
                            folders: model.grid.folders,
                            albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
                            selected: model.grid.selectedPhotosInVisible
                        ),
                        tags: PhotoSelectionContextPresentation.tags(
                            allTags: model.grid.allTags,
                            selected: model.grid.selectedPhotosInVisible
                        )
                    )
                }
            }
        case .viewer:
            let photo = model.grid.immersivePhoto
            ViewerToolbar(
                actions: .make(
                    commandTokens: $photoDetailCommands,
                    dismiss: { photoDetailCommands.dismiss += 1 },
                    share: {
                        guard !model.grid.shouldThrottleShareRequest() else { return }
                        let urls = model.grid.shareSelectedURLs()
                        guard !urls.isEmpty else { return }
                        model.grid.sharingURLs = urls
                    },
                    rotateLeft: { model.grid.rotateSelected(clockwise: false) },
                    rotateRight: { model.grid.rotateSelected(clockwise: true) },
                    addToAlbum: addCurrentTriagePhoto(to:)
                ),
                context: ViewerToolbarContext(
                    rating: photo?.rating ?? 0,
                    isInspectorPresented: isViewerInspectorPresented,
                    isFilmstripVisible: isViewerFilmstripVisible
                ),
                isEnabled: photo != nil,
                albums: folders,
                isTriageSession: model.sidebarSelection == .unfiled
            )
        case .recycleBinViewer:
            RecycleBinViewerToolbar(
                actions: RecycleBinViewerToolbarActions(
                    dismiss: { photoDetailCommands.dismiss += 1 },
                    restore: { model.grid.restoreSelectedFromTrash() },
                    requestPermanentDelete: { model.grid.requestPermanentDeleteSelected() }
                ),
                isEnabled: model.grid.immersivePhoto?.isInTrash == true
            )
        case .recycleBin:
            RecycleBinToolbar(
                selectedCount: model.grid.selectedPhotosInVisible.filter(\.isInTrash).count,
                trashedCount: model.grid.trashedCount,
                actions: RecycleBinToolbarActions(
                    restoreSelected: { model.grid.restoreSelectedFromTrash() },
                    requestPermanentDeleteSelected: { model.grid.requestPermanentDeleteSelected() },
                    requestEmptyTrash: { model.grid.showingEmptyTrashConfirm = true }
                )
            )
        }
    }

    /// Album, tag, and duplicate-review destinations own their search and
    /// actions in their own toolbar items. Leaving the photo-browser toolbar
    /// in place there created two searches with different scopes and exposed
    /// filters, view modes, and sorting that did not describe the page.
    private var usesContextWorkspaceToolbar: Bool {
        switch model.sidebarSelection {
        case .albums, .tags, .duplicates:
            true
        default:
            false
        }
    }

    private var feedbackOverlay: some View {
        VStack(spacing: 0) {
            statusFeedback
            Spacer(minLength: 0)
            importSessionFeedback
            exportFeedback
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.lg)
    }

    @ViewBuilder
    private var statusFeedback: some View {
        VStack(spacing: Spacing.sm) {
            // Persistent storage failures take precedence over transient toasts.
            if let storageError = model.storageErrorMessage {
                StorageErrorBanner(
                    message: storageError,
                    onRetry: onRetryStorage,
                    onDismiss: onDismissStorageError
                )
                .transition(MotionTransitions.topStatus)
            } else if let toast = model.toastQueue.first {
                ToastView(
                    message: toast.message,
                    type: toast.type,
                    duration: toast.duration.seconds,
                    onDismiss: onToastDismiss,
                    undoAction: toast.undoAction,
                    action: toast.action
                )
                .id(toast.id)
                .transition(MotionTransitions.topStatus)
            }
        }
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth)
        .frame(maxWidth: .infinity)
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.storageErrorMessage
        )
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.toastQueue.first?.id
        )
    }

    @ViewBuilder
    private var importSessionFeedback: some View {
        Group {
            if mode.contentMode == .library {
                if let progress = model.importVM.importProgress {
                    ImportProgressBanner(
                        progress: progress,
                        onCancel: { model.importVM.cancelImport() }
                    )
                    .transition(MotionTransitions.bottomStatus)
                }
            }
        }
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth)
        .frame(maxWidth: .infinity)
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.importVM.importProgress != nil
        )
    }

    @ViewBuilder
    private var exportFeedback: some View {
        // The `Group` is load-bearing: modifiers cannot be chained onto a bare
        // `if` statement inside a ViewBuilder — `.animation` attached to one has
        // no contextual type and fails to compile.
        Group {
            if mode.contentMode == .library {
                if let progress = model.grid.exportProgress {
                    ExportProgressBanner(
                        progress: progress,
                        onCancel: { model.grid.cancelExport() }
                    )
                    .transition(MotionTransitions.bottomStatus)
                }
            }
        }
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.grid.exportProgress != nil
        )
    }

    private var importMessages: some View {
        let state = model.importVM.sessionState
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("导入消息").font(Typography.headline)
                Spacer()
                Button("全部清除") { state.reports.removeAll(); state.unreadReportIDs.removeAll() }
                    .disabled(state.reports.isEmpty)
            }
            if state.reports.isEmpty {
                Text("暂无消息").foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 70)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(state.reports) { report in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(importMessageSummary(report))
                                        .accessibilityIdentifier("importMessageSummary")
                                    Spacer()
                                    Button { state.reports.removeAll { $0.id == report.id }; state.unreadReportIDs.remove(report.id) } label: { Image(systemName: "xmark") }
                                        .buttonStyle(.plain).help("清除此消息").accessibilityLabel("清除此消息")
                                }
                                Text(report.finishedAt, format: .dateTime.year().month().day().hour().minute())
                                    .font(Typography.caption).foregroundStyle(.secondary)
                                if report.failedCount > 0 {
                                    DisclosureGroup("查看失败详情（\(report.failedCount)）") {
                                        VStack(alignment: .leading, spacing: 8) {
                                            ForEach(report.entries.filter { $0.outcome == .failed }) { entry in
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(entry.filename).font(Typography.caption.weight(.medium)).textSelection(.enabled)
                                                    Text(entry.reason ?? "导入失败").font(Typography.caption).foregroundStyle(.secondary).textSelection(.enabled)
                                                    if let request = entry.retryRequest {
                                                        Button("重试此图片") {
                                                            showingMessages = false
                                                            NotificationCenter.default.post(
                                                                name: .pendingWebImageImport,
                                                                object: WebImageImportBatch(requests: [request])
                                                            )
                                                        }
                                                        .disabled(state.progress != nil || state.duplicateCheck != nil)
                                                        .accessibilityIdentifier("importMessageRetry")
                                                    }
                                                }.frame(maxWidth: .infinity, alignment: .leading)
                                            }
                                            if report.entries.contains(where: { $0.outcome == .failed && $0.retryRequest == nil }) {
                                                Button("重新选择文件导入…") {
                                                    showingMessages = false
                                                    model.importVM.startImport()
                                                }
                                                .disabled(state.progress != nil || state.duplicateCheck != nil)
                                                .help("重新选择需要导入的文件")
                                                .accessibilityIdentifier("importMessageSelectFiles")
                                            }
                                            if state.progress != nil || state.duplicateCheck != nil {
                                                Text(String(localized: "importRetryBusy", defaultValue: "请先完成或取消当前导入，再重试失败的图片。"))
                                                    .font(Typography.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }.padding(.top, 6)
                                    }
                                }
                            }
                            Divider()
                        }
                    }
                }.frame(maxHeight: 360)
            }
        }
        .padding().frame(width: 360)
        .onAppear { state.unreadReportIDs.removeAll() }
        .onChange(of: state.reports.first?.id) { _, _ in
            if showingMessages { state.unreadReportIDs.removeAll() }
        }
    }

    private func importMessageSummary(_ report: ImportReport) -> String {
        var parts: [String] = []
        if report.importedCount > 0 {
            parts.append(String.localizedStringWithFormat(String(localized: "importMessageImported", defaultValue: "已导入 %lld 张"), report.importedCount))
        }
        if report.failedCount > 0 {
            parts.append(String.localizedStringWithFormat(String(localized: "importMessageFailed", defaultValue: "%lld 张失败"), report.failedCount))
        }
        if report.skippedCount > 0 {
            parts.append(String.localizedStringWithFormat(String(localized: "importMessageSkipped", defaultValue: "跳过 %lld 张"), report.skippedCount))
        }
        if report.cancelledCount > 0 {
            parts.append(String.localizedStringWithFormat(String(localized: "importMessageCancelled", defaultValue: "取消 %lld 张"), report.cancelledCount))
        }
        return parts.isEmpty ? String(localized: "importMessageEmptyResult", defaultValue: "没有图片需要导入") : parts.joined(separator: " · ")
    }

    private var shouldUseBatchInspectorDrawer: Bool {
        guard isBatchInspectorPresented, mode.contentMode == .library else { return false }
        if let isBatchInspectorDrawerPresented {
            return isBatchInspectorDrawerPresented
        }
        return LibraryInspectorPresentationPolicy.shouldShowDrawer(
            availableWidth: availableWorkspaceWidth,
            isRequested: true
        )
    }

    private var shouldPresentFloatingBatchInspector: Bool {
        isBatchInspectorPresented && mode.contentMode == .library && !shouldUseBatchInspectorDrawer
    }

    private func updateAvailableWorkspaceWidth(_ width: CGFloat) {
        // Ignore sub-point resize noise. Without this guard a live window drag
        // repeatedly asks SwiftUI to reconsider an unchanged inspector route,
        // which can make the canvas feel less settled at the breakpoint.
        guard width.isFinite, width > 0,
              abs(availableWorkspaceWidth - width) >= 0.5 else { return }
        availableWorkspaceWidth = width
        synchronizeBatchInspectorPresentation()
    }

    private func synchronizeBatchInspectorPresentation() {
        guard isBatchInspectorPresented, mode.contentMode == .library else {
            isBatchInspectorDrawerPresented = nil
            return
        }
        // GeometryReader may momentarily report zero while the split view is
        // being installed. Preserve the previous route until a real width is
        // available, preventing a spurious panel hop during window setup.
        guard availableWorkspaceWidth > 0 else { return }
        let shouldUseDrawer = LibraryInspectorPresentationPolicy.shouldShowDrawer(
            availableWidth: availableWorkspaceWidth,
            isRequested: true,
            isCurrentlyShown: isBatchInspectorDrawerPresented
        )
        guard isBatchInspectorDrawerPresented != shouldUseDrawer else { return }
        isBatchInspectorDrawerPresented = shouldUseDrawer
    }

    private func batchInspectorContent(showsHeader: Bool) -> some View {
        BatchPhotoInfoInspectorView(
            photos: model.grid.selectedPhotosInVisible,
            metadataByPhotoID: model.grid.metadataByPhotoID,
            albums: model.grid.folders,
            albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
            tags: model.grid.allTags,
            onSetRating: { model.grid.batchSetRating($0) },
            onSetColorLabel: { model.grid.batchSetColorLabel($0) },
            onSetCaptureDate: { date in
                _ = model.grid.updateCaptureDate(for: model.grid.selectedPhotosInVisible, to: date)
            },
            onSetTagMembership: { tag, shouldContain in
                _ = model.grid.batchSetTagMembership(tag, shouldContain: shouldContain)
            },
            onSetAlbumMembership: { album, shouldContain in
                model.grid.batchSetAlbumMembership(album, shouldBelong: shouldContain)
            },
            showsHeader: showsHeader,
            onClose: { isBatchInspectorPresented = false }
        )
    }

    private func addCurrentTriagePhoto(to album: Folder) {
        guard model.sidebarSelection == .unfiled,
              let current = model.grid.immersivePhoto else { return }
        let photos = model.grid.visiblePhotos
        let currentIndex = photos.firstIndex(where: { $0.id == current.id })
        let nextPhoto: Photo? = {
            guard let currentIndex else { return nil }
            if currentIndex + 1 < photos.count {
                return photos[currentIndex + 1]
            }
            if currentIndex > 0 {
                return photos[currentIndex - 1]
            }
            return nil
        }()

        model.grid.selection = model.grid.selection.selectingSingle(current.id)
        model.grid.batchAdd(to: album)

        if let nextPhoto,
           model.grid.visiblePhotos.contains(where: { $0.id == nextPhoto.id }) {
            model.grid.enterImmersive(nextPhoto)
        } else {
            model.grid.exitImmersive()
        }
    }

}

/// Preserves the Library's collection canvas when batch details are opened in
/// a compact main window. The drawer uses the same 320pt readable measure as
/// the Viewer inspector, but yields before the Library's 500pt detail area is
/// compressed below its own minimum.
nonisolated enum LibraryInspectorPresentationPolicy {
    static let drawerCollapseWidth = LayoutMetrics.mainContentMinWidth + PhotoInfoInspectorMetrics.idealWidth
    static let presentationHysteresis: CGFloat = 24

    static func shouldShowDrawer(
        availableWidth: CGFloat,
        isRequested: Bool,
        isCurrentlyShown: Bool? = nil
    ) -> Bool {
        guard isRequested, !availableWidth.isNaN else { return false }
        let threshold: CGFloat
        switch isCurrentlyShown {
        case true:
            threshold = drawerCollapseWidth - presentationHysteresis
        case false:
            threshold = drawerCollapseWidth + presentationHysteresis
        case nil:
            threshold = drawerCollapseWidth
        }
        return availableWidth >= threshold
    }
}
