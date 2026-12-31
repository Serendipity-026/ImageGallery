//
//  PDFDocumentCanvas.swift
//  ImageGallery
//
//  Native reading surface for PDF documents in the immersive viewer.
//
//  Quick Look renders one page into a frame and owns its own page chrome.
//  A PDF is a document you read through, so .pdf opens in PDFKit here: the
//  same dark viewer canvas, a centered page column with quiet page breaks, and
//  continuous vertical scrolling. The page counter is viewer chrome, laid out
//  bottom-center next to the photo item counter, so the canvas itself stays a
//  pure reading surface.
//
//  Item navigation stays with the viewer: PhotoDetailKeyboardHandler installs
//  a local key monitor that consumes unmodified arrow keys before a focused
//  PDFView can scroll pages, so ←/→ still mean "previous/next item".
//

import AppKit
import PDFKit
import SwiftUI

/// Page position within a PDF, clamped so the counter never reports a page the
/// document does not contain. Loading and document switches briefly produce an
/// empty position, which the counter treats as "not ready yet".
nonisolated struct PDFPagePosition: Equatable {
    let pageIndex: Int
    let pageCount: Int
    let isLocked: Bool

    init(pageIndex: Int, pageCount: Int, isLocked: Bool = false) {
        self.isLocked = isLocked
        let count = max(pageCount, 0)
        self.pageCount = count
        self.pageIndex = count == 0 ? 0 : min(max(pageIndex, 0), count - 1)
    }

    var isKnown: Bool { pageCount > 0 }
    var currentPageNumber: Int { pageIndex + 1 }
}

/// The PDF reading column. Reading position is reported to the viewer, which
/// renders it as bottom chrome; this view does not own the page counter.
struct PDFDocumentCanvas: View {
    let url: URL
    var photoID: UUID? = nil
    let onPositionChange: (PDFPagePosition) -> Void

    @State private var unreadableURL: URL?

    /// Paper margins around the page column. The bottom margin keeps the page
    /// clear of the viewer's bottom chrome (page counter, filmstrip), matching
    /// the paper canvas used by other document formats.
    private let columnInsets = EdgeInsets(top: 24, leading: 40, bottom: 64, trailing: 40)

    var body: some View {
        GeometryReader { proxy in
            let side = min(columnInsets.leading, max(12, (proxy.size.width - 512) / 2))
            let availableWidth = proxy.size.width - 2 * side
            let availableHeight = proxy.size.height - columnInsets.top - columnInsets.bottom
            let columnWidth = min(
                max(availableWidth, 1),
                DocumentPageMetrics.maximumPaperWidth
            )
            let height = max(availableHeight, 1)
            GeometryReader { viewport in
                PDFDocumentView(url: url, photoID: photoID, viewport: viewport.frame(in: .global),
                                onPositionChange: { position in
                                    unreadableURL = position.isKnown || position.isLocked ? nil : url
                                    onPositionChange(position)
                                })
            }
            .frame(width: columnWidth, height: height)
            .overlay {
                if unreadableURL == url {
                    Text(Copy.unreadablePDF)
                        .font(Typography.body)
                        .foregroundStyle(Surface.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(Spacing.xxl)
                }
                if let photoID { DocumentPaintReporter(photoID: photoID) }
            }
            .padding(.top, columnInsets.top)
            .frame(width: max(proxy.size.width, 1), height: max(proxy.size.height, 1), alignment: .top)
        }
        .background(Surface.contentCanvas)
        .accessibilityElement(children: .contain)
    }
}

struct PDFDocumentView: NSViewRepresentable {
    let url: URL
    let photoID: UUID?
    let viewport: CGRect
    @Environment(DocumentReadingSession.self) private var session: DocumentReadingSession?
    @Environment(PhotoViewerTransitionState.self) private var transition: PhotoViewerTransitionState?
    let onPositionChange: (PDFPagePosition) -> Void

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        Self.configure(view)
        context.coordinator.session = session
        context.coordinator.attach(to: view)
        context.coordinator.load(url, in: view)
        return view
    }

    static func configure(_ view: PDFView) {
        view.displayBox = .mediaBox
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.displaysPageBreaks = true
        view.displaysAsBook = false
        // PDFKit scales these page-space margins with the document.
        view.pageBreakMargins = NSEdgeInsets(top: Spacing.xsPlus, left: Spacing.xs,
                                             bottom: Spacing.xsPlus, right: Spacing.xs)
        view.pageShadowsEnabled = false
        // Match the viewer matte so the reading surface is one continuous
        // background around the paper, not a white PDF rectangle in a window.
        view.backgroundColor = Surface.contentCanvasNSColor
    }

    func updateNSView(_ nsView: PDFView, context: Context) {
        context.coordinator.onPositionChange = onPositionChange
        context.coordinator.load(url, in: nsView)
        context.coordinator.apply(session?.request, in: nsView)
        context.coordinator.measure(viewport, photoID: photoID, transition: transition)
    }

    static func dismantleNSView(_ nsView: PDFView, coordinator: Coordinator) {
        coordinator.detach()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onPositionChange: onPositionChange)
    }

    @MainActor
    final class Coordinator: NSObject {
        var onPositionChange: (PDFPagePosition) -> Void

        var session: DocumentReadingSession?
        private var lastRequest: UUID?
        private var restoring: Task<Void, Never>?
        private weak var pdfView: PDFView?
        private var loadedURL: URL?
        private weak var clip: NSClipView?
        private var preparation: Task<Void, Never>?
        private var prepareAfter: ContinuousClock.Instant?
        private var pendingReport: Task<Void, Never>?
        private var lastPosition: PDFPagePosition?
        private var prepared: (PDFViewport, NSImage)?
        private var measurement: Task<Void, Never>?
        private var offerPreview: ((NSImage) -> Void)?
        private var measuredViewport: CGRect?
        private var measuredGeneration: Int?

        func measure(_ viewport: CGRect, photoID: UUID?, transition: PhotoViewerTransitionState?) {
            guard let photoID, let transition, transition.source?.photoID == photoID,
                  viewport.width > 1, viewport.height > 1,
                  measuredViewport != viewport || measuredGeneration != transition.generation else { return }
            measurement?.cancel()
            measuredViewport = viewport
            let generation = transition.generation
            measuredGeneration = generation
            measurement = Task { @MainActor [weak self, weak transition] in
                // A restored page can be far from page one. Wait for PDFKit to
                // navigate before committing the immutable opening endpoint.
                await self?.restoring?.value
                // PDFKit finishes fitting the page after SwiftUI assigns the view's bounds.
                for _ in 0..<24 {
                    await Task.yield()
                    guard !Task.isCancelled, let view = self?.pdfView, let transition,
                          transition.generation == generation, transition.source?.photoID == photoID else { return }
                    guard let document = view.document, !document.isLocked, document.pageCount > 0 else {
                        transition.markDestinationLoadFailed(photoID: photoID)
                        return
                    }
                    if let frame = Self.visiblePageFrame(view, viewport: viewport) ?? (transition.isFlying ? nil : viewport) {
                        transition.publishDocument(frame, photoID: photoID, viewport: viewport) { [weak view, weak self, weak transition] in
                            guard let view, let self, let layout = PDFViewport(view) else { return nil }
                            if let prepared, prepared.0 == layout {
                                #if DEBUG
                                if AppRuntimeEnvironment.isUITesting() { transition?.uiTestReusedPDF = true }
                                #endif
                                return prepared.1
                            }
                            // Closing during a scroll must never reuse another page.
                            guard let image = layout.render(document: view.document?.documentRef) else { return nil }
                            return NSImage(cgImage: image, size: layout.size)
                        }
                        self?.observeViewport(view)
                        if transition.needsOpeningPaper {
                            self?.offerPreview = { [weak transition] image in
                                transition?.offerOpeningPaper(image, viewport: viewport,
                                                              id: photoID, generation: generation)
                            }
                            self?.prepareAfter = .now
                        }
                        return
                    }
                    try? await Task.sleep(for: .milliseconds(16))
                }
            }
        }

        private func observeViewport(_ view: PDFView) {
            let content = view.documentView?.enclosingScrollView?.contentView
            if clip !== content {
                stopPreparing()
                clip = content
                if let content {
                    content.postsBoundsChangedNotifications = true
                    NotificationCenter.default.addObserver(self, selector: #selector(schedulePreparation),
                        name: NSView.boundsDidChangeNotification, object: content)
                }
            }
            schedulePreparation()
        }

        @objc private func schedulePreparation() {
            // A continuous gesture moves one deadline. Never overlap expensive
            // vector draws when the user pauses briefly and scrolls again.
            prepareAfter = .now + .milliseconds(160)
            guard preparation == nil else { return }
            preparation = Task { @MainActor [weak self] in
                while let deadline = self?.prepareAfter {
                    do { try await Task.sleep(until: deadline, clock: .continuous) } catch { return }
                    guard !Task.isCancelled else { return }
                    guard self?.prepareAfter == deadline else { continue }
                    self?.prepareAfter = nil
                    guard let url = self?.loadedURL, let view = self?.pdfView,
                          let layout = PDFViewport(view) else { continue }
                    if let prepared = self?.prepared, prepared.0 == layout {
                        self?.offerPreview?(prepared.1)
                        self?.offerPreview = nil
                        continue
                    }
                    let worker = Task.detached(priority: .utility) {
                        layout.render(document: CGPDFDocument(url as CFURL))
                    }
                    let result = await withTaskCancellationHandler {
                        await worker.value
                    } onCancel: {
                        worker.cancel()
                    }
                    guard !Task.isCancelled else { return }
                    if let result, self?.prepareAfter == nil, PDFViewport(view) == layout {
                        let image = NSImage(cgImage: result, size: layout.size)
                        self?.prepared = (layout, image)
                        self?.offerPreview?(image)
                        self?.offerPreview = nil
                    }
                }
                self?.preparation = nil
            }
        }

        private func stopPreparing() {
            preparation?.cancel()
            preparation = nil
            prepareAfter = nil
            prepared = nil
            offerPreview = nil
            if let clip {
                NotificationCenter.default.removeObserver(self, name: NSView.boundsDidChangeNotification, object: clip)
            }
            clip = nil
        }

        static func visiblePageFrame(_ view: PDFView, viewport: CGRect) -> CGRect? {
            guard abs(view.bounds.width - viewport.width) < 1,
                  abs(view.bounds.height - viewport.height) < 1 else { return nil }
            view.layoutSubtreeIfNeeded()
            guard let page = PDFReadingAnchor(view)?.page ?? view.currentPage else { return nil }
            let pageRect = view.convert(page.bounds(for: view.displayBox), from: page)
            let visible = pageRect.intersection(PDFViewport.visibleBounds(in: view))
            guard visible.width > 1, visible.height > 1 else { return nil }
            let top = view.isFlipped ? visible.minY - view.bounds.minY : view.bounds.maxY - visible.maxY
            return CGRect(x: viewport.minX + visible.minX - view.bounds.minX,
                          y: viewport.minY + top, width: visible.width, height: visible.height)
        }

        init(onPositionChange: @escaping (PDFPagePosition) -> Void) {
            self.onPositionChange = onPositionChange
        }

        func attach(to view: PDFView) {
            pdfView = view
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(pageDidChange(_:)),
                name: .PDFViewPageChanged,
                object: view
            )
        }

        func apply(_ request: DocumentReadingSession.Request?, in view: PDFView) {
            guard let request, request.url == loadedURL, request.id != lastRequest else { return }
            lastRequest = request.id
            if case .scroll(let move) = request.action {
                scroll(move, in: view)
                return
            }
            let anchor = PDFReadingAnchor(view)
            switch request.action {
            case .scroll: return
            case .larger:
                view.autoScales = false
                view.zoomIn(nil)
            case .smaller:
                view.autoScales = false
                view.zoomOut(nil)
            case .fit: view.autoScales = true
            }
            anchor?.restore(in: view)
            if clip != nil { observeViewport(view) }
            reportPosition()
        }

        private func scroll(_ move: DocumentReadingSession.Scroll, in view: PDFView) {
            guard let content = view.documentView, let scroll = content.enclosingScrollView else { return }
            let clip = scroll.contentView
            let document = clip.documentRect
            var bounds = clip.bounds
            let top = clip.isFlipped ? bounds.minY - document.minY : document.maxY - bounds.maxY
            let y = move.offset(from: top, height: bounds.height, maximum: document.height - bounds.height)
            bounds.origin.y = clip.isFlipped ? document.minY + y : document.maxY - y - bounds.height
            clip.scroll(to: clip.constrainBoundsRect(bounds).origin)
            scroll.reflectScrolledClipView(clip)
            reportPosition()
        }

        private func savePosition() {
            guard restoring == nil, let loadedURL, let view = pdfView, let document = view.document,
                  let destination = view.currentDestination, let page = destination.page else { return }
            let index = document.index(for: page)
            guard index < document.pageCount else { return }
            let frame = view.convert(page.bounds(for: view.displayBox), from: page)
            let topVisible = view.isFlipped ? frame.minY >= view.bounds.minY - 1 : frame.maxY <= view.bounds.maxY + 1
            let atStart = index == 0 && view.autoScales && topVisible
            session?.remember(atStart ? nil : .pdf(page: index, point: destination.point,
                                                 scale: view.autoScales ? nil : view.scaleFactor), for: loadedURL)
        }

        func load(_ url: URL, in view: PDFView) {
            guard loadedURL != url else { return }
            savePosition()
            restoring?.cancel()
            restoring = nil
            lastRequest = session?.request?.id
            view.autoScales = true
            stopPreparing()
            measuredViewport = nil
            lastPosition = nil
            loadedURL = url
            view.document = PDFDocument(url: url)
            if case let .pdf(index, point, scale) = session?.bookmark(for: url), let document = view.document {
                // The external file may have been replaced by a shorter revision.
                guard (0..<document.pageCount).contains(index), let page = document.page(at: index) else {
                    session?.remember(nil, for: url)
                    reportPosition()
                    return
                }
                restoring = Task { @MainActor [weak self, weak view] in
                    for _ in 0..<24 {
                        await Task.yield()
                        guard !Task.isCancelled, let view else { return }
                        if view.bounds.width > 1, view.bounds.height > 1, view.documentView != nil {
                            view.layoutSubtreeIfNeeded()
                            if let scale {
                                view.autoScales = false
                                view.scaleFactor = scale
                            }
                            view.go(to: PDFDestination(page: page, at: point))
                            break
                        }
                        try? await Task.sleep(for: .milliseconds(16))
                    }
                    self?.restoring = nil
                    self?.reportPosition()
                }
                return
            }
            // Reporting synchronously here would mutate SwiftUI state during a
            // view update; let the update finish first.
            reportPosition()
        }

        func detach() {
            savePosition()
            restoring?.cancel()
            restoring = nil
            stopPreparing()
            measurement?.cancel()
            NotificationCenter.default.removeObserver(self)
            // AppKit can retain a dismantled view beyond its final frame.
            // Release decoded pages after saving the destination and removing observers.
            pdfView?.document = nil
            pdfView = nil
            loadedURL = nil
        }

        @objc private func pageDidChange(_ notification: Notification) {
            reportPosition()
        }

        private func reportPosition() {
            // PDFKit can publish several intermediate pages in one layout pass.
            // Read the final page after SwiftUI finishes updating the view.
            guard pendingReport == nil else { return }
            pendingReport = Task { @MainActor [weak self] in
                guard let self else { return }
                pendingReport = nil
                guard restoring == nil, let view = pdfView, loadedURL != nil else { return }
                let document = view.document
                // A direct clip scroll can leave PDFKit's currentPage on the previous sheet.
                let page = PDFReadingAnchor(view)?.page ?? view.currentPage
                let index = page.flatMap { document?.index(for: $0) } ?? 0
                let position = PDFPagePosition(pageIndex: index, pageCount: document?.pageCount ?? 0,
                                               isLocked: document?.isLocked ?? false)
                guard lastPosition != position else { return }
                lastPosition = position
                onPositionChange(position)
            }
        }
    }
}

/// Keep the page point under the visible center through keyboard/menu zoom.
/// PDFKit continues to handle trackpad magnification and text selection.
@MainActor
struct PDFReadingAnchor {
    let page: PDFPage
    let point: CGPoint

    init?(_ view: PDFView) {
        guard let clip = view.documentView?.enclosingScrollView?.contentView else { return nil }
        let center = view.convert(CGPoint(x: clip.bounds.midX, y: clip.bounds.midY), from: clip)
        guard let page = view.page(for: center, nearest: true) else { return nil }
        self.page = page
        point = view.convert(center, to: page)
    }

    func restore(in view: PDFView) {
        view.layoutSubtreeIfNeeded()
        guard page.document === view.document, let scroll = view.documentView?.enclosingScrollView else { return }
        let clip = scroll.contentView
        let target = clip.convert(view.convert(point, from: page), from: view)
        var bounds = clip.bounds
        bounds.origin.x += target.x - bounds.midX
        bounds.origin.y += target.y - bounds.midY
        clip.scroll(to: clip.constrainBoundsRect(bounds).origin)
        scroll.reflectScrolledClipView(clip)
    }
}

/// A single viewport, including the exact page offsets and display scale.
/// The bitmap is disposable and never used for live reading or persisted.
nonisolated struct PDFViewport: Equatable, Sendable {
    struct Page: Equatable, Sendable {
        let number: Int
        let rect: CGRect
    }

    let size: CGSize
    let scale: CGFloat
    let background: CGColor
    let contentRect: CGRect
    let pages: [Page]

    // A legacy scrollbar reserves space inside PDFView. The snapshot keeps
    // the full canvas but must not reveal paper hidden behind the scrollbars.
    @MainActor static func visibleBounds(in view: PDFView) -> CGRect {
        guard let clip = view.documentView?.enclosingScrollView?.contentView else { return view.bounds }
        let visible = view.convert(clip.bounds, from: clip).intersection(view.bounds)
        return visible.isEmpty ? view.bounds : visible
    }

    @MainActor init?(_ view: PDFView) {
        let bounds = view.bounds
        guard let document = view.document, bounds.width > 1, bounds.height > 1 else { return nil }
        size = bounds.size
        scale = min(2, view.window?.backingScaleFactor ?? 2, 2048 / max(bounds.width, bounds.height))
        background = view.backgroundColor.cgColor
        let visible = Self.visibleBounds(in: view)
        contentRect = CGRect(x: visible.minX - bounds.minX,
                             y: view.isFlipped ? bounds.maxY - visible.maxY : visible.minY - bounds.minY,
                             width: visible.width, height: visible.height)
        pages = view.visiblePages.compactMap { page in
            let frame = view.convert(page.bounds(for: view.displayBox), from: page)
            guard frame.intersects(visible) else { return nil }
            let y = view.isFlipped ? bounds.maxY - frame.maxY : frame.minY - bounds.minY
            let rect = CGRect(x: frame.minX - bounds.minX, y: y, width: frame.width, height: frame.height)
            return Page(number: document.index(for: page) + 1, rect: rect)
        }
        if pages.isEmpty { return nil }
    }

    func render(document: CGPDFDocument?) -> CGImage? {
        guard !Task.isCancelled, let document, document.isUnlocked,
              let context = CGContext(data: nil, width: Int(ceil(size.width * scale)),
                height: Int(ceil(size.height * scale)), bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.scaleBy(x: scale, y: scale)
        context.setFillColor(background)
        context.fill(CGRect(origin: .zero, size: size))
        context.clip(to: contentRect)
        for page in pages {
            guard !Task.isCancelled, let ref = document.page(at: page.number) else { return nil }
            DocumentThumbnailGenerator.drawPaper(ref, in: page.rect, context: context)
        }
        return context.makeImage()
    }
}
