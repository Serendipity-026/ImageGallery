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
//   5. PhotoInfoInspectorView (content-scoped floating inspector)
//   6. PhotoBottomCounterView (底部 "3/47" chip, 默认隐藏)
//   7. PhotoDetailKeyboardHandler (.focusable 焦点宿主)
//

import AppKit
import SwiftUI

/// 大图查看页主入口。
struct PhotoDetailView: View {
    let photos: [Photo]
    let metadataByPhotoID: [UUID: PhotoMetadataSnapshot]
    let albumNamesByPhotoID: [UUID: [String]]
    let commandTokens: PhotoDetailCommandTokens
    @Binding var isInspectorPresented: Bool
    @Binding var currentIndex: Int
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onDismiss: () -> Void
    let onDelete: (Photo) -> Void
    let onError: (String) -> Void
    let onFavorite: (Photo) -> Void
    let onRating: (Photo, Int) -> Void
    let onUpdateNote: (Photo, String) -> Bool
    let onUpdateCaptureDate: (Photo, Date) -> Bool

    @State private var viewModel: PhotoDetailViewModel
    @State private var isInspectorTextEditing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        photos: [Photo],
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:],
        albumNamesByPhotoID: [UUID: [String]] = [:],
        commandTokens: PhotoDetailCommandTokens = PhotoDetailCommandTokens(),
        isInspectorPresented: Binding<Bool> = .constant(false),
        currentIndex: Binding<Int>,
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onDismiss: @escaping () -> Void,
        onDelete: @escaping (Photo) -> Void,
        onError: @escaping (String) -> Void,
        onFavorite: @escaping (Photo) -> Void,
        onRating: @escaping (Photo, Int) -> Void,
        onUpdateNote: @escaping (Photo, String) -> Bool,
        onUpdateCaptureDate: @escaping (Photo, Date) -> Bool = { _, _ in false }
    ) {
        self.photos = photos
        self.metadataByPhotoID = metadataByPhotoID
        self.albumNamesByPhotoID = albumNamesByPhotoID
        self.commandTokens = commandTokens
        self._isInspectorPresented = isInspectorPresented
        self._currentIndex = currentIndex
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onDismiss = onDismiss
        self.onDelete = onDelete
        self.onError = onError
        self.onFavorite = onFavorite
        self.onRating = onRating
        self.onUpdateNote = onUpdateNote
        self.onUpdateCaptureDate = onUpdateCaptureDate
        self._viewModel = State(initialValue: PhotoDetailViewModel(photos: photos))
    }

    var body: some View {
        photoViewerCanvas
            .background {
                PhotoInfoInspectorPanelHost(
                    isPresented: viewModel.isInspectorOpen,
                    content: { photoInspectorPanelContent },
                    onDismiss: { viewModel.isInspectorOpen = false }
                )
                .frame(width: 0, height: 0)
            }
            .navigationBarBackButtonHidden(true)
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
                viewModel.toggleInspector()
            }
            .onChange(of: commandTokens.openInspector) { _, _ in
                viewModel.openInspector()
            }
            .onChange(of: commandTokens.dismiss) { _, _ in
                onDismiss()
            }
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
                viewModel.cancelPrefetch()
            }
            .onChange(of: currentIndex) { _, newValue in
                viewModel.currentIndex = newValue
                // 切图时重置 zoom state
                viewModel.handlePhotoChanged()
            }
            // Keep the persisted @State view model synchronized with the caller's snapshot.
            .onChange(of: photos) { _, newPhotos in
                viewModel.photos = newPhotos
                // LoadTaskKey depends on currentPhotoID, so snapshot changes retrigger loading.
                viewModel.handlePhotoChanged()
            }
            // Briefly reveal bottom chrome after photo changes.
            .onChange(of: viewModel.currentPhotoID) { _, _ in
                showBottomChromeTransiently()
                announceCurrentPhoto()
            }
            .onChange(of: viewModel.isInspectorOpen) { _, isOpen in
                isInspectorPresented = isOpen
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

    /// Image canvas stays at its full width; the inspector floats above its
    /// trailing edge so opening details never reflows the photo.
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

            // 4. 底部 "3/47" chip (默认隐藏)
            VStack(spacing: Spacing.sm) {
                Spacer()
                PhotoBottomCounterView(
                    currentIndex: viewModel.currentIndex,
                    total: photos.count,
                    isVisible: viewModel.isBottomVisible
                )
                .padding(.bottom, Spacing.xxl)
            }
            // 鼠标靠底部触发
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Color.clear)
                    .frame(height: 80)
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
                onDismiss: onDismiss,
                onDelete: handleDelete,
                onFavorite: handleFavorite,
                onToggleInspector: { viewModel.toggleInspector() }
            )
        }
        .contextMenu {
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
                Label(Copy.toolbarFavoriteLabel, systemImage: IconNames.heart)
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

    @ViewBuilder
    private var photoViewerCanvas: some View {
        imageStack
    }

    private var photoInspectorPanelContent: some View {
        PhotoInfoInspectorView(
            photo: viewModel.currentPhoto,
            metadata: viewModel.currentPhoto.flatMap { metadataByPhotoID[$0.id] },
            albumNames: viewModel.currentPhoto.flatMap { albumNamesByPhotoID[$0.id] } ?? [],
            showsHeader: false,
            isEditingText: $isInspectorTextEditing,
            onUpdateNote: onUpdateNote,
            onUpdateCaptureDate: onUpdateCaptureDate,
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

    private func performZoomAction(_ action: () -> Void) {
        withAnimation(Animations.resolved(Animations.zoomSnap, reduceMotion: reduceMotion)) {
            action()
        }
    }

    private func handleDelete() {
        guard let photo = viewModel.currentPhoto else { return }
        onDelete(photo)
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
