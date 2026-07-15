import AppKit
import SwiftUI

struct PersistentScrollbarScrollView<Content: View>: NSViewRepresentable {
    let content: Content
    private let contentIdentity: AnyHashable
    let onVisibleRectChange: (CGRect) -> Void

    init(
        contentIdentity: some Hashable = 0,
        onVisibleRectChange: @escaping (CGRect) -> Void = { _ in },
        @ViewBuilder content: () -> Content
    ) {
        self.content = content()
        self.contentIdentity = AnyHashable(contentIdentity)
        self.onVisibleRectChange = onVisibleRectChange
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    /// `NSScrollView` otherwise reports its previous fitting width back to
    /// SwiftUI. During a NavigationSplitView sidebar transition that leaves the
    /// grid at the old detail width and creates an empty trailing column.
    func sizeThatFits(
        _ proposal: ProposedViewSize,
        nsView: NSScrollView,
        context: Context
    ) -> CGSize? {
        guard let width = proposal.width, let height = proposal.height else {
            return nil
        }
        return CGSize(width: width, height: height)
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
        context.coordinator.contentIdentity = contentIdentity
        context.coordinator.startObserving(scrollView, onVisibleRectChange: onVisibleRectChange)

        configure(scrollView)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        if context.coordinator.contentIdentity != contentIdentity {
            context.coordinator.hostingView?.rootView = content
            context.coordinator.contentIdentity = contentIdentity
            PerformanceSignposts.gridHostingContentReloaded()
        }
        context.coordinator.updateVisibleRectHandler(onVisibleRectChange)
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

    @MainActor
    final class Coordinator {
        var hostingView: NSHostingView<Content>?
        var widthConstraint: NSLayoutConstraint?
        var contentIdentity: AnyHashable?
        private var visibleRectObserver: ScrollViewVisibleRectObserver?

        deinit {
            if let visibleRectObserver {
                NotificationCenter.default.removeObserver(visibleRectObserver)
            }
        }

        func startObserving(_ scrollView: NSScrollView, onVisibleRectChange: @escaping (CGRect) -> Void) {
            let observer = ScrollViewVisibleRectObserver(
                scrollView: scrollView,
                handler: onVisibleRectChange
            )
            visibleRectObserver = observer
            scrollView.contentView.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(
                observer,
                selector: #selector(ScrollViewVisibleRectObserver.boundsDidChange),
                name: NSView.boundsDidChangeNotification,
                object: scrollView.contentView
            )
            onVisibleRectChange(scrollView.documentVisibleRect)
        }

        func updateVisibleRectHandler(_ handler: @escaping (CGRect) -> Void) {
            visibleRectObserver?.handler = handler
        }
    }
}

@MainActor
private final class ScrollViewVisibleRectObserver: NSObject {
    weak var scrollView: NSScrollView?
    var handler: (CGRect) -> Void

    init(scrollView: NSScrollView, handler: @escaping (CGRect) -> Void) {
        self.scrollView = scrollView
        self.handler = handler
    }

    @objc func boundsDidChange(_ notification: Notification) {
        guard let scrollView else { return }
        handler(scrollView.documentVisibleRect)
    }
}

private final class FlippedDocumentView: NSView {
    override var isFlipped: Bool { true }
}
