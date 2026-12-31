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

    static let proseLineSpacing: CGFloat = 5
    static let compactLineSpacing: CGFloat = 3
    static let listSpacing = Spacing.sm

    static func markerWidth(for list: MarkdownList) -> CGFloat {
        guard list.isOrdered else {
            return list.items.contains { $0.checkbox != nil } ? Spacing.lg : Spacing.md
        }
        let last = list.items.lazy.compactMap(\.ordinal).max() ?? list.startIndex
        let digits = String(last).count
        return max(Spacing.lg, CGFloat(digits + 1) * Spacing.sm)
    }

    static func headingSpace(before index: Int, in blocks: [MarkdownBlock]) -> CGFloat {
        guard index > 0, case let .heading(level, _) = blocks[index] else { return 0 }
        if case .heading = blocks[index - 1] { return 0 }
        return level <= 2 ? Spacing.md : (level == 3 ? Spacing.sm : Spacing.xs)
    }

    // Stop before constructing offscreen views. Count only guaranteed spacing
    // and a conservative text line for nonempty blocks. A return image can
    // start partway through a very tall block, so exclude it from the budget.
    static func snapshotEnd(_ blocks: [MarkdownBlock], from first: Int, height: CGFloat,
                            frames: [Int: CGRect] = [:]) -> Int {
        // A measured row reaching the bottom (including its trailing gap)
        // completes the visible slice. Fall back to conservative estimates
        // when the lazy stack has not reported a continuous run of frames.
        var index = first
        while index < blocks.count, let frame = frames[index], frame.height > 0 {
            if frame.maxY + blockSpacing >= height { return index + 1 }
            index += 1
        }
        var remaining = height + blockSpacing
        var end = first
        while end < blocks.count, remaining > 0 {
            let block = blocks[end]
            if end != first {
                remaining -= blockSpacing
                switch block {
                case .heading(_, let text), .paragraph(let text), .quote(let text):
                    if !text.characters.isEmpty { remaining -= 12 }
                case .list(let list):
                    // Each row always has a marker, even when the text is empty.
                    remaining -= CGFloat(list.items.count) * 12 + CGFloat(max(0, list.items.count - 1)) * listSpacing
                case .table(let table):
                    remaining -= CGFloat(table.rows.count) * Spacing.sm
                default: break
                }
            }
            end += 1
        }
        return end
    }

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
    /// Installs this renderer into the Core document-thumbnail pipeline.
    /// Called once during app composition; Core never imports the feature.
    static func installDocumentCoverRenderer() {
        TypesetDocumentCoverRenderer.installMarkdown { url, maxPixelSize in
            await image(at: url, maxPixelSize: maxPixelSize)
        }
    }

    /// Returns a page-shaped thumbnail for a Markdown document, or nil when the
    /// document cannot be parsed or rendered offscreen.
    static func image(at url: URL, maxPixelSize: CGFloat) async -> CGImage? {
        guard maxPixelSize > 0 else { return nil }
        guard let document = await MarkdownDocumentStore.shared.document(for: url) else {
            return nil
        }
        guard !Task.isCancelled else { return nil }
        return render(document: document, maxPixelSize: maxPixelSize)
    }

    static func render(document: MarkdownDocument, maxPixelSize: CGFloat) -> CGImage? {
        let page = MarkdownThumbnailPage(document: document)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: page)
        // Keep the authored point layout. Use the smallest integral scale
        // covering the requested long edge, then downsample once.
        renderer.scale = min(4, max(1, ceil(maxPixelSize / MarkdownPaperLayout.pageHeight)))
        renderer.isOpaque = true
        guard let cgImage = renderer.cgImage else { return nil }

        return DocumentPageThumbnailComposer.compose(
            cgImage,
            aspect: DocumentPageMetrics.portraitAspect,
            longestEdge: maxPixelSize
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
    var snapshot: MarkdownViewport?

    var body: some View {
        MarkdownBlocksView(document: document, firstBlock: firstBlock, columnWidth: columnWidth, snapshotHeight: height, snapshot: snapshot)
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
