//
//  DocumentViewerTransitionDestination.swift
//  ImageGallery
//
//  The opening cover yields after layout and a display pass. A reader
//  can supply its current viewport on demand when the user returns.
//

import SwiftUI

/// Publishes the screen rectangle of the paper page to the shared transition.
/// The measured view must already be the paper-sized rectangle; this reporter
/// only reads its own global frame.
struct DocumentViewerTransitionDestination: View {
    let photoID: UUID
    var contentScale: CGFloat = 1
    var clipsPage = false
    var snapshot: (@MainActor () -> NSImage?)? = nil
    @Environment(PhotoViewerTransitionState.self) private var transition: PhotoViewerTransitionState?

    var body: some View {
        GeometryReader { proxy in
            let frame = proxy.frame(in: .global)
            DocumentPaintReporter(photoID: photoID)
                .onChange(of: transition?.generation, initial: true) { publish(frame) }
                .task(id: transition?.generation) {
                    guard clipsPage, let transition, let snapshot else { return }
                    let generation = transition.generation
                    // Let the live blocks publish their geometry before replay.
                    await Task.yield()
                    guard !Task.isCancelled, transition.generation == generation,
                          transition.source?.photoID == photoID, transition.needsOpeningPaper,
                          let image = snapshot() else { return }
                    transition.offerOpeningPaper(image, viewport: frame, id: photoID, generation: generation)
                }
                .onChange(of: contentScale) { publish(frame) }
                .onChange(of: frame) { _, newFrame in publish(newFrame) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func publish(_ rect: CGRect) {
        guard rect.width > 1, rect.height > 1 else { return }
        transition?.publishDocument(rect, photoID: photoID, viewport: clipsPage ? rect : nil, snapshot: snapshot)
    }
}

/// Mount only after the cover has landed. Geometry alone can be available
/// before the AppKit reader has participated in a display pass.
struct DocumentPaintReporter: View {
    let photoID: UUID
    @Environment(PhotoViewerTransitionState.self) private var transition: PhotoViewerTransitionState?

    var body: some View {
        if let transition, transition.source?.photoID == photoID,
           !transition.isFlying, !transition.isReversing, !transition.documentPainted {
            DisplayProbe { [weak transition, generation = transition.generation] in
                transition?.markDocumentPainted(photoID, generation: generation)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        } else {
            Color.clear.allowsHitTesting(false)
        }
    }

    private struct DisplayProbe: NSViewRepresentable {
        let displayed: @MainActor () -> Void

        func makeNSView(context: Context) -> Probe {
            let probe = Probe()
            probe.callback = displayed
            return probe
        }

        func updateNSView(_ view: Probe, context: Context) {
            view.callback = displayed
            view.needsDisplay = true
        }

        final class Probe: NSView {
            var callback: (@MainActor () -> Void)?
            override func draw(_ dirtyRect: NSRect) {
                guard let callback else { return }
                self.callback = nil
                Task { @MainActor in callback() }
            }
        }
    }
}
