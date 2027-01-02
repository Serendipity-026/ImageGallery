//
//  PDFViewport.swift
//  ImageGallery
//
//  Immutable snapshot of the pages visible in the PDF reader, used to rasterize
//  a ready cover while the live PDFView is being created.
//

import AppKit
import PDFKit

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
        contentRect = CGRect(
            x: visible.minX - bounds.minX,
            y: view.isFlipped ? bounds.maxY - visible.maxY : visible.minY - bounds.minY,
            width: visible.width, height: visible.height)
        func visiblePages(_ candidates: [PDFPage]) -> [Page] {
            candidates.compactMap { page in
                let frame = view.convert(page.bounds(for: view.displayBox), from: page)
                guard frame.intersects(visible) else { return nil }
                let y = view.isFlipped ? bounds.maxY - frame.maxY : frame.minY - bounds.minY
                let rect = CGRect(x: frame.minX - bounds.minX, y: y, width: frame.width, height: frame.height)
                return Page(number: document.index(for: page) + 1, rect: rect)
            }
        }
        // Hidden/offscreen PDF views (tests, background snapshots) can briefly
        // report no visiblePages after a scale change. Fall back to the current
        // page, then to the document's laid-out pages, so geometry snapshots do
        // not disappear while PDFKit settles.
        let reported = view.visiblePages
        let candidatePages: [Page]
        if !reported.isEmpty {
            candidatePages = visiblePages(reported)
        } else if let current = view.currentPage {
            candidatePages = visiblePages([current])
        } else {
            candidatePages = []
        }
        if candidatePages.isEmpty {
            let allPages = (0..<document.pageCount).compactMap { document.page(at: $0) }
            pages = visiblePages(allPages)
        } else {
            pages = candidatePages
        }
        if pages.isEmpty { return nil }
    }

    func render(document: CGPDFDocument?) -> CGImage? {
        guard !Task.isCancelled, let document, document.isUnlocked,
            let context = CGContext(
                data: nil, width: Int(ceil(size.width * scale)),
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
