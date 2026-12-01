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
        if let documentURL {
            // A PDF is read in the platform reader, Markdown is typeset in the
            // app, and the remaining formats stay in the Quick Look page.
            if documentURL.pathExtension.lowercased() == "pdf" {
                PDFDocumentCanvas(url: documentURL) { newPosition in
                    pdfPagePosition = newPosition
                    pdfPagePositionURL = documentURL
                }
            } else if isMarkdownDocument {
                MarkdownPaperView(url: documentURL)
            } else {
                DocumentCanvas(url: documentURL)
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

    /// 查看器底部的位置指示。PDF 页码是阅读状态，常驻显示；图片沿用
    /// 悬停出现的素材计数（含缩放手势反馈）。
    @ViewBuilder
    var viewerCounter: some View {
        if isPDFDocument {
            if pdfPagePositionURL == documentURL, pdfPagePosition.isKnown {
                PDFPageCounterView(position: pdfPagePosition)
            }
        } else {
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
                viewerCounter
                    .padding(.bottom, PhotosChromeRhythm.viewerBottomInset)
            }
            .padding(.horizontal, PhotosChromeRhythm.horizontalInset)
            .animation(
                Animations.resolved(Animations.filmstripVisibility, reduceMotion: reduceMotion),
                value: isFilmstripVisible
            )
            // 阅读位置属于查看器 chrome：PDF 页码常驻底部居中（与图片计数
            // 同一位置），图片仍使用悬停显示的素材计数。
            .onChange(of: documentURL) { _, newURL in
                guard newURL != pdfPagePositionURL else { return }
                pdfPagePosition = PDFPagePosition(pageIndex: 0, pageCount: 0)
                pdfPagePositionURL = nil
            }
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
            } else if isDocument {
                Button {
                    openCurrentDocumentExternally()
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
}

