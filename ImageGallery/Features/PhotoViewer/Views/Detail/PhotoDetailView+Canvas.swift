import AppKit
import SwiftUI
import os

extension PhotoDetailView {
    // MARK: - Media Dispatch

    /// A document is presented by Quick Look inside the same viewer. Its
    /// toolbar, filmstrip, inspector, and navigation stay those of a photo;
    /// only the canvas content differs.
    var documentURL: URL? {
        guard let photo = viewModel.currentPhoto,
              LibraryMediaKind.candidate(for: photo.fileURL) == .document
        else { return nil }
        return photo.fileURL
    }

    var isDocument: Bool {
        documentURL != nil
    }

    var isPlayableMedia: Bool {
        guard let photo = viewModel.currentPhoto,
              let kind = LibraryMediaKind.candidate(for: photo.fileURL) else { return false }
        return kind == .video || kind == .audio
    }

    /// PDFs get the native reading column and their own page counter; other
    /// documents keep the Quick Look paper canvas and the item counter.
    var isPDFDocument: Bool {
        documentURL?.pathExtension.lowercased() == "pdf"
    }

    /// Markdown is typeset by the app on the shared paper page; every other
    /// non-PDF document stays with Quick Look.
    var isMarkdownDocument: Bool {
        guard let ext = documentURL?.pathExtension.lowercased() else { return false }
        return ext == "md" || ext == "markdown"
    }

    @ViewBuilder
    var mediaCanvas: some View {
        if isPlayableMedia, let photo = viewModel.currentPhoto {
            MediaPlaybackCanvas(url: photo.fileURL, title: photo.filename,
                                isVideo: LibraryMediaKind.candidate(for: photo.fileURL) == .video,
                                toggleRequest: playbackToggleRequest,
                                bottomInset: isFilmstripVisible ? PhotoViewerFilmstripPresentation(
                                    preferredDensity: preferredFilmstripDensity,
                                    isTemporarilyExpanded: isFilmstripExpanded
                                ).height + PhotosChromeRhythm.mediaPlaybackBottomInset : PhotosChromeRhythm.mediaPlaybackBottomInset,
                                onButtonFocusChanged: { playbackFocusState.activate = $0 })
                .id(photo.fileURL)
                .id(photo.id)
        } else if let documentURL {
            // A PDF is read in the platform reader, Markdown is typeset in the
            // app, and the remaining formats stay in the Quick Look page.
            // The document's ID lets each paper page publish its screen rect to
            // the shared-element transition, so opening a document flies its
            // grid thumbnail into the page instead of hard-cutting.
            let photoID = viewModel.currentPhoto?.id
            if documentURL.pathExtension.lowercased() == "pdf" {
                PDFDocumentCanvas(url: documentURL, photoID: photoID) { newPosition in
                    // A reader can finish publishing after navigation has moved
                    // to another document. Ignore that stale update rather than
                    // replacing the current document's page-count state.
                    guard viewModel.currentPhoto?.fileURL == documentURL else { return }
                    pdfPagePosition = newPosition
                    pdfPagePositionURL = documentURL
                }
            } else if isMarkdownDocument {
                MarkdownPaperView(
                    url: documentURL,
                    photoID: photoID,
                    initialDocument: MarkdownDocumentStore.shared.cachedDocument(for: documentURL)
                )
            } else {
                DocumentCanvas(url: documentURL, photoID: photoID)
            }
        } else {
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
        }
    }

    /// Opens the current document in its default application. Embedded Quick
    /// Look covers reading and searching; exporting or editing stays with the
    /// application that owns the format.
    func openCurrentDocumentExternally() {
        guard let documentURL,
              let photo = viewModel.currentPhoto
        else { return }
        if case .failure = ExternalMediaOpener().openFile(at: documentURL) {
            onError(
                GalleryError.externalMediaOpenFailed(filename: photo.filename).userMessage
            )
        }
    }

    /// 查看器底部只保留 PDF 阅读页码。图片素材的序号计数会与
    /// 工具栏标题、胶片带重复，因此不再常驻或随 hover 出现。
    @ViewBuilder
    var viewerCounter: some View {
        if let zoomFeedbackText = viewModel.zoomFeedbackText {
            PhotoViewerZoomFeedbackView(text: zoomFeedbackText)
                .padding(.bottom, PhotosChromeRhythm.viewerBottomInset)
        } else if isPDFDocument,
                  pdfPagePositionURL == documentURL,
                  pdfPagePosition.isKnown {
            PDFPageCounterView(position: pdfPagePosition)
                .padding(.bottom, PhotosChromeRhythm.viewerBottomInset)
        }
    }

    // MARK: - Main Canvas

    /// The canvas owns all image gestures and chrome. The trailing details
    /// drawer reserves its own space, which moves the photo and navigation
    /// controls left instead of covering either one.
    var imageStack: some View {
        ZStack {
            // 1. 当前 frame 的图库同款深灰背景 — 适配 HStack 右侧宽度
            //   不再 .ignoresSafeArea, 让父 ZStack/MainLayoutView 决定 safe area 处理
            Surface.contentCanvas
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 2. 内容按媒体类型分派：图片是缩放画布，文档是内嵌预览。
            mediaCanvas

            // 3. 左右 chevron (hover 显隐)
            PhotoNavigationOverlay(
                viewModel: viewModel,
                onPrev: goPrev,
                onNext: goNext
            )

            // 4. 可选胶片带 + PDF 页码；图片不再显示底部序号条。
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
                viewerCounter
            }
            .padding(.horizontal, PhotosChromeRhythm.horizontalInset)
            .animation(
                Animations.resolved(Animations.filmstripVisibility, reduceMotion: reduceMotion),
                value: isFilmstripVisible
            )
            .onChange(of: documentURL) { _, newURL in
                guard newURL != pdfPagePositionURL else { return }
                pdfPagePosition = PDFPagePosition(pageIndex: 0, pageCount: 0)
                pdfPagePositionURL = nil
            }

            // 7. 键盘焦点宿主
            PhotoDetailKeyboardHandler(
                isTextInputActive: isInspectorTextEditing,
                playbackFocusState: playbackFocusState,
                onPrev: goPrev,
                onNext: goNext,
                onSpace: { if isPlayableMedia { playbackToggleRequest += 1 } else { goNext() } },
                onToggleZoom: {
                    performZoomAction { viewModel.toggleZoomFitActualSize() }
                },
                onDismiss: dismissInspectorOrViewer,
                onDelete: handleDelete,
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
            } else if isDocument || isPlayableMedia {
                Button {
                    if isPlayableMedia, let photo = viewModel.currentPhoto {
                        if case .failure = ExternalMediaOpener().openFile(at: photo.fileURL) {
                            onError(GalleryError.externalMediaOpenFailed(filename: photo.filename).userMessage)
                        }
                    } else {
                        openCurrentDocumentExternally()
                    }
                } label: {
                    Label(Copy.openInDefaultApp, systemImage: IconNames.arrowUpForwardApp)
                }

                Divider()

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
    var photoViewerCanvas: some View {
        GeometryReader { proxy in
            ViewerInspectorLayout(
                availableWidth: proxy.size.width,
                availableHeight: proxy.size.height,
                inspectorWidth: shouldShowInspector ? PhotoInfoInspectorMetrics.idealWidth : 0
            ) {
                imageStack
                if isInspectorMounted {
                    trailingInspectorDrawer
                        .allowsHitTesting(shouldShowInspector)
                        .accessibilityHidden(!shouldShowInspector)
                }
            }
            .clipped()
        }
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: viewModel.isInspectorOpen
        )
        .task(id: shouldShowInspector) {
            if shouldShowInspector {
                isInspectorMounted = true
            } else {
                // Retain the inspector until its closing animation finishes so
                // drafts still flush on disappearance and the panel can slide out.
                if !reduceMotion {
                    try? await Task.sleep(for: .milliseconds(200))
                }
                guard !Task.isCancelled else { return }
                isInspectorMounted = false
            }
        }
    }
}

/// Animate placement without rebuilding the photo and inspector view trees on
/// every frame. The canvas still receives its current width as a proposal.
private struct ViewerInspectorLayout: Layout {
    let availableWidth: CGFloat
    let availableHeight: CGFloat
    var inspectorWidth: CGFloat

    var animatableData: CGFloat {
        get { inspectorWidth }
        set { inspectorWidth = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: max(0, availableWidth), height: max(0, availableHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let canvas = subviews.first else { return }
        let width = max(0, min(inspectorWidth, availableWidth))
        let canvasWidth = max(0, availableWidth - width)
        canvas.place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading,
                     proposal: ProposedViewSize(width: canvasWidth, height: availableHeight))
        if subviews.count > 1 {
            // The fixed-width drawer enters from the trailing edge; the
            // containing layout clips the portion still outside the canvas.
            subviews[1].place(at: CGPoint(x: bounds.maxX - width, y: bounds.minY), anchor: .topLeading,
                              proposal: ProposedViewSize(width: PhotoInfoInspectorMetrics.idealWidth, height: availableHeight))
        }
    }
}
