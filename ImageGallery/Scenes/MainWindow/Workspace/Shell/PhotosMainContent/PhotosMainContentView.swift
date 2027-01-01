import Foundation
import SwiftUI

nonisolated enum SearchSuggestionNavigation {
    static func move(current: String?, ids: [String], direction: Int) -> String? {
        guard !ids.isEmpty, direction != 0 else { return nil }
        let index: Int
        if let current, let previous = ids.firstIndex(of: current) {
            index = min(max(previous + (direction > 0 ? 1 : -1), 0), ids.count - 1)
        } else {
            index = direction > 0 ? 0 : ids.count - 1
        }
        return ids[index]
    }
}

struct PhotosMainContentView: View {
    @Bindable var model: ContentViewModel
    let mode: MainWindowMode
    let gridLayoutState: NativePhotoGridLayoutState
    @Binding var isDropTargeted: Bool
    @Binding var showingSearch: Bool
    @Binding var isSearchFocused: Bool
    @FocusState var isCreationFocused: Bool
    @State var newProjectMembers: Set<UUID> = []
    @Environment(\.accessibilityReduceMotion) private var environmentReduceMotion
    var reduceMotion: Bool { environmentReduceMotion || reduceMotionOverride }

    @Binding var photoDetailCommands: PhotoDetailCommandTokens
    @Binding var isViewerInspectorPresented: Bool
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void

    /// Each sidebar scope owns its own return point. Keeping this scene-local
    /// avoids changing the library schema while still restoring places after
    /// a window is hidden, reopened, or the user returns from Viewer.
    @SceneStorage("photosMain.scrollAnchorsByContext") var storedScrollAnchors = ""

    @State private var renameTarget: Photo?
    @State private var renameDraft = ""
    @State private var showingRename = false
    @State var isSearchComposing = false
    @State var selectedSuggestionID: String?
    @State private var playbackSound = PlaybackSoundSettings()
    @State var readingSession = DocumentReadingSession()
    @State var sharedTransition = PhotoViewerTransitionState()
    @State var sharedTransitionTask: Task<Void, Never>?
    /// 飞行进度（0=缩略图，1=大图）与覆盖层透明度，由宿主用 driveProgress
    /// 手动逐帧驱动（每 16ms 直接设值）。不用隐式动画——它们在 @Observable +
    /// 覆盖层跨层结构里值直接落位，是历次「闪 / 瞬切」的根源。
    @State var flightProgress: CGFloat = 0
    @State var overlayOpacity: Double = 0
    /// 飞行期间隐藏查看器；落位后先完整显示，再让上方覆盖层淡出。
    @State var viewerOpacity: Double = 1
    /// 列表没有可查询的可见行，由每一行自己登记位置。
    @State var listTransitionSources = PhotoListTransitionSources()
    /// 本次关闭是否已经由 `exitViewer()` 决策。`onChange` 的兜底路径靠它
    /// 让开，避免把已经选好的方向（淡出）翻回飞回旧位置。
    @State var isExitPrepared = false

    var body: some View {
        VStack(spacing: 0) {
            // 拆成两层：ZStack 本身已经够复杂，再叠 overlay/environment
            // 会让类型检查超时，也会顶到视图复杂度门禁。
            browsingLayer(isViewerPresented: isViewerPresented)
                .overlay { sharedTransitionOverlay }
                .overlay {
                    centeredWorkspacePanel
                        .transition(.opacity)
                        .animation(Animations.resolved(Animations.chromeVisibility, reduceMotion: reduceMotion),
                                   value: showingSearch || model.grid.showingNewFolderAlert || model.grid.showingNewTagAlert)
                }
                .environment(sharedTransition)
                .environment(readingSession)
                .environment(playbackSound)
        }
        .sheet(isPresented: $showingRename, onDismiss: { renameTarget = nil }) {
            AppTextEntryDialog(
                title: Copy.Navigation.renamePhotoTitle,
                message: String(localized: "photoRenamePreservesExtension", defaultValue: "输入新名称，文件扩展名将保持不变。"),
                placeholder: Copy.Panel.inspectorLabelFilename,
                text: $renameDraft,
                actionTitle: Copy.Navigation.rename
            ) {
                if let photo = renameTarget, !model.grid.assetEditor.renamePhoto(photo, baseName: renameDraft) {
                    model.showToast(String(localized: "photoRenameInvalidOrExists", defaultValue: "名称无效、文件已存在或重命名失败"), type: .error)
                }
                renameTarget = nil
            }
        }
        // One content canvas for the whole page: the library surfaces and the
        // viewer share the same matte so the window toolbar always reads as a
        // separate, lighter layer above the content.
        .background(Surface.contentCanvas)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Surface.WorkspaceLayer.boundary)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
        #if DEBUG
        .overlay(alignment: .bottomTrailing) {
            if AppRuntimeEnvironment.isUITesting() {
                Text(verbatim: "source=\(sharedTransition.source != nil),destination=\(sharedTransition.hasDestination),overlay=\(sharedTransition.uiTestOverlayRendered),frame=\(sharedTransition.uiTestSawIntermediateFrame),reverse=\(sharedTransition.uiTestReverseStarted),generation=\(sharedTransition.generation),returning=\(sharedTransition.isReversing),moving=\(flightProgress > 0 && flightProgress < 1),pastHalf=\(flightProgress > 0.5),visible=\(overlayOpacity > 0),resumed=\(sharedTransition.uiTestResumed),captured=\(sharedTransition.uiTestDocumentCaptured),painted=\(sharedTransition.documentPainted),pdfReuse=\(sharedTransition.uiTestReusedPDF),sharp=\(sharedTransition.openingPaper != nil),sharpLanding=\(sharedTransition.uiTestSharpAtLanding)")
                    .font(.system(size: 1))
                    .opacity(0.01)
                    .accessibilityIdentifier("uiTestSharedTransitionState")
            }
        }
        #endif
        .onChange(of: reduceMotion) { _, reduced in
            guard reduced else { return }
            sharedTransitionTask?.cancel()
            sharedTransitionTask = nil
            sharedTransition.reset()
            resetTransitionAnimation()
        }
        .onChange(of: isViewerPresented) { _, presented in
            if presented {
                beginSharedElementTransition()
            } else {
                cancelSharedElementTransition()
            }
        }
        .onChange(of: model.grid.showingNewFolderAlert) { _, isPresented in
            newProjectMembers = []
            if isPresented {
                isSearchFocused = false
                showingSearch = false
                isCreationFocused = true
            } else {
                restoreBrowsingFocusAfterCreation()
            }
        }
        .onChange(of: model.grid.showingNewTagAlert) { _, isPresented in
            if isPresented { isSearchFocused = false; showingSearch = false; isCreationFocused = true }
            else { restoreBrowsingFocusAfterCreation() }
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
            if PerformanceMetricsRecorder.shared.beginMemorySession() {
                Task { await runMemorySession() }
            }
        }
        .onChange(of: model.sidebarSelection) { oldSelection, newSelection in
            if let pending = model.grid.pendingGridAnchor {
                storeBrowsingAnchor(pending, for: oldSelection)
            }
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
            guard ImageLoader.shouldPrefetchImage(url) else { return }
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            _ = await ImageLoader.loadImageAsync(at: url,
                maxPixelSize: PhotoViewerImageRequest.maxPixelSize, priority: .prefetch)
        }
        .onDisappear { model.grid.publishGridScroll() }
        .onChange(of: model.grid.publishedScrollAnchor) { _, newValue in
            guard let newValue else { return }
            storeBrowsingAnchor(newValue, for: model.sidebarSelection)
        }
    }

    func requestRename(_ photo: Photo) {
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
            ZStack { contentModeView }
                .pageReveal(on: model.viewMode.rawValue)
                // An empty-state presentation replaces browsing content just
                // as completely as Viewer does. Keep the retained grid/list
                // mounted for a smooth return, but remove it from pointer,
                // keyboard and VoiceOver traversal while its visible
                // replacement owns the page.
                .allowsHitTesting(!hidesBrowsingContent && !sharedTransition.isReversing)
                .accessibilityHidden(hidesBrowsingContent)
                .environment(listTransitionSources)

            ZStack {
                if isLibraryEmptyStatePresented {
                    libraryEmptyState.transition(.opacity)
                }
            }
            .animation(Animations.resolved(Animations.emptyStateReveal, reduceMotion: reduceMotion),
                       value: isLibraryEmptyStatePresented)
            .zIndex(1)

            if isViewerPresented {
                // 背景单独一层：飞行期间查看器内容要让位给覆盖层，但画布不能
                // 跟着一起透明，否则缩略图会飞在网格上，背景消失得很突兀。
                Surface.contentCanvas
                    .zIndex(1)

                // 飞行期间为 0：此刻屏幕上只能有覆盖层那一份像素。否则看到的
                // 是「大图已经画好，另有一张小图叠在上面飞」——两个东西。
                immersivePhotoStack
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Surface.contentCanvas)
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
            configuration: PhotoDetailConfiguration(
                metadataByPhotoID: model.grid.metadataByPhotoID,
                albumNamesByPhotoID: model.grid.albumIndex.albumNamesByPhotoID,
                albums: model.grid.folders,
                albumIDsByPhotoID: model.grid.albumIndex.albumIDsByPhotoID,
                tags: model.grid.allTags,
                presentationContext: model.sidebarSelection == .recentlyDeleted ? .recentlyDeleted : .library,
                onDismiss: { exitViewer() },
                onPrevious: { model.grid.goPrev() },
                onNext: { model.grid.goNext() },
                onDelete: { photo in
                    if model.sidebarSelection == .recentlyDeleted {
                        model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                        model.grid.removalCoordinator.requestPermanentDeleteSelected()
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
                    model.grid.removalCoordinator.restoreSelectedFromTrash()
                },
                onError: { message in model.showToast(message, type: .error) },
                onRename: { requestRename($0) },
                onRating: { photo, rating in
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    model.grid.metadataEditor.batchSetRating(rating)
                },
                onSetColorLabel: { photo, color in
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    model.grid.metadataEditor.batchSetColorLabel(color)
                },
                onUpdateNote: { photo, note in
                    model.grid.metadataEditor.updateNote(for: photo, to: note)
                },
                onUpdateCaptureDate: { photo, date in
                    model.grid.metadataEditor.updateCaptureDate(for: photo, to: date)
                },
                onSetTagMembership: { photo, tag, shouldContain in
                    model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                    _ = model.grid.metadataEditor.batchSetTagMembership(tag, shouldContain: shouldContain)
                },
                onSetAlbumMembership: { photo, album, shouldContain in
                    model.grid.setAlbumMembership(for: [photo], album: album, shouldBelong: shouldContain)
                }
            ),
            commandTokens: photoDetailCommands,
            isInspectorPresented: $isViewerInspectorPresented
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
                photoIDsByAlbumID: model.grid.albumIndex.photoIDsByAlbumID,
                settings: model.settings,
                searchText: model.grid.searchText,
                onClearSearch: { model.grid.setSearchTextImmediately("") },
                onOpenAlbum: { model.sidebarSelection = .folder($0) },
                onCreateAlbum: {
                    model.grid.beginProjectCreation()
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
                onMergeTag: { model.mergeTag($0, into: $1) },
                searchText: model.grid.searchText,
                onClearSearch: { model.grid.setSearchTextImmediately("") }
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

    var isViewerPresented: Bool {
        mode.contentMode == .viewer
    }
}
