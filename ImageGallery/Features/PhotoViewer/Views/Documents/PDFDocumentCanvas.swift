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
                    Text(Copy.Detail.unreadablePDF)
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
