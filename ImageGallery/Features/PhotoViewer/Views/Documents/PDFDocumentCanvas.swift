//
//  PDFDocumentCanvas.swift
//  ImageGallery
//
//  Native reading surface for PDF documents in the immersive viewer.
//
//  Quick Look renders one page into a frame and owns its own page chrome.
//  A PDF is a document you read through, so .pdf opens in PDFKit here: the
//  same dark viewer canvas, a centered page column with paper shadows, and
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
    private let columnInsets = EdgeInsets(top: 24, leading: 40, bottom: 56, trailing: 40)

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
            .frame(width: max(proxy.size.width, 1), height: max(proxy.size.height, 1))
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
        view.displayBox = .mediaBox
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.displaysPageBreaks = true
        view.displaysAsBook = false
        view.pageShadowsEnabled = true
        // Match the viewer matte so the reading surface is one continuous
        // background around the paper, not a white PDF rectangle in a window.
        view.backgroundColor = Surface.contentCanvasNSColor
        context.coordinator.session = session
        context.coordinator.attach(to: view)
        context.coordinator.load(url, in: view)
        return view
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
        private var loadGeneration = 0
        private weak var clip: NSClipView?
        private var preparation: Task<Void, Never>?
        private var prepared: (PDFViewport, NSImage)?
        private var measurement: Task<Void, Never>?
        private var measuredViewport: CGRect?
        private var measuredGeneration: Int?

        func measure(_ viewport: CGRect, photoID: UUID?, transition: PhotoViewerTransitionState?) {
            guard let photoID, let transition, transition.source?.photoID == photoID,
                  viewport.width > 1, viewport.height > 1,
                  measuredViewport != viewport || measuredGeneration != transition.generation else { return }
            measurement?.cancel()
            measuredViewport = viewport
            measuredGeneration = transition.generation
            measurement = Task { @MainActor [weak self, weak transition] in
                // PDFKit finishes fitting the page after SwiftUI assigns the view's bounds.
                for _ in 0..<24 {
                    await Task.yield()
                    guard !Task.isCancelled, let view = self?.pdfView, let transition,
                          transition.source?.photoID == photoID else { return }
                    guard let document = view.document, !document.isLocked, document.pageCount > 0 else {
                        transition.markDestinationLoadFailed(photoID: photoID)
                        return
                    }
                    if let frame = Self.firstPageFrame(view, viewport: viewport) ?? (transition.isFlying ? nil : viewport) {
                        self?.observeViewport(view)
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
            preparation?.cancel()
            preparation = Task { @MainActor [weak self] in
                do { try await Task.sleep(for: .milliseconds(160)) } catch { return }
                guard let url = self?.loadedURL, let view = self?.pdfView,
                      let layout = PDFViewport(view), self?.prepared?.0 != layout else { return }
                // Open a separate CGPDFDocument on the worker. Never send live
                // PDFKit objects or the scroll view across the actor boundary.
                let worker = Task.detached(priority: .utility) {
                    layout.render(document: CGPDFDocument(url as CFURL))
                }
                let result = await withTaskCancellationHandler {
                    await worker.value
                } onCancel: {
                    worker.cancel()
                }
                guard !Task.isCancelled, let result else { return }
                self?.prepared = (layout, NSImage(cgImage: result, size: layout.size))
            }
        }

        private func stopPreparing() {
            preparation?.cancel()
            prepared = nil
            if let clip {
                NotificationCenter.default.removeObserver(self, name: NSView.boundsDidChangeNotification, object: clip)
            }
            clip = nil
        }

        static func firstPageFrame(_ view: PDFView, viewport: CGRect) -> CGRect? {
            guard let page = view.document?.page(at: 0),
                  abs(view.bounds.width - viewport.width) < 1,
                  abs(view.bounds.height - viewport.height) < 1 else { return nil }
            view.layoutSubtreeIfNeeded()
            let pageRect = view.convert(page.bounds(for: view.displayBox), from: page)
            let visible = pageRect.intersection(view.bounds)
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
            switch request.action {
            case .larger:
                view.autoScales = false
                view.zoomIn(nil)
            case .smaller:
                view.autoScales = false
                view.zoomOut(nil)
            case .fit: view.autoScales = true
            }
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
            loadedURL = url
            loadGeneration &+= 1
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
            pdfView = nil
            loadedURL = nil
            loadGeneration &+= 1
        }

        @objc private func pageDidChange(_ notification: Notification) {
            reportPosition()
        }

        private func reportPosition() {
            guard let pdfView, let reportedURL = loadedURL else { return }
            let reportedGeneration = loadGeneration
            let position: PDFPagePosition
            if let document = pdfView.document {
                let index = pdfView.currentPage.map { document.index(for: $0) } ?? 0
                position = PDFPagePosition(pageIndex: index, pageCount: document.pageCount, isLocked: document.isLocked)
            } else {
                position = PDFPagePosition(pageIndex: 0, pageCount: 0)
            }
            // A queued report must not outlive its reader or update a newer
            // document after SwiftUI has reused the coordinator.
            Task { @MainActor [weak self, weak pdfView] in
                guard let self, let pdfView,
                      self.restoring == nil, self.pdfView === pdfView, self.loadedURL == reportedURL,
                      self.loadGeneration == reportedGeneration else { return }
                self.onPositionChange(position)
            }
        }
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
    let pages: [Page]

    @MainActor init?(_ view: PDFView) {
        let bounds = view.bounds
        guard let document = view.document, bounds.width > 1, bounds.height > 1 else { return nil }
        size = bounds.size
        scale = min(2, view.window?.backingScaleFactor ?? 2, 2048 / max(bounds.width, bounds.height))
        background = view.backgroundColor.cgColor
        pages = view.visiblePages.compactMap { page in
            let frame = view.convert(page.bounds(for: view.displayBox), from: page)
            guard frame.intersects(bounds) else { return nil }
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
        for page in pages {
            guard !Task.isCancelled, let ref = document.page(at: page.number) else { return nil }
            DocumentThumbnailGenerator.drawPaper(ref, in: page.rect, context: context)
        }
        return context.makeImage()
    }
}
