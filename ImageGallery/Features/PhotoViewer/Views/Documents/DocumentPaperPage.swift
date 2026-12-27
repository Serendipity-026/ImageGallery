//
//  DocumentPaperPage.swift
//  ImageGallery
//
//  Shared paper card for documents that render inside the viewer. Quick Look
//  pages and the in-app Markdown renderer both sit on the same page shape,
//  margins, radius and shadow, so every document reads as one sheet on the
//  content canvas instead of as a file filling the window.
//

import SwiftUI

/// Light paper and ink furniture used by the Markdown page. The page stays
/// light in both window appearances, matching PDF and Quick Look pages.
nonisolated enum DocumentPaperPalette {
    static let page = Color(nsColor: NSColor.white)
    static let codeBackground = Color(nsColor: NSColor(calibratedWhite: 0.955, alpha: 1))
    static let rule = Color(nsColor: NSColor(calibratedWhite: 0.78, alpha: 1))
}

struct DocumentPaperPage<Content: View>: View {
    let aspect: CGFloat
    /// When set, the paper reports its on-screen rectangle to the shared
    /// viewer transition so opening the document can fly its thumbnail page
    /// into place instead of cross-fading.
    let photoID: UUID?
    private let readingLayout: Bool
    private let content: Content

    /// Margins around the paper. The bottom one keeps the page clear of the
    /// position chip and the filmstrip that hover over the canvas.
    private var canvasInsets: EdgeInsets {
        EdgeInsets(top: 24, leading: 40, bottom: 56, trailing: 40)
    }

    init(aspect: CGFloat, photoID: UUID? = nil, readingLayout: Bool = false, @ViewBuilder content: () -> Content) {
        self.readingLayout = readingLayout
        self.aspect = aspect
        self.photoID = photoID
        self.content = content()
    }

    var body: some View {
        GeometryReader { proxy in
            let available = CGSize(
                width: max(proxy.size.width - canvasInsets.leading - canvasInsets.trailing, 1),
                height: max(proxy.size.height - canvasInsets.top - canvasInsets.bottom, 1)
            )
            let paper = readingLayout ? MarkdownPaperLayout.readingSize(in: proxy.size)
                : DocumentPageMetrics.fittedPaperSize(in: available, aspect: aspect)

            content
                .frame(width: paper.width, height: paper.height)
                .background(DocumentPaperPalette.page)
                .environment(\.colorScheme, .light)
                .clipShape(RoundedRectangle(cornerRadius: Radius.xs, style: .continuous))
                .shadow(
                    color: Elevation.elevated.color,
                    radius: Elevation.elevated.radius,
                    x: Elevation.elevated.x,
                    y: Elevation.elevated.y
                )
                .overlay {
                    if let photoID {
                        DocumentViewerTransitionDestination(photoID: photoID)
                    }
                }
                .frame(width: max(proxy.size.width, 1), height: max(proxy.size.height, 1))
        }
        .accessibilityElement(children: .contain)
    }
}
