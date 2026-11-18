//
//  PhotoDetailView.swift
//  ImageGallery
//
//  Main entry point for the large-photo viewer.
//
//  主入口协议 (跟 ImmersivePhotoView 一致, MainLayoutView 改 1 行即可):
//   init(
//     photos: [Photo],
//     currentIndex: Binding<Int>,
//     onDismiss: @escaping () -> Void,
//     onDelete: @escaping (Photo) -> Void,
//     onError: @escaping (String) -> Void,
//     onFavorite: @escaping (Photo) -> Void,
//     onRating: @escaping (Photo, Int) -> Void,
//     onUpdateNote: @escaping (Photo, String) -> Bool
//   )
//
//  页面分层 (photoViewerCanvas ZStack 7 层):
//   1. Surface.viewerCanvas 全屏背景
//   2. ZoomablePhotoView (大图 + 手势)
//   3. PhotoNavigationOverlay (左右 chevron)
//   4. PhotoDetailToolbarView (顶部 macOS toolbar)
//   5. PhotoInfoInspectorView (floating trailing inspector)
//   6. PhotoBottomCounterView (底部 "3/47" chip, 默认隐藏)
//   7. PhotoDetailKeyboardHandler (.focusable 焦点宿主)
//

import AppKit
import SwiftUI
import os

/// 大图查看页主入口。
struct PhotoDetailView: View {
    let photos: [Photo]
    let metadataByPhotoID: [UUID: PhotoMetadataSnapshot]
    let albumNamesByPhotoID: [UUID: [String]]
    let albums: [Folder]
    let albumIDsByPhotoID: [UUID: Set<UUID>]
    let tags: [Tag]
    let commandTokens: PhotoDetailCommandTokens
    @Binding var isInspectorPresented: Bool
    let presentationContext: ViewerPresentationContext
    @Binding var currentIndex: Int
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onDismiss: () -> Void
    let onDelete: (Photo) -> Void
    let onRestore: (Photo) -> Void
    let onError: (String) -> Void
    let onFavorite: (Photo) -> Void
    let onRating: (Photo, Int) -> Void
    let onUpdateNote: (Photo, String) -> Bool
    let onUpdateCaptureDate: (Photo, Date) -> Bool
    let onSetTagMembership: (Photo, Tag, Bool) -> Void
    let onSetAlbumMembership: (Photo, Folder, Bool) -> Void

    @State private var viewModel: PhotoDetailViewModel
    @State private var isInspectorTextEditing = false
    @State private var isSlideshowPlaying = false
    @AppStorage(UserDefaultsKeys.viewerFilmstripVisible) private var isFilmstripVisible = true
    @AppStorage(UserDefaultsKeys.viewerFilmstripDensity) private var filmstripDensityRaw = FilmstripDensity.defaultValue.rawValue
    @AppStorage(UserDefaultsKeys.slideshowInterval) private var slideshowIntervalRaw = SlideshowInterval.defaultValue.rawValue
    @State private var isFilmstripExpanded = false
    @State private var filmstripPreviewIndex: Int?
    /// The trailing drawer needs room for both the photo canvas and its
    /// metadata controls. Keep the current width in SwiftUI so the narrow
    /// alternative can remain available instead of silently dismissing.
    @State private var availableViewerWidth: CGFloat = 0
    /// `nil` before a measured, open inspector chooses its initial route.
    /// Thereafter it carries the current route through the policy's resize
    /// hysteresis band so a slow resize does not visibly oscillate.
    @State private var isInspectorDrawerPresented: Bool?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(
        photos: [Photo],
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:],
        albumNamesByPhotoID: [UUID: [String]] = [:],
        albums: [Folder] = [],
        albumIDsByPhotoID: [UUID: Set<UUID>] = [:],
        tags: [Tag] = [],
        commandTokens: PhotoDetailCommandTokens = PhotoDetailCommandTokens(),
        isInspectorPresented: Binding<Bool> = .constant(false),
        presentationContext: ViewerPresentationContext = .library,
        currentIndex: Binding<Int>,
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onDismiss: @escaping () -> Void,
        onDelete: @escaping (Photo) -> Void,
        onRestore: @escaping (Photo) -> Void = { _ in },
        onError: @escaping (String) -> Void,
        onFavorite: @escaping (Photo) -> Void,
        onRating: @escaping (Photo, Int) -> Void,
        onUpdateNote: @escaping (Photo, String) -> Bool,
        onUpdateCaptureDate: @escaping (Photo, Date) -> Bool = { _, _ in false },
        onSetTagMembership: @escaping (Photo, Tag, Bool) -> Void = { _, _, _ in },
        onSetAlbumMembership: @escaping (Photo, Folder, Bool) -> Void = { _, _, _ in }
    ) {
        self.photos = photos
        self.metadataByPhotoID = metadataByPhotoID
        self.albumNamesByPhotoID = albumNamesByPhotoID
        self.albums = albums
        self.albumIDsByPhotoID = albumIDsByPhotoID
        self.tags = tags
        self.commandTokens = commandTokens
        self._isInspectorPresented = isInspectorPresented
        self.presentationContext = presentationContext
        self._currentIndex = currentIndex
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onDismiss = onDismiss
        self.onDelete = onDelete
        self.onRestore = onRestore
        self.onError = onError
        self.onFavorite = onFavorite
        self.onRating = onRating
        self.onUpdateNote = onUpdateNote
        self.onUpdateCaptureDate = onUpdateCaptureDate
        self.onSetTagMembership = onSetTagMembership
        self.onSetAlbumMembership = onSetAlbumMembership
        self._viewModel = State(initialValue: PhotoDetailViewModel(photos: photos))
    }

    var body: some View {
        viewerLifecycle(commandRouting(photoViewerCanvas))
    }

    /// Keeping command routing and lifecycle observers in separate view
    /// builders avoids an excessively deep generic modifier chain in the
    /// viewer's already complex canvas.
    private func commandRouting<Content: View>(_ content: Content) -> some View {
        content
            .onAppear {
                PerformanceSignposts.viewerPresented()
            }
            .onChange(of: commandTokens.favorite) { _, _ in
                handleFavorite()
            }
            .onChange(of: commandTokens.rating) { _, _ in
                handleRating(commandTokens.ratingValue)
            }
            .onChange(of: commandTokens.revealInFinder) { _, _ in
                handleRevealInFinder()
            }
            .onChange(of: commandTokens.zoomIn) { _, _ in
                performZoomAction { viewModel.zoomIn() }
            }
            .onChange(of: commandTokens.zoomOut) { _, _ in
                performZoomAction { viewModel.zoomOut() }
            }
            .onChange(of: commandTokens.resetZoom) { _, _ in
                performZoomAction { viewModel.resetZoom() }
            }
            .onChange(of: commandTokens.actualSize) { _, _ in
                performZoomAction { viewModel.actualSize() }
            }
            .onChange(of: commandTokens.toggleInspector) { _, _ in
                guard presentationContext.permitsMetadataActions else { return }
                viewModel.toggleInspector()
            }
            .onChange(of: commandTokens.openInspector) { _, _ in
                guard presentationContext.permitsMetadataActions else { return }
                viewModel.openInspector()
            }
            .onChange(of: commandTokens.toggleSlideshow) { _, _ in
                toggleSlideshow()
            }
            .onChange(of: commandTokens.toggleFilmstrip) { _, _ in
                toggleFilmstrip()
            }
            .onChange(of: commandTokens.dismiss) { _, _ in
                onDismiss()
            }
    }

    private func viewerLifecycle<Content: View>(_ content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .onAppear {
                viewModel.currentIndex = currentIndex
                isInspectorPresented = viewModel.isInspectorOpen
                viewModel.setupSwipeMonitor(onPrevious: goPrev, onNext: goNext)
                announceCurrentPhoto()
            }
            .onDisappear {
                isInspectorPresented = false
                viewModel.teardownSwipeMonitor()
                viewModel.cancelBottomChromeTask()
                viewModel.cancelZoomFeedbackTask()
                viewModel.cancelViewerImageRequests()
            }
            .onChange(of: currentIndex) { _, newValue in
                filmstripPreviewIndex = nil
                viewModel.currentIndex = newValue
                // Release previews for the prior selection immediately; the
                // next pair begins after the visible replacement is ready.
                viewModel.beginPhotoChange()
            }
            // Keep the persisted @State view model synchronized with the caller's snapshot.
            .onChange(of: photos) { _, newPhotos in
                viewModel.updatePhotosSnapshot(newPhotos)
            }
            // Briefly reveal bottom chrome after photo changes.
            .onChange(of: viewModel.currentPhotoID) { _, _ in
                showBottomChromeTransiently()
                announceCurrentPhoto()
            }
            .onChange(of: viewModel.isInspectorOpen) { _, isOpen in
                isInspectorPresented = isOpen
                synchronizeInspectorPresentation()
            }
            .onChange(of: isInspectorTextEditing) { _, isEditing in
                if isEditing {
                    isFilmstripExpanded = false
                } else {
                    // A width change while a text field owns focus must not
                    // re-parent the inspector midway through an edit. Apply
                    // the latest responsive route once editing ends instead.
                    synchronizeInspectorPresentation()
                }
            }
            .task(id: isSlideshowPlaying) {
                await runSlideshow()
            }
    }

    /// 切 photo 时短暂显示底部 chrome 给切换反馈, 然后自动淡出。
    ///   - .task(id:) 保证多次快速切图只跑最后 1 个 timer (旧 cancel, 新启)
    ///   - 用 .task 而非 DispatchQueue.main.asyncAfter 避免 self 强 capture retain cycle
    ///   - 切图反馈跟 hover 反馈一致 (都用 isBottomVisible toggle), 0 业务语义冲突
    private func showBottomChromeTransiently() {
        viewModel.revealBottomChromeTemporarily()
    }

    private func announceCurrentPhoto() {
        guard let photo = viewModel.currentPhoto else { return }
        AccessibilityAnnouncement.post(
            Copy.a11yViewerPhotoChanged(
                photo.filename,
                current: viewModel.currentIndex + 1,
                total: photos.count
            )
        )
    }

    // MARK: - Main Canvas

    /// The canvas owns all image gestures and chrome. The trailing details
    /// drawer reserves its own space, which moves the photo and navigation
    /// controls left instead of covering either one.
    private var imageStack: some View {
        ZStack {
            // 1. 当前 frame 的图库同款深灰背景 — 适配 HStack 右侧宽度
            //   不再 .ignoresSafeArea, 让父 ZStack/MainLayoutView 决定 safe area 处理
            Surface.viewerCanvas
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 2. 大图 + 手势 (占 current frame)
            ZoomablePhotoView(
                viewModel: viewModel,
                onRetry: { viewModel.retryNonce &+= 1 }
            )
            // Trackpad-style horizontal swipe changes photos only while zoom is fit.
            .simultaneousGesture(
                DragGesture(minimumDistance: 80)
                    .onEnded { value in
                        // 水平方向主导: |horizontal| > |vertical| 才算 swipe
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        Logger.app.notice(
                            "viewerSwipe dx=\(value.translation.width) dy=\(value.translation.height) fit=\(viewModel.zoomState.mode == .fit) index=\(viewModel.currentIndex)"
                        )
                        if viewModel.zoomState.mode == .fit {
                            if value.translation.width < 0 {
                                goNext()  // 右滑 → 下一张
                            } else if value.translation.width > 0 {
                                goPrev()  // 左滑 → 上一张
                            }
                        }
                    }
            )

            // 3. 左右 chevron (hover 显隐)
            PhotoNavigationOverlay(
                viewModel: viewModel,
                onPrev: goPrev,
                onNext: goNext
            )

            // 4. 可选胶片带 + 底部 "3/47" chip
            VStack(spacing: PhotosChromeRhythm.viewerBottomStackSpacing) {
                Spacer()
                if isFilmstripVisible {
                    PhotoViewerFilmstripView(
                        photos: photos,
                        currentIndex: viewModel.currentIndex,
                        presentation: PhotoViewerFilmstripPresentation(
                            preferredDensity: preferredFilmstripDensity,
                            isTemporarilyExpanded: isFilmstripExpanded
                        ),
                        previewIndex: $filmstripPreviewIndex,
                        onDismiss: toggleFilmstrip,
                        onSelect: selectPhoto
                    )
                    .transition(filmstripTransition)
                }
                Group {
                    if let zoomFeedbackText = viewModel.zoomFeedbackText {
                        PhotoViewerZoomFeedbackView(text: zoomFeedbackText)
                    } else {
                        PhotoBottomCounterView(
                            currentIndex: filmstripPreviewIndex ?? viewModel.currentIndex,
                            total: photos.count,
                            isVisible: viewModel.isBottomVisible
                        )
                    }
                }
                .padding(.bottom, PhotosChromeRhythm.viewerBottomInset)
            }
            .padding(.horizontal, PhotosChromeRhythm.horizontalInset)
            .animation(
                Animations.resolved(Animations.filmstripVisibility, reduceMotion: reduceMotion),
                value: isFilmstripVisible
            )
            // Keep the hover sensor behind the controls. An overlay here
            // intercepts the native filmstrip scroller's thumb drag.
            .background(alignment: .bottom) {
                Rectangle()
                    .fill(Color.clear)
                    .frame(height: PhotosChromeRhythm.viewerBottomInteractionHeight)
                    .contentShape(Rectangle())
                    .onHover { hovering in
                        viewModel.isBottomVisibleDueToHover = hovering
                        viewModel.isBottomVisible = hovering
                    }
            }

            // 7. 键盘焦点宿主
            PhotoDetailKeyboardHandler(
                isTextInputActive: isInspectorTextEditing,
                onPrev: goPrev,
                onNext: goNext,
                onToggleZoom: {
                    performZoomAction { viewModel.toggleZoomFitActualSize() }
                },
                onDismiss: dismissInspectorOrViewer,
                onDelete: handleDelete,
                onFavorite: presentationContext.permitsMetadataActions ? handleFavorite : {},
                onToggleInspector: {
                    guard presentationContext.permitsMetadataActions else { return }
                    viewModel.toggleInspector()
                },
                onToggleSlideshow: toggleSlideshow,
                onToggleFilmstrip: toggleFilmstrip,
                onFilmstripExpansionChanged: { isExpanded in
                    isFilmstripExpanded = isFilmstripVisible && isExpanded
                }
            )
        }
        .contextMenu {
            if presentationContext == .recentlyDeleted {
                Button {
                    handleRestore()
                } label: {
                    Label(Copy.restoreSelected, systemImage: IconNames.arrowUturnBackward)
                }

                Button(role: .destructive) {
                    handleDelete()
                } label: {
                    Label(Copy.permanentlyDeleteSelected, systemImage: IconNames.trashFill)
                }
            } else {
            Button {
                performZoomAction { viewModel.resetZoom() }
            } label: {
                Label(Copy.zoomPopoverFit, systemImage: "arrow.up.left.and.down.right.magnifyingglass")
            }

            Button {
                performZoomAction { viewModel.actualSize() }
            } label: {
                Label(Copy.zoomPopoverActualSize, systemImage: "1.magnifyingglass")
            }

            Divider()

            Button {
                performZoomAction { viewModel.zoomIn() }
            } label: {
                Label(Copy.zoomPopoverZoomIn, systemImage: IconNames.plusMagnifyingglass)
            }

            Button {
                performZoomAction { viewModel.zoomOut() }
            } label: {
                Label(Copy.zoomPopoverZoomOut, systemImage: IconNames.minusMagnifyingglass)
            }

            Divider()

            Button {
                handleFavorite()
            } label: {
                Label(
                    Copy.favoriteActionTitle(
                        isFavorite: viewModel.currentPhoto?.isFavoriteComputed ?? false
                    ),
                    systemImage: viewModel.currentPhoto?.isFavoriteComputed == true
                        ? "heart.fill"
                        : IconNames.heart
                )
            }

            Button {
                viewModel.toggleInspector()
            } label: {
                Label(Copy.contextMenuShowInfo, systemImage: IconNames.infoCircle)
            }

            Button {
                handleRevealInFinder()
            } label: {
                Label(Copy.revealInFinder, systemImage: IconNames.folder)
            }

            Divider()

            Button(role: .destructive) {
                handleDelete()
            } label: {
                Label(Copy.delete, systemImage: IconNames.trash)
            }
            }
        }
    }

    @ViewBuilder
    private var photoViewerCanvas: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                imageStack
                    .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)

                if shouldUseInspectorDrawer(for: proxy.size.width) {
                    trailingInspectorDrawer
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .onAppear { updateAvailableViewerWidth(proxy.size.width) }
            .onChange(of: proxy.size.width) { _, width in
                updateAvailableViewerWidth(width)
            }
        }
        // A compact Viewer cannot reserve a second in-window column without
        // making the photo too small. Reuse the existing native child panel
        // as the responsive inspector presentation, keeping the same SwiftUI
        // source of truth and detail controls available at every width.
        .background {
            PhotoInfoInspectorPanelHost(
                isPresented: shouldPresentFloatingInspector,
                configuration: .viewer,
                // A native utility panel already provides its own title bar
                // and close control. Keeping the drawer header there would
                // duplicate the same hierarchy inside a compact window.
                content: { photoInspectorContent(showsHeader: false) },
                onDismiss: { viewModel.isInspectorOpen = false }
            )
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
        }
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: viewModel.isInspectorOpen
        )
        // The route changes only after the responsive policy crosses its
        // hysteresis band. Animate that one layout decision so a drawer
        // entering or leaving gives the canvas a short, continuous re-fit
        // instead of an abrupt width jump. `resolved` keeps the transition
        // instantaneous when the user asks macOS to reduce motion.
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: isInspectorDrawerPresented
        )
    }

    private var shouldShowInspector: Bool {
        presentationContext.permitsMetadataActions && viewModel.isInspectorOpen
    }

    private func shouldUseInspectorDrawer(for width: CGFloat) -> Bool {
        // Once a route has been selected, render from that stable decision.
        // The synchronizer updates it on normal resize events; keeping the
        // value here avoids a GeometryReader update bypassing the editing
        // guard and moving a focused text field to another presentation.
        if let isInspectorDrawerPresented {
            return isInspectorDrawerPresented
        }
        return ViewerPresentationPolicy.shouldShowInspector(
            availableWidth: width,
            isRequested: shouldShowInspector,
            isCurrentlyShown: nil
        )
    }

    private func updateAvailableViewerWidth(_ width: CGFloat) {
        // Window drag can produce fractional-size callbacks that do not change
        // either the canvas or the responsive route. Ignore that measurement
        // noise so it cannot restart an otherwise settled presentation
        // animation near the inspector breakpoint.
        guard width.isFinite, width > 0,
              abs(availableViewerWidth - width) >= 0.5 else { return }
        availableViewerWidth = width
        synchronizeInspectorPresentation()
    }

    private func synchronizeInspectorPresentation() {
        guard shouldShowInspector else {
            isInspectorDrawerPresented = nil
            return
        }
        // GeometryReader may transiently report zero while the host is being
        // installed. Preserve the undecided route until it has a real width.
        guard availableViewerWidth > 0 else { return }
        // Editing a metadata field is a continuity boundary. A resize can
        // change the desired route, but the actual re-parenting waits until
        // the current text interaction has finished.
        guard !isInspectorTextEditing else { return }
        let shouldUseDrawer = ViewerPresentationPolicy.shouldShowInspector(
            availableWidth: availableViewerWidth,
            isRequested: true,
            isCurrentlyShown: isInspectorDrawerPresented
        )
        guard isInspectorDrawerPresented != shouldUseDrawer else { return }
        isInspectorDrawerPresented = shouldUseDrawer
    }

    private var shouldPresentFloatingInspector: Bool {
        shouldShowInspector && !shouldUseInspectorDrawer(for: availableViewerWidth)
    }

    /// The wide viewer keeps metadata in a restrained floating card rather
    /// than turning it into a second window column. It still reserves space
    /// in the HStack, so the photo and navigation controls never sit beneath
    /// interactive details; the inset, material, border, and soft shadow give
    /// the panel its original light floating presence.
    private var trailingInspectorDrawer: some View {
        photoInspectorContent(showsHeader: true)
            .frame(
                minWidth: PhotoInfoInspectorMetrics.minimumWidth,
                idealWidth: PhotoInfoInspectorMetrics.idealWidth,
                maxWidth: PhotoInfoInspectorMetrics.maximumWidth,
                maxHeight: .infinity
            )
            .background {
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .fill(floatingInspectorSurfaceStyle)
            }
            .overlay {
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .strokeBorder(
                        .primary.opacity(floatingInspectorBorderOpacity),
                        lineWidth: floatingInspectorBorderWidth
                    )
            }
            .shadow(
                color: Elevation.elevated.color,
                radius: Elevation.elevated.radius,
                x: Elevation.elevated.x,
                y: Elevation.elevated.y
            )
            .padding(Spacing.md)
            .frame(width: PhotoInfoInspectorMetrics.floatingDrawerWidth)
            .frame(maxHeight: .infinity)
    }

    private var floatingInspectorSurfaceStyle: AnyShapeStyle {
        reduceTransparency
            ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor))
            : AnyShapeStyle(.regularMaterial)
    }

    private var floatingInspectorBorderOpacity: Double {
        increaseContrastOverride ? 0.9 : 0.12
    }

    private var floatingInspectorBorderWidth: CGFloat {
        increaseContrastOverride ? BorderWidth.standard : 1
    }

    private func photoInspectorContent(showsHeader: Bool) -> some View {
        PhotoInfoInspectorView(
            photo: viewModel.currentPhoto,
            metadata: viewModel.currentPhoto.flatMap { metadataByPhotoID[$0.id] },
            albumNames: viewModel.currentPhoto.flatMap { albumNamesByPhotoID[$0.id] } ?? [],
            albums: albums,
            albumIDs: viewModel.currentPhoto.flatMap { albumIDsByPhotoID[$0.id] } ?? [],
            tags: tags,
            showsHeader: showsHeader,
            isEditingText: $isInspectorTextEditing,
            onFavorite: onFavorite,
            onSetRating: onRating,
            onUpdateNote: onUpdateNote,
            onUpdateCaptureDate: onUpdateCaptureDate,
            onSetTagMembership: onSetTagMembership,
            onSetAlbumMembership: onSetAlbumMembership,
            onClose: { viewModel.isInspectorOpen = false }
        )
    }

    // MARK: - Actions

    private func goPrev() {
        guard viewModel.canPrev else { return }
        // Only the decoded image replacement animates. Animating the shared
        // index also interpolates toolbar and viewport layout, which creates a
        // second movement before the next bitmap is ready.
        viewModel.preparePreviousTransition()
        onPrevious()
    }

    private func goNext() {
        guard viewModel.canNext else { return }
        viewModel.prepareNextTransition()
        onNext()
    }

    private func selectPhoto(at index: Int) {
        guard photos.indices.contains(index), index != viewModel.currentIndex else { return }
        if index < viewModel.currentIndex {
            viewModel.preparePreviousTransition()
        } else {
            viewModel.prepareNextTransition()
        }
        currentIndex = index
    }

    private func performZoomAction(_ action: () -> Void) {
        withAnimation(Animations.resolved(Animations.zoomSnap, reduceMotion: reduceMotion)) {
            action()
        }
    }

    private func handleDelete() {
        guard let photo = viewModel.currentPhoto else { return }
        onDelete(photo)
    }

    private func handleRestore() {
        guard let photo = viewModel.currentPhoto else { return }
        onRestore(photo)
    }

    private func toggleSlideshow() {
        guard photos.count > 1 else { return }
        isSlideshowPlaying.toggle()
    }

    private func toggleFilmstrip() {
        isFilmstripVisible.toggle()
        if !isFilmstripVisible {
            isFilmstripExpanded = false
        }
    }

    private var preferredFilmstripDensity: FilmstripDensity {
        FilmstripDensity(rawValue: filmstripDensityRaw) ?? .defaultValue
    }

    private var filmstripTransition: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 12)),
            removal: .opacity.combined(with: .offset(y: 8))
        )
    }

    private func runSlideshow() async {
        guard isSlideshowPlaying else { return }
        let interval = SlideshowInterval(rawValue: slideshowIntervalRaw) ?? .defaultValue
        while isSlideshowPlaying {
            if Task.isCancelled { return }
            try? await Task.sleep(nanoseconds: interval.nanoseconds)
            if Task.isCancelled || !isSlideshowPlaying { return }
            if viewModel.canNext {
                goNext()
            } else {
                isSlideshowPlaying = false
            }
        }
    }

    /// Esc follows the usual inspector hierarchy: dismiss the temporary
    /// details drawer first, then leave the Viewer only when no drawer is open.
    private func dismissInspectorOrViewer() {
        isSlideshowPlaying = false
        if viewModel.isInspectorOpen {
            viewModel.isInspectorOpen = false
        } else {
            onDismiss()
        }
    }

    private func handleFavorite() {
        guard let photo = viewModel.currentPhoto else { return }
        onFavorite(photo)
    }

    private func handleRating(_ rating: Int) {
        guard let photo = viewModel.currentPhoto else { return }
        onRating(photo, rating)
    }

    /// 在 Finder 中显示原文件
    private func handleRevealInFinder() {
        guard let photo = viewModel.currentPhoto else { return }
        NSWorkspace.shared.activateFileViewerSelecting([photo.fileURL])
    }
}
