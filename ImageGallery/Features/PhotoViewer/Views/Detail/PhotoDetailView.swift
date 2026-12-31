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
//     onRating: @escaping (Photo, Int) -> Void,
//     onUpdateNote: @escaping (Photo, String) -> Bool
//   )
//
//  页面分层 (photoViewerCanvas ZStack 7 层):
//   1. Surface.contentCanvas 全屏背景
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
    let configuration: PhotoDetailConfiguration
    let commandTokens: PhotoDetailCommandTokens
    @Binding var isInspectorPresented: Bool
    @Binding var currentIndex: Int

    var metadataByPhotoID: [UUID: PhotoMetadataSnapshot] { configuration.metadataByPhotoID }
    var albumNamesByPhotoID: [UUID: [String]] { configuration.albumNamesByPhotoID }
    var albums: [Folder] { configuration.albums }
    var albumIDsByPhotoID: [UUID: Set<UUID>] { configuration.albumIDsByPhotoID }
    var tags: [Tag] { configuration.tags }
    var presentationContext: ViewerPresentationContext { configuration.presentationContext }
    var onPrevious: () -> Void { configuration.onPrevious }
    var onNext: () -> Void { configuration.onNext }
    var onDismiss: () -> Void { configuration.onDismiss }
    var onDelete: (Photo) -> Void { configuration.onDelete }
    var onRestore: (Photo) -> Void { configuration.onRestore }
    var onError: (String) -> Void { configuration.onError }
    var onRename: (Photo) -> Void { configuration.onRename }
    var onRating: (Photo, Int) -> Void { configuration.onRating }
    var onSetColorLabel: (Photo, String?) -> Void { configuration.onSetColorLabel }
    var onUpdateNote: (Photo, String) -> Bool { configuration.onUpdateNote }
    var onUpdateCaptureDate: (Photo, Date) -> Bool { configuration.onUpdateCaptureDate }
    var onSetTagMembership: (Photo, Tag, Bool) -> Void { configuration.onSetTagMembership }
    var onSetAlbumMembership: (Photo, Folder, Bool) -> Void { configuration.onSetAlbumMembership }

    @State var viewModel: PhotoDetailViewModel
    @State var isInspectorTextEditing = false
    @State var isInspectorMounted = false
    @State var inspectorScrollMemory = PanelScrollMemory()
    @State var isSlideshowPlaying = false
    @AppStorage(UserDefaultsKeys.viewerFilmstripVisible) var filmstripVisibilityPreference = true
    var isFilmstripVisible: Bool {
        PhotoViewerFilmstripAvailability.isEnabled && filmstripVisibilityPreference
    }
    @AppStorage(UserDefaultsKeys.viewerFilmstripDensity) var filmstripDensityRaw = FilmstripDensity.defaultValue.rawValue
    @AppStorage(UserDefaultsKeys.slideshowInterval) var slideshowIntervalRaw = SlideshowInterval.defaultValue.rawValue
    @State var isFilmstripExpanded = false
    @State var filmstripPreviewIndex: Int?
    @State var playbackToggleRequest = 0
    @State var playbackFocusState = PlaybackButtonFocusState()
    /// PDF 阅读位置。页码属于查看器底部 chrome（与图片计数同一位置），
    /// 所以状态留在查看器，阅读画布只负责上报。
    @Environment(DocumentReadingSession.self) var readingSession: DocumentReadingSession?
    @State var pdfPagePosition = PDFPagePosition(pageIndex: 0, pageCount: 0)
    /// 当前阅读位置所属的 PDF；切换素材时先隐藏旧页码，等新文档上报后再显示。
    @State var pdfPagePositionURL: URL?
    @State var playbackFileInfo: PlaybackFileInfo?
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.viewerZoomBridge) var viewerZoomBridge

    init(
        photos: [Photo],
        configuration: PhotoDetailConfiguration = PhotoDetailConfiguration(),
        commandTokens: PhotoDetailCommandTokens = PhotoDetailCommandTokens(),
        isInspectorPresented: Binding<Bool> = .constant(false),
        currentIndex: Binding<Int>
    ) {
        self.photos = photos
        self.configuration = configuration
        self.commandTokens = commandTokens
        self._isInspectorPresented = isInspectorPresented
        self._currentIndex = currentIndex
        self._viewModel = State(initialValue: PhotoDetailViewModel(photos: photos))
    }

    var body: some View {
        viewerLifecycle(commandRouting(photoViewerCanvas))
    }

    /// Keeping command routing and lifecycle observers in separate view
    /// builders avoids an excessively deep generic modifier chain in the
    /// viewer's already complex canvas.
    func commandRouting<Content: View>(_ content: Content) -> some View {
        content
            .onAppear {
                PerformanceSignposts.viewerPresented()
            }
            .onChange(of: commandTokens.rating) { _, _ in
                handleRating(commandTokens.ratingValue)
            }
            .onChange(of: commandTokens.revealInFinder) { _, _ in
                handleRevealInFinder()
            }
            .onChange(of: commandTokens.zoomIn) { _, _ in
                zoomViewer(.larger)
            }
            .onChange(of: commandTokens.zoomOut) { _, _ in
                zoomViewer(.smaller)
            }
            .onChange(of: commandTokens.resetZoom) { _, _ in
                zoomViewer(.fit)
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

    func viewerLifecycle<Content: View>(_ content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .onAppear {
                #if DEBUG
                if AppRuntimeEnvironment.isUITesting(),
                   (ProcessInfo.processInfo.arguments.contains("-uitest-narrow-viewer") ||
                    ProcessInfo.processInfo.arguments.contains("-uitest-compact-viewer")) {
                    DispatchQueue.main.async {
                        let height: CGFloat = ProcessInfo.processInfo.arguments.contains("-uitest-compact-viewer") ? 500 : 700
                        NSApp.keyWindow?.setContentSize(NSSize(width: 760, height: height))
                    }
                }
                #endif
                viewModel.currentIndex = currentIndex
                if isInspectorPresented && presentationContext.permitsMetadataActions {
                    viewModel.openInspector()
                }
                isInspectorPresented = viewModel.isInspectorOpen
                viewModel.setupSwipeMonitor(onPrevious: goPrev, onNext: goNext)
                announceCurrentPhoto()
                viewerZoomBridge?.applyScale = { newScale in
                    viewModel.setZoomScale(CGFloat(newScale))
                }
                viewerZoomBridge?.scale = Double(viewModel.chromeZoomScale)
            }
            .onDisappear {
                isInspectorPresented = false
                viewModel.teardownSwipeMonitor()
                viewModel.cancelBottomChromeTask()
                viewModel.cancelZoomFeedbackTask()
                viewModel.cancelViewerImageRequests()
                viewerZoomBridge?.applyScale = nil
                viewerZoomBridge?.scale = 1
            }
            // Wheel, pinch, keyboard and menu zoom all land in ZoomState;
            // mirror them back so the toolbar slider never drifts.
            // Actual size also changes with the viewport and decoded preview.
            .onChange(of: viewModel.chromeZoomScale) { _, scale in
                if viewerZoomBridge?.scale != Double(scale) {
                    viewerZoomBridge?.scale = Double(scale)
                }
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
                inspectorScrollMemory = PanelScrollMemory()
                if viewerKind != .image { isSlideshowPlaying = false }
                showBottomChromeTransiently()
                announceCurrentPhoto()
            }
            .onChange(of: viewModel.isInspectorOpen) { _, isOpen in
                if !isOpen, isInspectorTextEditing,
                   let window = NSApp.keyWindow,
                   MainWindowKeyboardFocusPolicy.isTextInputResponder(window.firstResponder) {
                    window.makeFirstResponder(nil)
                }
                isInspectorPresented = isOpen
            }
            .onChange(of: isInspectorTextEditing) { _, isEditing in
                if isEditing {
                    isFilmstripExpanded = false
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
    func showBottomChromeTransiently() {
        viewModel.revealBottomChromeTemporarily()
    }

    func announceCurrentPhoto() {
        guard let photo = viewModel.currentPhoto else { return }
        AccessibilityAnnouncement.post(
            Copy.Accessibility.a11yViewerPhotoChanged(
                photo.filename,
                current: viewModel.currentIndex + 1,
                total: photos.count
            )
        )
    }
}
