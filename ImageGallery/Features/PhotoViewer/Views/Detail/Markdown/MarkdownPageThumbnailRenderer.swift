//
//  MarkdownPageThumbnailRenderer.swift
//  ImageGallery
//
//  Renders the first page of a Markdown document with the same block view and
//  typography used by the immersive viewer. A grid thumbnail and the page the
//  transition lands on therefore share one layout, instead of Quick Look's
//  text sheet being swapped for the app's typeset page.
//

import AppKit
import SwiftUI

/// Shared page geometry for the live Markdown page and its thumbnail.
enum MarkdownPaperLayout {
    /// The layout width the page is authored at. The live page is fitted into
    /// the viewer's paper card; the thumbnail is rendered at this width and
    /// then downsampled to the requested pixel tier.
    static let pageWidth: CGFloat = 512
    static let blockSpacing: CGFloat = 14
    // Even zero-height blocks are separated by blockSpacing.
    static var pageBlockLimit: Int { Int(ceil(pageHeight / blockSpacing)) + 2 }

    static func readingSize(in canvas: CGSize) -> CGSize {
        let margin = min(40, max(12, (canvas.width - pageWidth) / 2))
        let width = max(1, canvas.width - 2 * margin)
        let height = max(1, canvas.height - 80)
        let paperWidth = min(width, max(pageWidth, height * DocumentPageMetrics.portraitAspect),
                             DocumentPageMetrics.maximumPaperWidth)
        return CGSize(width: paperWidth, height: min(height, paperWidth / DocumentPageMetrics.portraitAspect))
    }
    static var pageHeight: CGFloat {
        pageWidth / DocumentPageMetrics.portraitAspect
    }
    static var textWidth: CGFloat { pageWidth - insets.leading - insets.trailing }
    static let insets = EdgeInsets(top: 48, leading: 52, bottom: 48, trailing: 52)
}

@MainActor
enum MarkdownPageThumbnailRenderer {
    /// Returns a page-shaped thumbnail for a Markdown document, or nil when the
    /// document cannot be parsed or rendered offscreen.
    static func image(at url: URL, maxPixelSize: CGFloat) async -> NSImage? {
        guard maxPixelSize > 0 else { return nil }
        guard let document = await MarkdownDocumentStore.shared.document(for: url) else {
            return nil
        }
        guard !Task.isCancelled else { return nil }
        return render(document: document, maxPixelSize: maxPixelSize)
    }

    static func render(document: MarkdownDocument, maxPixelSize: CGFloat) -> NSImage? {
        let page = MarkdownThumbnailPage(document: document)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: page)
        // Render at retina scale, then let DocumentPageThumbnailComposer fit the
        // page into the tier. A 512pt page at 2x is 1024px, enough for the
        // flight overlay before the live page takes over.
        renderer.scale = min(4, max(2, ceil(maxPixelSize / MarkdownPaperLayout.pageWidth)))
        renderer.isOpaque = true
        guard let cgImage = renderer.cgImage else { return nil }

        let rendition = DocumentPageThumbnailComposer.compose(
            cgImage,
            aspect: DocumentPageMetrics.portraitAspect,
            longestEdge: maxPixelSize
        )
        return NSImage(
            cgImage: rendition,
            size: NSSize(width: rendition.width, height: rendition.height)
        )
    }
}

struct MarkdownThumbnailPage: View {
    let document: MarkdownDocument
    var firstBlock = 0
    var offset: CGFloat = 0
    var height = MarkdownPaperLayout.pageHeight
    var columnWidth = MarkdownPaperLayout.textWidth
    var leading = MarkdownPaperLayout.insets.leading

    var body: some View {
        MarkdownBlocksView(document: document, firstBlock: firstBlock)
            .frame(width: columnWidth, alignment: .leading)
            .padding(.leading, leading)
            .padding(.top, MarkdownPaperLayout.insets.top)
            .fixedSize(horizontal: false, vertical: true)
            .offset(y: -offset)
            .frame(
                width: columnWidth + 2 * leading,
                height: height,
                alignment: .topLeading
            )
            .background(DocumentPaperPalette.page)
            .clipped()
    }
}
