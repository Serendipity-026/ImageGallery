import AppKit
import SwiftUI

struct PersistentScrollbarScrollView<Content: View>: NSViewRepresentable {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        let hostingView = NSHostingView(rootView: content)

        hostingView.translatesAutoresizingMaskIntoConstraints = false

        scrollView.drawsBackground = false
        scrollView.hasHorizontalScroller = false
        scrollView.borderType = .noBorder

        let documentView = FlippedDocumentView()
        documentView.translatesAutoresizingMaskIntoConstraints = false
        documentView.addSubview(hostingView)
        scrollView.documentView = documentView

        let widthConstraint = documentView.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor)
        NSLayoutConstraint.activate([
            widthConstraint,
            hostingView.leadingAnchor.constraint(equalTo: documentView.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: documentView.trailingAnchor),
            hostingView.topAnchor.constraint(equalTo: documentView.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: documentView.bottomAnchor)
        ])

        context.coordinator.hostingView = hostingView
        context.coordinator.widthConstraint = widthConstraint

        configure(scrollView)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.hostingView?.rootView = content
        configure(scrollView)
    }

    private func configure(_ scrollView: NSScrollView) {
        let preferredStyle = NSScroller.preferredScrollerStyle
        scrollView.hasHorizontalScroller = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = preferredStyle == .overlay
        scrollView.scrollerStyle = preferredStyle
        scrollView.verticalScroller?.controlSize = .regular
        scrollView.tile()
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    final class Coordinator {
        var hostingView: NSHostingView<Content>?
        var widthConstraint: NSLayoutConstraint?
    }
}

private final class FlippedDocumentView: NSView {
    override var isFlipped: Bool { true }
}
