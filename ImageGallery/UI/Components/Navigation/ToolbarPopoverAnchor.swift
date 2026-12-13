import AppKit
import SwiftUI

/// Reports a toolbar control's horizontal center in window-content coordinates.
/// The popover itself stays attached to the stable content view, because native
/// toolbar item hosts can be replaced when the active workspace changes.
struct ToolbarPopoverAnchor: NSViewRepresentable {
    let onPositionChange: (CGFloat) -> Void

    func makeNSView(context: Context) -> AnchorView {
        let view = AnchorView()
        view.onPositionChange = onPositionChange
        return view
    }

    func updateNSView(_ view: AnchorView, context: Context) {
        view.onPositionChange = onPositionChange
        view.reportPosition()
    }

    final class AnchorView: NSView {
        var onPositionChange: ((CGFloat) -> Void)?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            reportPosition()
        }

        override func setFrameOrigin(_ newOrigin: NSPoint) {
            super.setFrameOrigin(newOrigin)
            reportPosition()
        }

        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            reportPosition()
        }

        override func layout() {
            super.layout()
            reportPosition()
        }

        func reportPosition() {
            guard let contentView = window?.contentView, bounds.width > 0 else { return }
            let position = convert(bounds, to: contentView).midX
            guard position.isFinite else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.window != nil else { return }
                self.onPositionChange?(position)
            }
        }
    }
}
