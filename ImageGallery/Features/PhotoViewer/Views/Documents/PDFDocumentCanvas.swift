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

    init(pageIndex: Int, pageCount: Int) {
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

    /// Paper margins around the page column. The bottom margin keeps the page
    /// clear of the viewer's bottom chrome (page counter, filmstrip), matching
    /// the paper canvas used by other document formats.
    private let columnInsets = EdgeInsets(top: 24, leading: 40, bottom: 56, trailing: 40)

    var body: some View {
        GeometryReader { proxy in
            let availableWidth = proxy.size.width - columnInsets.leading - columnInsets.trailing
            let availableHeight = proxy.size.height - columnInsets.top - columnInsets.bottom
            let columnWidth = min(
                max(availableWidth, 1),
                DocumentPageMetrics.maximumPaperWidth
            )
            let paperAspect = max(DocumentPaperAspect.aspect(for: url), 0.1)
            let paperHeight = min(max(availableHeight, 1), columnWidth / paperAspect)

            PDFDocumentView(url: url, onPositionChange: onPositionChange)
                .frame(width: columnWidth, height: max(availableHeight, 1))
                .overlay(alignment: .top) {
                    if let photoID {
                        DocumentViewerTransitionDestination(photoID: photoID)
                            .frame(width: columnWidth, height: paperHeight)
                    }
                }
                .frame(width: max(proxy.size.width, 1), height: max(proxy.size.height, 1))
        }
        .background(Surface.contentCanvas)
        .accessibilityElement(children: .contain)
    }
}

struct PDFDocumentView: NSViewRepresentable {
    let url: URL
    let onPositionChange: (PDFPagePosition) -> Void

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.displaysPageBreaks = true
        view.displaysAsBook = false
        view.pageShadowsEnabled = true
        // Match the viewer matte so the reading surface is one continuous
        // background around the paper, not a white PDF rectangle in a window.
        view.backgroundColor = Surface.contentCanvasNSColor
        context.coordinator.attach(to: view)
        context.coordinator.load(url, in: view)
        return view
    }

    func updateNSView(_ nsView: PDFView, context: Context) {
        context.coordinator.onPositionChange = onPositionChange
        context.coordinator.load(url, in: nsView)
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

        private weak var pdfView: PDFView?
        private var loadedURL: URL?
        private var loadGeneration = 0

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

        func load(_ url: URL, in view: PDFView) {
            guard loadedURL != url else { return }
            loadedURL = url
            loadGeneration &+= 1
            view.document = PDFDocument(url: url)
            // Reporting synchronously here would mutate SwiftUI state during a
            // view update; let the update finish first.
            reportPosition()
        }

        func detach() {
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
                position = PDFPagePosition(pageIndex: index, pageCount: document.pageCount)
            } else {
                position = PDFPagePosition(pageIndex: 0, pageCount: 0)
            }
            // A queued report must not outlive its reader or update a newer
            // document after SwiftUI has reused the coordinator.
            Task { @MainActor [weak self, weak pdfView] in
                guard let self, let pdfView,
                      self.pdfView === pdfView, self.loadedURL == reportedURL,
                      self.loadGeneration == reportedGeneration else { return }
                self.onPositionChange(position)
            }
        }
    }
}
