import SwiftUI
import AppKit

/// A warm sidebar accent that stays legible in either system appearance.
enum SidebarAccent {
    static let selection = Color(red: 0.67, green: 0.29, blue: 0.18)
    static let color = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.90, green: 0.55, blue: 0.40, alpha: 1)
            : NSColor(srgbRed: 0.67, green: 0.29, blue: 0.18, alpha: 1)
    })
}

/// Keep the sidebar's native selection and keyboard behavior while allowing
/// its orange selection treatment to be the only painted highlight.
struct SidebarSelectionHighlightSuppression: NSViewRepresentable {
    func makeNSView(context: Context) -> SidebarSelectionHighlightObserver {
        SidebarSelectionHighlightObserver()
    }
    func updateNSView(_ view: SidebarSelectionHighlightObserver, context: Context) {
        view.scheduleUpdate()
    }
    static func dismantleNSView(_ view: SidebarSelectionHighlightObserver, coordinator: ()) {
        view.restoreHighlight()
    }
}

final class SidebarSelectionHighlightObserver: NSView {
    private weak var outlineView: NSOutlineView?
    private var originalHighlightStyle: NSTableView.SelectionHighlightStyle?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { restoreHighlight() }
        else { scheduleUpdate() }
    }

    func scheduleUpdate() {
        DispatchQueue.main.async { [weak self] in self?.updateHighlight() }
    }

    private func updateHighlight() {
        // The representable is a background of this List. Search its nearest
        // hosting ancestors first, and never search the entire window.
        var ancestor = superview
        for _ in 0..<5 {
            guard let host = ancestor else { break }
            if let outline = findOutline(in: host) {
                if outlineView !== outline {
                    restoreHighlight()
                    outlineView = outline
                    originalHighlightStyle = outline.selectionHighlightStyle
                }
                outline.selectionHighlightStyle = .none
                return
            }
            ancestor = host.superview
        }
    }

    private func findOutline(in view: NSView) -> NSOutlineView? {
        if let outline = view as? NSOutlineView { return outline }
        for child in view.subviews {
            if let result = findOutline(in: child) { return result }
        }
        return nil
    }

    func restoreHighlight() {
        if let outlineView, let originalHighlightStyle {
            outlineView.selectionHighlightStyle = originalHighlightStyle
        }
        outlineView = nil
        originalHighlightStyle = nil
    }
}
