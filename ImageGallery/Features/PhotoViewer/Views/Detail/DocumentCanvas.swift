//
//  DocumentCanvas.swift
//  ImageGallery
//
//  The paper canvas of the document viewer: a page card centered on the same
//  dark canvas that presents photographs, with margins, a soft shadow, and a
//  subtle clipping radius. Quick Look still renders the page; this view only
//  frames it so a document reads as one page in the library, not as a file
//  filling the window.
//

import SwiftUI

struct DocumentCanvas: View {
    let url: URL

    /// Margins around the paper. The bottom one keeps the page clear of the
    /// position chip and the filmstrip that hover over the canvas.
    private let canvasInsets = EdgeInsets(top: 24, leading: 40, bottom: 56, trailing: 40)

    var body: some View {
        GeometryReader { proxy in
            let available = CGSize(
                width: proxy.size.width - canvasInsets.leading - canvasInsets.trailing,
                height: proxy.size.height - canvasInsets.top - canvasInsets.bottom
            )
            let paper = DocumentPageMetrics.fittedPaperSize(
                in: available,
                aspect: DocumentPaperAspect.aspect(for: url)
            )

            ZStack {
                DocumentPreviewView(url: url)
                    .frame(width: paper.width, height: paper.height)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.xs, style: .continuous))
                    .shadow(
                        color: Elevation.elevated.color,
                        radius: Elevation.elevated.radius,
                        x: Elevation.elevated.x,
                        y: Elevation.elevated.y
                    )
            }
            .frame(width: max(proxy.size.width, 1), height: max(proxy.size.height, 1))
        }
        .accessibilityElement(children: .contain)
    }
}
