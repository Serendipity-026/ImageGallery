//
//  DocumentViewerTransitionDestination.swift
//  ImageGallery
//
//  Documents are live views (Quick Look, PDFKit, the Markdown page), not a
//  decoded still image. There is no "final bitmap" to hand a flight over to,
//  but the paper page itself still has a measurable rectangle. Publishing that
//  rectangle lets the shared-element overlay fly the document thumbnail into
//  the page's exact place, then fade away to reveal the live document.
//

import SwiftUI

/// Publishes the screen rectangle of the paper page to the shared transition.
/// The measured view must already be the paper-sized rectangle; this reporter
/// only reads its own global frame.
struct DocumentViewerTransitionDestination: View {
    let photoID: UUID
    @Environment(PhotoViewerTransitionState.self) private var transition: PhotoViewerTransitionState?

    var body: some View {
        GeometryReader { proxy in
            let frame = proxy.frame(in: .global)
            Color.clear
                .onAppear { publish(frame) }
                .onChange(of: frame) { _, newFrame in publish(newFrame) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func publish(_ rect: CGRect) {
        guard rect.width > 1, rect.height > 1 else { return }
        transition?.publishDestination(rect, image: nil, photoID: photoID)
    }
}
