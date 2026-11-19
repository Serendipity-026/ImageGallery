import Foundation
import SwiftUI

struct PhotosMainContentView: View {
    @Bindable var model: ContentViewModel
    let mode: MainWindowMode
    let gridLayoutState: NativePhotoGridLayoutState
    @Binding var isDropTargeted: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding var photoDetailCommands: PhotoDetailCommandTokens
    @Binding var isViewerInspectorPresented: Bool
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void

    @SceneStorage("triageWorkspace.baselineCount") private var triageBaselineCount = 0
    @SceneStorage("triageWorkspace.resumePhotoID") private var triageResumePhotoID: String?
    /// Each sidebar scope owns its own return point. Keeping this scene-local
    /// avoids changing the library schema while still restoring places after
    /// a window is hidden, reopened, or the user returns from Viewer.
    @SceneStorage("photosMain.scrollAnchorsByContext") private var storedScrollAnchors = ""

    @State private var sharedTransition = PhotoViewerTransitionState()
    @State private var sharedTransitionTask: Task<Void, Never>?
    /// 列表没有可查询的可见行，由每一行自己登记位置。
    @State private var listTransitionSources = PhotoListTransitionSources()
    /// 本次关闭是否已经由 `exitViewer()` 决策。`onChange` 的兜底路径靠它
    /// 让开，避免把已经选好的方向（淡出）翻回飞回旧位置。
    @State private var isExitPrepared = false

    var body: some View {
        VStack(spacing: 0) {
            // 拆成两层：ZStack 本身已经够复杂，再叠 overlay/environment
            // 会让类型检查超时，也会顶到视图复杂度门禁。
            browsingLayer(isViewerPresented: isViewerPresented)
                .overlay { sharedTransitionOverlay }
                .environment(sharedTransition)
        }
        .background {
            if isViewerPresented {
                Surface.viewerCanvas
            }
        }
        .toolbar {
            triageToolbar
        }
        .animation(
            Animations.resolved(Animations.emptyStateReveal, reduceMotion: reduceMotion),
            value: isLibraryEmptyStatePresented
        )
        .onChange(of: isViewerPresented) { _, presented in
            if presented {
                beginSharedElementTransition()
            } else {
                cancelSharedElementTransition()
            }
        }
        .onChange(of: model.grid.immersivePhotoID) { _, photoID in
            // 翻页或点胶片带：上一张的飞行图必须立刻退场，否则会盖在新照片上。
            //
            // 退出时这里也会变成 nil，但那是关闭流程，不是换照片 —— 此时
            // 反向飞行刚刚准备好，把状态清掉等于让退出动画消失。
            guard let photoID else { return }
            sharedTransition.invalidate(ifNot: photoID)
        }
        .onAppear {
            restoreBrowsingAnchorIfNeeded()
            synchronizeTriageSession()
        }
        .onChange(of: model.sidebarSelection) { _, newSelection in
            synchronizeTriageSession()
            restoreBrowsingAnchor(for: newSelection)
            // 反向飞行途中换了侧栏：那一格已经被别的照片占据，继续飞过去
            // 会落在别人身上。
            if sharedTransition.isReversing {
                sharedTransitionTask?.cancel()
                sharedTransition.reset()
            }
        }
        .onChange(of: model.grid.visiblePhotos.count) { _, _ in
            synchronizeTriageSession()
        }
        .onChange(of: model.grid.scrollAnchorPhotoID) { _, newValue in
            guard let newValue else { return }
            storeBrowsingAnchor(newValue, for: model.sidebarSelection)
        }
    }

    /// 网格/列表与查看器的叠放关系。查看器是覆盖层，底层浏览内容保持挂载，
    /// 返回时不需要重建 NSCollectionView。
    private func browsingLayer(isViewerPresented: Bool) -> some View {
        let hidesBrowsingContent = isViewerPresented || isLibraryEmptyStatePresented
        return ZStack {
            // Keep the native collection/list instance mounted while Viewer is
            // presented. Recreating NSCollectionView on dismissal first drew
            // its default offset and then scrolled the selected item into view,
            // which caused both the flash and the apparent thumbnail jump.
            contentModeView
                // An empty-state presentation replaces browsing content just
                // as completely as Viewer does. Keep the retained grid/list
                // mounted for a smooth return, but remove it from pointer,
                // keyboard and VoiceOver traversal while its visible
                // replacement owns the page.
                .allowsHitTesting(!hidesBrowsingContent && !sharedTransition.isReversing)
                .accessibilityHidden(hidesBrowsingContent)
                .environment(listTransitionSources)

            if isLibraryEmptyStatePresented {
                libraryEmptyState
                    .transition(.opacity)
                    .zIndex(1)
            }

            if isViewerPresented {
                // 背景单独一层：飞行期间查看器内容要让位给覆盖层，但画布不能
                // 跟着一起透明，否则缩略图会飞在网格上，背景消失得很突兀。
                Surface.viewerCanvas
                    .zIndex(1)

                // 飞行期间为 0：此刻屏幕上只能有覆盖层那一份像素。否则看到的
                // 是「大图已经画好，另有一张小图叠在上面飞」——两个东西。
                immersivePhotoStack
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Surface.viewerCanvas)
                    .opacity(sharedTransition.viewerOpacity)
                    // 显式声明动画：交接那一刻 viewerOpacity 0→1 与覆盖层
                    // opacity 1→0 必须同速交叉淡化。靠 finish 里的 withAnimation
                    // 传播 @Observable 计算属性，跨事务时不保证插值；这里直接
                    // 绑定，任何导致 viewerOpacity 变化的路径都平滑过渡。
                    .animation(.easeOut(duration: 0.12), value: sharedTransition.viewerOpacity)
                    .allowsHitTesting(!sharedTransition.isFlying)
                    .zIndex(2)
            }
        }
    }

    /// 飞行中的那张图盖在查看器之上：它是从缩略图带过来的同一份像素，
    /// 用来遮住查看器自己的加载态和落位，避免「白一下」。
    ///
    /// 常驻挂载而不是按需插入：`ScreenRectReader` 要等一次 layout 才量得出
    /// 容器屏幕矩形，按需插入时第一帧量到的是 `.zero`，图会从窗口左上角
    /// 飞进来。常驻之后，打开的那一瞬间它已经知道自己在哪里。
    private var sharedTransitionOverlay: some View {
        PhotoViewerSharedTransitionOverlay(
            state: sharedTransition,
            // 双击时已经算好的起点，在查看器挂载之前不能画，
            // 否则图会孤零零浮在网格上。
            isVisible: isViewerPresented || sharedTransition.isReversing
        )
    }

    private var immersivePhotoStack: some View {
        ImmersivePhotoStackWrapper(
            immersiveBinding: Binding(get: { model.grid.immersivePhotoID }, set: { model.grid.immersivePhotoID = $0 }),
            snapshot: model.grid.immersivePhotos,
            metadataByPhotoID: model.grid.metadataByPhotoID,
            albumNamesByPhotoID: model.grid.albumNamesByPhotoID,
            albums: model.grid.folders,
            albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
            tags: model.grid.allTags,
            commandTokens: photoDetailCommands,
            isInspectorPresented: $isViewerInspectorPresented,
            presentationContext: model.sidebarSelection == .recentlyDeleted ? .recentlyDeleted : .library,
            onDismiss: { exitViewer() },
            onPrevious: { model.grid.goPrev() },
            onNext: { model.grid.goNext() },
            onDelete: { photo in
                if model.sidebarSelection == .recentlyDeleted {
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    model.grid.requestPermanentDeleteSelected()
                } else {
                    // 照片被删掉了，没有可以飞回去的格子。
                    sharedTransitionTask?.cancel()
                    sharedTransition.reset()
                    model.immersiveDelete(photo: photo)
                    model.grid.exitImmersive()
                }
            },
            onRestore: { photo in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.restoreSelectedFromTrash()
            },
            onError: { message in model.showToast(message, type: .error) },
            onFavorite: { photo in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.batchToggleFavorite()
            },
            onRating: { photo, rating in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.batchSetRating(rating)
            },
            onUpdateNote: { photo, note in
                model.grid.updateNote(for: photo, to: note)
            },
            onUpdateCaptureDate: { photo, date in
                model.grid.updateCaptureDate(for: photo, to: date)
            },
            onSetTagMembership: { photo, tag, shouldContain in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                _ = model.grid.batchSetTagMembership(tag, shouldContain: shouldContain)
            },
            onSetAlbumMembership: { photo, album, shouldContain in
                model.grid.setAlbumMembership(for: [photo], album: album, shouldBelong: shouldContain)
            }
        )
    }

    @ViewBuilder
    private var contentModeView: some View {
        if model.grid.filterDuplicates {
            DuplicateReviewView(model: model)
        } else if model.sidebarSelection == .albums {
            AlbumOverviewView(
                albums: model.grid.folders,
                photosByID: model.grid.overviewPhotosByID,
                photoIDsByAlbumID: model.grid.photoIDsByAlbumID,
                settings: model.settings,
                onOpenAlbum: { model.sidebarSelection = .folder($0) },
                onCreateAlbum: {
                    model.grid.newFolderName = ""
                    model.grid.showingNewFolderAlert = true
                },
                onRenameAlbum: { model.prepareRenameFolder($0) }
            )
        } else if model.sidebarSelection == .tags {
            TagOverviewView(
                tags: model.grid.allTags,
                activePhotoCountByTagID: model.grid.activePhotoCountByTagID,
                onOpenTag: { model.sidebarSelection = .tag($0) },
                onCreateTag: {
                    model.grid.newTagName = ""
                    model.grid.showingNewTagAlert = true
                },
                onRenameTag: { model.prepareRenameTag($0) },
                onDeleteTag: { model.deleteTag($0) },
                onMergeTag: { model.mergeTag($0, into: $1) }
            )
        } else {
            switch model.viewMode {
            case .grid:
                gridView
            case .list:
                listView
            @unknown default:
                gridView
            }
        }
    }

    @ToolbarContentBuilder
    private var triageToolbar: some ToolbarContent {
        if mode.contentMode != .viewer, model.sidebarSelection == .unfiled {
            ToolbarItem(id: "workspace.triage", placement: .primaryAction) {
                let status = triageStatus
                let text = triageStatusText(status)
                HStack(spacing: Spacing.sm) {
                    WorkspaceStatusBadge(
                        label: Copy.workspaceProgressLabel,
                        value: "\(status.completed)/\(status.total)",
                        detail: text,
                        accessibilityIdentifier: "triageWorkspaceStatus"
                    )

                    if status.remaining > 0 {
                        Button(status.completed == 0 ? Copy.triageWorkspaceStart : Copy.triageWorkspaceContinue) {
                            continueTriageSession()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .accessibilityIdentifier("triageWorkspaceContinue")
                    }
                }
            }
        }
    }

    private var triageStatus: TriageStatus {
        let remaining = model.grid.visiblePhotos.count
        let total = max(triageBaselineCount, remaining)
        return TriageStatus(
            completed: max(0, total - remaining),
            total: total,
            remaining: remaining
        )
    }

    private func triageStatusText(_ status: TriageStatus) -> String {
        guard status.total > 0 else { return Copy.triageWorkspaceTitle }
        guard status.remaining > 0 else { return Copy.triageWorkspaceComplete }
        return "\(Copy.triageWorkspaceProgress(completed: status.completed, total: status.total)) · \(Copy.triageWorkspaceRemaining(status.remaining))"
    }

    private var gridView: some View {
        let photos = model.grid.visiblePhotos
        return ZStack {
            NativePhotosCollectionGrid(
                    layoutState: gridLayoutState,
                    photos: photos,
                    selection: Binding(
                        get: { model.grid.selection },
                        set: {
                            model.grid.keyboardFocusedPhotoID = nil
                            model.grid.selection = $0
                        }
                    ),
                    thumbnailSize: model.grid.thumbnailSize,
                    spacing: model.settings.thumbnailSpacing,
                    cornerRadius: model.settings.thumbnailCornerRadius,
                    showFilename: model.settings.showFilename,
                    showRatingBadge: model.settings.showFavoriteBadge,
                    thumbnailCacheQuality: ThumbnailCacheQuality(rawValue: model.settings.thumbnailCacheQuality) ?? .defaultValue,
                    thumbnailRefreshTokens: model.grid.thumbnailRefreshTokens,
                    thumbnailRefreshRevision: model.grid.thumbnailRefreshRevision,
                    visiblePhotosRevision: model.grid.visiblePhotosRevision,
                    unavailablePhotoIDs: model.unavailablePhotoIDs,
                    keyboardFocusedPhotoID: model.grid.keyboardFocusedPhotoID,
                    onDeleteCommand: { model.grid.handleDelete() },
                    scrollAnchorPhotoID: model.grid.scrollAnchorPhotoID,
                    onScrollAnchorChange: { id in
                        guard let id else { return }
                        model.grid.scrollAnchorPhotoID = id.uuidString
                    },
                    onKeyboardFocusChange: { model.grid.keyboardFocusedPhotoID = $0 },
                    isDropTargeted: $isDropTargeted,
                    onDrop: onDrop,
                    onDoubleTap: { photo in
                        openPhoto(photo)
                    },
                    contextMenuActions: photoContextMenuActions,
                    onRelink: { photo in
                        model.relinkUnavailablePhoto(photo)
                    }
            )
            // The collection view owns its own high-frequency layout and
            // snapshot changes. Do not let an unrelated parent animation
            // interpolate its rows during a filter or sidebar update.
            .transaction { transaction in
                transaction.animation = nil
            }

        }
    }

    /// Every browsing layout resolves contextual actions from the same live
    /// selection. A right-click on an unselected photo narrows selection to
    /// that photo; a right-click inside an existing multi-selection preserves
    /// the group for batch organization.
    private var photoContextMenuActions: NativePhotoContextMenuActions {
        let toolbarActions = NativePhotosToolbarActions.make(for: model)
        let selected = model.grid.selectedPhotosInVisible
        return NativePhotoContextMenuActions(
            albums: PhotoSelectionContextPresentation.albums(
                folders: model.grid.folders,
                albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
                selected: selected
            ),
            tags: PhotoSelectionContextPresentation.tags(
                allTags: model.grid.allTags,
                selected: selected
            ),
            prepareSelection: { photo in
                guard !model.grid.selection.selectedIDs.contains(photo.id) else { return }
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
            },
            selectionContainsPhoto: { model.grid.selection.selectedIDs.contains($0.id) },
            photoIsInAlbum: { photo, albumID in
                model.grid.albumIDsByPhotoID[photo.id]?.contains(albumID) == true
            },
            photoHasTag: { photo, tagID in
                photo.tags.contains(where: { $0.id == tagID })
            },
            isSelectionFavorited: {
                let selected = model.grid.selectedPhotosInVisible
                return !selected.isEmpty && selected.allSatisfy(\.isFavoriteComputed)
            },
            commonSelectionRating: {
                let ratings = Set(model.grid.selectedPhotosInVisible.map(\.rating))
                return ratings.count == 1 ? ratings.first : nil
            },
            favoriteSelection: toolbarActions.favoriteSelection,
            setSelectionRating: toolbarActions.setSelectionRating,
            rotateSelectionLeft: toolbarActions.rotateSelectionLeft,
            rotateSelectionRight: toolbarActions.rotateSelectionRight,
            shareSelection: toolbarActions.shareSelection,
            setSelectionAlbumMembership: { folderID, shouldBelong in
                guard let folder = model.grid.folders.first(where: { $0.id == folderID }) else { return }
                if shouldBelong {
                    model.grid.batchAdd(to: folder)
                } else {
                    model.grid.batchRemove(from: folder)
                }
            },
            setSelectionTagMembership: { tagID, shouldContain in
                guard let tag = model.grid.allTags.first(where: { $0.id == tagID }) else { return }
                _ = model.grid.batchSetTagMembership(tag, shouldContain: shouldContain)
            },
            adjustCaptureDate: { model.grid.presentCaptureDateEditor() },
            canSetSelectionAsAlbumCover: {
                model.grid.currentFolder != nil && model.grid.selectedPhotosInVisible.count == 1
            },
            setSelectionAsAlbumCover: { photo in
                guard let album = model.grid.currentFolder else { return }
                model.settings.albumCoverPhotoIDs[album.id.uuidString] = photo.id.uuidString
            },
            showInfo: { photo in
                if model.grid.selectedPhotosInVisible.count > 1 {
                    photoDetailCommands.openBatchInspector += 1
                } else {
                    model.grid.enterImmersive(photo)
                    photoDetailCommands.toggleInspector += 1
                }
            },
            revealSelectionInFinder: toolbarActions.revealSelectionInFinder,
            isPhotoUnavailable: { model.unavailablePhotoIDs.contains($0.id) },
            relinkPhoto: { model.relinkUnavailablePhoto($0) },
            deleteSelection: toolbarActions.deleteSelection
        )
    }

    private func restoreBrowsingAnchorIfNeeded() {
        restoreBrowsingAnchor(for: model.sidebarSelection)
    }

    private func restoreBrowsingAnchor(for selection: SidebarSelection?) {
        let key = (selection ?? .all).browsingRestorationKey
        let anchors = decodedScrollAnchors
        let visiblePhotoIDs = Set(model.grid.visiblePhotos.map { $0.id.uuidString })
        if let anchor = BrowsingAnchorRestorationPolicy.restoredAnchor(
            storedAnchor: anchors[key],
            legacyAnchor: model.grid.scrollAnchorPhotoID,
            hasStoredContexts: !anchors.isEmpty,
            visiblePhotoIDs: visiblePhotoIDs
        ) {
            model.grid.scrollAnchorPhotoID = anchor
        } else {
            // A new scope starts predictably at its beginning. This also
            // replaces a stale anchor for a deleted or filtered-out photo.
            model.grid.scrollAnchorPhotoID = model.grid.visiblePhotos.first?.id.uuidString
        }
    }

    private func storeBrowsingAnchor(_ photoID: String, for selection: SidebarSelection?) {
        var anchors = decodedScrollAnchors
        anchors[(selection ?? .all).browsingRestorationKey] = photoID
        // Bound this small scene-restoration payload: deleted albums and tags
        // must not accumulate an unbounded set of stale anchors.
        if anchors.count > 48 {
            anchors = Dictionary(anchors.sorted { $0.key < $1.key }.suffix(48), uniquingKeysWith: { _, latest in latest })
        }
        guard let data = try? JSONEncoder().encode(anchors),
              let encoded = String(data: data, encoding: .utf8) else { return }
        storedScrollAnchors = encoded
    }

    private var decodedScrollAnchors: [String: String] {
        guard let data = storedScrollAnchors.data(using: .utf8),
              let anchors = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return anchors
    }

    private var isLibraryEmptyStatePresented: Bool {
        !model.grid.filterDuplicates
            && !isViewerPresented
            && model.grid.visiblePhotos.isEmpty
    }

    private var isViewerPresented: Bool {
        mode.contentMode == .viewer
    }

    private var libraryEmptyState: some View {
        let presentation = LibraryEmptyStateResolver.resolve(
            isRecycleBin: mode == .recycleBin,
            searchText: model.grid.presentedSearchText,
            hasActiveFilters: model.filterState.isActive,
            sidebarSelection: model.sidebarSelection,
            folderName: model.grid.currentFolder?.name,
            tagName: model.grid.currentTag?.name,
            trashRetentionDays: model.settings.trashRetentionDays
        )
        return EmptyStateView(
            icon: presentation.icon,
            title: presentation.title,
            subtitle: presentation.subtitle,
            style: .neutral,
            primaryAction: emptyStateAction(for: presentation.action),
            secondaryAction: emptyStateAction(for: presentation.secondaryAction),
            useNativeStyle: true
        )
        // The retained grid/list remains mounted for a smooth return, but an
        // empty state is a full page replacement. Give it the same native
        // canvas as the Library so thumbnails cannot show through around the
        // centered ContentUnavailableView during or after its transition.
        .background(Surface.canvas)
        .accessibilityIdentifier("libraryEmptyState")
    }

    private func emptyStateAction(for action: LibraryEmptyStateAction?) -> EmptyStateView.Action? {
        guard let action else { return nil }
        switch action {
        case .importPhotos:
            return .init(label: Copy.importAction, systemImage: IconNames.squareAndArrowDown) {
                model.importVM.startImport()
            }
        case .clearSearch:
            return .init(label: Copy.clearSearch, systemImage: IconNames.xmarkCircle) {
                model.grid.searchText = ""
            }
        case .clearFilters:
            return .init(label: Copy.activeFiltersClear, systemImage: IconNames.xmarkCircle) {
                model.setFilterState(.empty)
            }
        case .showAll:
            return .init(label: Copy.viewAll, systemImage: IconNames.photoOnRectangleAngled) {
                model.grid.resetFilters()
            }
        }
    }

    private var listView: some View {
        PhotoListPane(
            selection: Binding(
                get: { model.grid.selection },
                set: {
                    // A Table pointer selection becomes the active browsing
                    // context just like a grid pointer selection. Clear a
                    // focus token restored from Viewer so returning to the
                    // grid never draws a stale keyboard focus ring.
                    model.grid.keyboardFocusedPhotoID = nil
                    model.grid.selection = $0
                }
            ),
            searchText: model.grid.presentedSearchText,
            photos: model.grid.visiblePhotos,
            metadataByPhotoID: model.grid.metadataByPhotoID,
            scrollAnchorPhotoID: Binding(
                get: { model.grid.scrollAnchorPhotoID },
                set: { model.grid.scrollAnchorPhotoID = $0 }
            ),
            keyboardFocusRestoreID: model.grid.keyboardFocusedPhotoID,
            contextMenuActions: photoContextMenuActions,
            onDoubleTap: { photo in
                openPhoto(photo)
            }
        )
    }

    private func synchronizeTriageSession() {
        guard model.sidebarSelection == .unfiled else { return }
        let remaining = model.grid.visiblePhotos.count
        if triageBaselineCount == 0 || remaining > triageBaselineCount {
            triageBaselineCount = remaining
        }
        if let resumeID = triageResumePhotoID.flatMap(UUID.init(uuidString:)),
           model.grid.visiblePhotos.contains(where: { $0.id == resumeID }) {
            return
        }
        triageResumePhotoID = model.grid.visiblePhotos.first?.id.uuidString
    }

    private func continueTriageSession() {
        let photos = model.grid.visiblePhotos
        guard !photos.isEmpty else { return }
        let selectedID = model.grid.selection.selectedIDs.first
        let resumeID = triageResumePhotoID.flatMap(UUID.init(uuidString:))
        let photo = photos.first(where: { $0.id == selectedID })
            ?? photos.first(where: { $0.id == resumeID })
            ?? photos.first
        guard let photo else { return }
        triageResumePhotoID = photo.id.uuidString
        model.grid.enterImmersive(photo)
    }

    // MARK: - 共享元素转场

    /// 缩略图 → 大图：同一份位图从它在网格里的位置连续放大到查看器的落位。
    ///
    /// 双击打开。起点在切模式**之前**备好，于是查看器挂载的那一帧
    /// 已经处于"让位"状态（`viewerOpacity == 0`），屏幕上直接就是
    /// 那张正在飞的图，不会先闪一帧画好的大图。
    private func openPhoto(_ photo: Photo) {
        if model.sidebarSelection == .unfiled {
            triageResumePhotoID = photo.id.uuidString
        }
        primeSharedTransition(for: photo)
        onPhotoDoubleTap(photo)
    }

    /// 取起点。拿不到（列表视图、缩略图不在可见区、开了减少动态效果）
    /// 就清空状态，退回原来的一帧切换——不猜一个起点出来。
    private func primeSharedTransition(for photo: Photo) {
        isExitPrepared = false
        guard !reduceMotion,
              let source = transitionSource(for: photo.id)
        else {
            sharedTransition.reset()
            return
        }
        sharedTransition.begin(source)
    }

    /// 两端都拿到才飞行：起点来自网格（可见 cell 的屏幕矩形 + 当前位图），
    /// 终点来自查看器首帧后量出的 Image 矩形。任一端缺失（照片不在可见范围、
    /// 查看器长期没布局出来）就保持原有的一帧切换，绝不留下孤儿图层。
    private func beginSharedElementTransition() {
        guard !reduceMotion else { return }
        guard let photoID = model.grid.immersivePhotoID else { return }
        isExitPrepared = false

        // 双击路径已经在 openPhoto 里备好起点；其余入口（Return、菜单、
        // 胶片带、状态恢复）在这里补，代价是晚一帧。
        if sharedTransition.source?.photoID != photoID {
            guard let source = transitionSource(for: photoID)
            else {
                sharedTransition.reset()
                return
            }
            sharedTransition.begin(source)
        }
        startFlightTask()
    }

    private func startFlightTask() {
        sharedTransitionTask?.cancel()
        sharedTransitionTask = Task { @MainActor in
            // 查看器下一帧才量得出大图矩形；约 0.5s 还没出现就放弃
            var waited = 0
            while !sharedTransition.hasDestination, waited < 30 {
                try? await Task.sleep(nanoseconds: 16_000_000)
                waited += 1
            }
            guard sharedTransition.hasDestination, !Task.isCancelled else {
                // 查看器迟迟没把大图排出来（例如 RAW 解码慢）：不要硬消失，
                // 那等于在缩略图位置闪一下。淡出，让下面的加载态自然接手。
                sharedTransition.finish()
                try? await Task.sleep(nanoseconds: 120_000_000)
                sharedTransition.reset()
                return
            }
            try? await Task.sleep(
                nanoseconds: UInt64(PhotoViewerTransitionState.duration * 1_000_000_000)
            )
            guard !Task.isCancelled else { return }
            // 落位后短暂淡出，让下面已经画好的大图接手；两步分开是为了
            // 避免"飞到位然后整块消失"的硬边。
            sharedTransition.finish()
            try? await Task.sleep(nanoseconds: 160_000_000)
            guard !Task.isCancelled else { return }
            // settle 而不是 reset：两端几何要留给关闭时飞回去用。
            sharedTransition.settle()
        }
    }

    /// 关闭大图。反向方向也要在卸载**之前**定下来：查看器一旦从视图树
    /// 里消失，那一帧就只剩网格，等 `onChange` 再回过头问"要不要飞回去"
    /// 已经晚了一帧，看到的就是硬切。
    ///
    /// 退出只在这里决策一次。`onChange` 那条兜底路径会看到同一个状态变化，
    /// 但它不该再改主意 —— 否则刚决定"淡出"的会被翻回"飞回旧位置"。
    private func exitViewer() {
        defer { model.grid.exitImmersive() }
        isExitPrepared = true

        guard !reduceMotion, sharedTransition.hasDestination else {
            // 开场就没有飞行（从列表或菜单打开、缩略图不在可见区）：
            // 原样交接，不留图层。
            sharedTransitionTask?.cancel()
            sharedTransition.reset()
            return
        }

        if let photoID = model.grid.immersivePhotoID,
           let target = transitionSource(for: photoID) {
            // 用网格**当前**的位置，而不是打开那一刻记下的矩形。
            sharedTransition.retarget(target)
            sharedTransition.reverse()
            startReverseTask()
            return
        }

        // 开场飞进来了，但现在找不到落点：查看器里换了照片、缩略图被滚出
        // 可见区、或者照片已经被删。飞向上一帧的位置会落在别人身上，
        // 所以留在原地淡出。
        startDissolveTask()
    }

    private func startReverseTask() {
        sharedTransitionTask?.cancel()
        sharedTransitionTask = Task { @MainActor in
            try? await Task.sleep(
                nanoseconds: UInt64(PhotoViewerTransitionState.duration * 1_000_000_000)
            )
            guard !Task.isCancelled else { return }
            sharedTransition.finish()
            try? await Task.sleep(nanoseconds: 160_000_000)
            guard !Task.isCancelled else { return }
            sharedTransition.settle()
        }
    }

    private func startDissolveTask() {
        sharedTransitionTask?.cancel()
        sharedTransition.prepareDissolve()
        sharedTransitionTask = Task { @MainActor in
            // 让第一帧把不透明度落定，下一帧再淡出，否则 1 和 0 落在同一个
            // 事务里，等于直接消失。
            try? await Task.sleep(nanoseconds: 16_000_000)
            guard !Task.isCancelled else { return }
            sharedTransition.finish()
            try? await Task.sleep(nanoseconds: 160_000_000)
            guard !Task.isCancelled else { return }
            sharedTransition.settle()
        }
    }

    /// 打开和关闭共用同一个查询：两边必须指向同一份像素、同一个矩形，
    /// 否则反向会落到和正向不同的地方。
    ///
    /// 网格优先（`NSCollectionView` 的可见 item 是权威位置）；网格查不到时
    /// 走列表登记表。两者不会同时命中 —— 同一时刻只有一个浏览视图在屏幕上。
    private func transitionSource(for photoID: UUID) -> PhotoViewerTransitionSource? {
        if let gridSource = gridLayoutState.gridView?.sharedTransitionSource(for: photoID) {
            return gridSource
        }
        return listTransitionSources.source(for: photoID)
    }

    /// 查看器消失后的兜底。正常退出由 `exitViewer()` 决定并已经安排好动画，
    /// 这里只负责清理；走到这里说明退出不是从查看器发起的（切换浏览视图、
    /// 数据被清空、照片被删），没有可以飞回去的落点。
    private func cancelSharedElementTransition() {
        if isExitPrepared {
            isExitPrepared = false
            return
        }
        sharedTransitionTask?.cancel()
        sharedTransitionTask = nil
        sharedTransition.reset()
    }
}

private struct TriageStatus {
    let completed: Int
    let total: Int
    let remaining: Int
}
