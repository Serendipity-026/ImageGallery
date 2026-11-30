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

    /// Each sidebar scope owns its own return point. Keeping this scene-local
    /// avoids changing the library schema while still restoring places after
    /// a window is hidden, reopened, or the user returns from Viewer.
    @SceneStorage("photosMain.scrollAnchorsByContext") private var storedScrollAnchors = ""

    @State private var renameTarget: Photo?
    @State private var renameDraft = ""
    @State private var showingRename = false
    @State private var sharedTransition = PhotoViewerTransitionState()
    @State private var sharedTransitionTask: Task<Void, Never>?
    /// 飞行进度（0=缩略图，1=大图）与覆盖层透明度，由宿主用 driveProgress
    /// 手动逐帧驱动（每 16ms 直接设值）。不用隐式动画——它们在 @Observable +
    /// 覆盖层跨层结构里值直接落位，是历次「闪 / 瞬切」的根源。
    @State private var flightProgress: CGFloat = 0
    @State private var overlayOpacity: Double = 0
    /// 飞行期间隐藏查看器；落位后先完整显示，再让上方覆盖层淡出。
    @State private var viewerOpacity: Double = 1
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
        .alert(Copy.renamePhotoTitle, isPresented: $showingRename) {
            TextField(Copy.inspectorLabelFilename, text: $renameDraft)
            Button(Copy.cancel, role: .cancel) { renameTarget = nil }
            Button(Copy.rename) {
                if let photo = renameTarget, !model.grid.renamePhoto(photo, baseName: renameDraft) {
                    model.showToast(String(localized: "photoRenameInvalidOrExists", defaultValue: "名称无效、文件已存在或重命名失败"), type: .error)
                }
                renameTarget = nil
            }
        } message: {
            Text(String(localized: "photoRenamePreservesExtension", defaultValue: "输入新名称，文件扩展名将保持不变。"))
        }
        .background {
            if isViewerPresented {
                Surface.viewerCanvas
            }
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
            if let sourceID = sharedTransition.source?.photoID, sourceID != photoID {
                sharedTransitionTask?.cancel()
                resetTransitionAnimation()
            }
            sharedTransition.invalidate(ifNot: photoID)
        }
        .onAppear {
            restoreBrowsingAnchorIfNeeded()
        }
        .onChange(of: model.sidebarSelection) { _, newSelection in
            restoreBrowsingAnchor(for: newSelection)
            // 反向飞行途中换了侧栏：那一格已经被别的照片占据，继续飞过去
            // 会落在别人身上。
            if sharedTransition.isReversing {
                sharedTransitionTask?.cancel()
                sharedTransition.reset()
                resetTransitionAnimation()
            }
        }
        .task(id: model.grid.selection.singleSelectedID) {
            guard let id = model.grid.selection.singleSelectedID,
                  let photo = model.grid.visiblePhotos.first(where: { $0.id == id }) else { return }
            let url = photo.fileURL
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            _ = await ImageLoader.loadImageAsync(at: url,
                maxPixelSize: PhotoViewerImageRequest.maxPixelSize, priority: .prefetch)
        }
        .onChange(of: model.grid.scrollAnchorPhotoID) { _, newValue in
            guard let newValue else { return }
            storeBrowsingAnchor(newValue, for: model.sidebarSelection)
        }
    }

    private func requestRename(_ photo: Photo) {
        renameTarget = photo
        renameDraft = photo.fileURL.deletingPathExtension().lastPathComponent
        showingRename = true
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
                    .opacity(viewerOpacity)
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
            isVisible: isViewerPresented || sharedTransition.isReversing || sharedTransition.isDissolving,
            flightProgress: flightProgress,
            overlayOpacity: overlayOpacity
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
                    resetTransitionAnimation()
                    model.immersiveDelete(photo: photo)
                    model.grid.exitImmersive()
                }
            },
            onRestore: { photo in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.restoreSelectedFromTrash()
            },
            onError: { message in model.showToast(message, type: .error) },
            onRename: { requestRename($0) },
            onRating: { photo, rating in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.batchSetRating(rating)
            },
            onSetColorLabel: { photo, color in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.batchSetColorLabel(color)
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
                    model.grid.newFolderParentID = nil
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
            renamePhoto: { requestRename($0) },
            commonSelectionRating: {
                let ratings = Set(model.grid.selectedPhotosInVisible.map(\.rating))
                return ratings.count == 1 ? ratings.first : nil
            },
            commonSelectionColorLabel: {
                PhotoSelectionColorLabel.from(model.grid.selectedPhotosInVisible.map(\.colorLabel))
            },
            setSelectionRating: toolbarActions.setSelectionRating,
            setSelectionColorLabel: { model.grid.batchSetColorLabel($0) },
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
                guard LibraryMediaKind.candidate(for: photo.fileURL) == .image else { return }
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

    // MARK: - 共享元素转场

    /// 缩略图 → 大图：同一份位图从它在网格里的位置连续放大到查看器的落位。
    ///
    /// 双击打开。起点在切模式**之前**备好，于是查看器挂载的那一帧
    /// 已经处于"让位"状态（`viewerOpacity == 0`），屏幕上直接就是
    /// 那张正在飞的图，不会先闪一帧画好的大图。
    private func openPhoto(_ photo: Photo) {
        if let kind = LibraryMediaKind.candidate(for: photo.fileURL), kind == .video || kind == .audio || kind == .document {
            onPhotoDoubleTap(photo)
            return
        }
        primeSharedTransition(for: photo)
        onPhotoDoubleTap(photo)
    }

    /// 取起点。拿不到（列表视图、缩略图不在可见区、开了减少动态效果）
    /// 就清空状态，退回原来的一帧切换——不猜一个起点出来。
    private func primeSharedTransition(for photo: Photo) {
        isExitPrepared = false
        guard !reduceMotion,
              var source = transitionSource(for: photo.id)
        else {
            sharedTransition.reset()
            resetTransitionAnimation()
            return
        }
        if let preview = ThumbnailCache.shared.sufficientPreview(
            url: photo.fileURL, targetPixelSize: PhotoViewerImageRequest.maxPixelSize
        ) {
            source = PhotoViewerTransitionSource(photoID: source.photoID, image: preview,
                screenRect: source.screenRect, cornerRadius: source.cornerRadius, fillsFrame: source.fillsFrame)
        }
        sharedTransition.begin(source)
        beginTransitionAnimation()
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
                resetTransitionAnimation()
                return
            }
            sharedTransition.begin(source)
            beginTransitionAnimation()
        }
        startFlightTask()
    }

    private func startFlightTask() {
        sharedTransitionTask?.cancel()
        sharedTransitionTask = Task { @MainActor in
            // 1. 等终点矩形。它由查看器容器一挂载就发布（用持久化像素尺寸，
            //    不依赖解码）；迟迟不来（查看器没排出来）就淡出让加载态接手。
            var waited = 0
            while !sharedTransition.hasDestination, waited < 30 {
                guard !Task.isCancelled else { return }
                try? await Task.sleep(nanoseconds: 16_000_000)
                waited += 1
            }
            guard !Task.isCancelled else { return }
            guard sharedTransition.hasDestination else {
                sharedTransition.finish()
                overlayOpacity = 0
                viewerOpacity = 1
                try? await Task.sleep(nanoseconds: 120_000_000)
                sharedTransition.reset()
                resetTransitionAnimation()
                return
            }
            // 2. 飞行：手动逐帧驱动 flightProgress 0→1。
            await driveProgress(duration: PhotoViewerTransitionState.duration) { t in
                flightProgress = t
            }
            guard !Task.isCancelled else { return }
            // 3. 等最终图（destinationImage 只在最终图就绪时发布）。飞行到位但
            //    图还没好时，覆盖层继续用缩略图占位（糊但不跳），不急着交接。
            var waitedImage = 0
            while sharedTransition.destinationImage == nil,
                  !sharedTransition.destinationLoadFailed, waitedImage < 1875 {
                guard !Task.isCancelled else { return }
                try? await Task.sleep(nanoseconds: 16_000_000)
                waitedImage += 1
            }
            guard !Task.isCancelled else { return }
            // 4. 先让查看器在覆盖层下完整绘制，下一帧再淡出覆盖层。
            // 两层同时降低不透明度会让画布透出，产生亮度闪烁。
            sharedTransition.finish()
            viewerOpacity = 1
            try? await Task.sleep(nanoseconds: 32_000_000)
            guard !Task.isCancelled else { return }
            await driveProgress(duration: 0.22) { t in
                overlayOpacity = 1 - t
            }
            guard !Task.isCancelled else { return }
            overlayOpacity = 0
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
            resetTransitionAnimation()
            return
        }

        if let photoID = model.grid.immersivePhotoID,
           let target = transitionSource(for: photoID) {
            // 用网格**当前**的位置，而不是打开那一刻记下的矩形。
            sharedTransition.retarget(target)
            sharedTransition.reverse()
            // 覆盖层立刻在终点画好大图（瞬时），查看器卸载后无缝接管。
            overlayOpacity = 1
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
        let startingProgress = flightProgress
        sharedTransitionTask = Task { @MainActor in
            // 反向飞行：手动逐帧驱动 flightProgress 1→0，覆盖层从大图缩回缩略图。
            await driveProgress(duration: PhotoViewerTransitionState.duration) { t in
                flightProgress = startingProgress * (1 - t)
            }
            guard !Task.isCancelled else { return }
            sharedTransition.finish()
            // 覆盖层已缩到缩略图位置，淡出后露出网格里同一张缩略图，无缝。
            await driveProgress(duration: 0.15) { t in
                overlayOpacity = 1 - t
            }
            overlayOpacity = 0
            sharedTransition.settle()
        }
    }

    private func startDissolveTask() {
        sharedTransitionTask?.cancel()
        sharedTransition.prepareDissolve()
        overlayOpacity = 1
        viewerOpacity = 0
        sharedTransitionTask = Task { @MainActor in
            // 覆盖层显示大图（isDissolving），原地淡出，露出网格。
            await driveProgress(duration: 0.18) { t in
                overlayOpacity = 1 - t
            }
            overlayOpacity = 0
            viewerOpacity = 1
            sharedTransition.settle()
        }
    }

    /// 开始一次转场的动画状态：飞行进度归零、覆盖层立即显示（画缩略图）。
    private func beginTransitionAnimation() {
        flightProgress = 0
        overlayOpacity = 1
        viewerOpacity = 0
    }

    /// 作废一次转场后，把动画进度与透明度一并归零，避免残留到下一次。
    private func resetTransitionAnimation() {
        flightProgress = 0
        overlayOpacity = 0
        viewerOpacity = 1
    }

    /// 逐帧手动驱动一段 0→1 的进度，每 16ms 直接设置 @State，由 SwiftUI 逐帧
    /// 渲染成动画。弃用 `withAnimation` / `.animation(value:)`——它们在
    /// @Observable + 覆盖层跨层结构里多次失效（值直接落位、跨事务不插值），
    /// 是历次「闪 / 瞬切」的根源。手动插值保证平滑，且能在同一个循环里同步
    /// 驱动位置与覆盖层透明度。
    @MainActor
    private func driveProgress(
        duration: TimeInterval,
        onFrame: (CGFloat) -> Void
    ) async {
        let frameInterval = 1.0 / 60.0
        let steps = max(1, Int((duration / frameInterval).rounded()))
        for step in 0...steps {
            if Task.isCancelled { return }
            let t = CGFloat(step) / CGFloat(steps)
            // easeInOutQuad：起止慢、中段快，观感和系统转场一致。
            let eased = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
            onFrame(eased)
            try? await Task.sleep(nanoseconds: UInt64(frameInterval * 1_000_000_000))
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
        resetTransitionAnimation()
    }
}

private struct TriageStatus {
    let completed: Int
    let total: Int
    let remaining: Int
}
