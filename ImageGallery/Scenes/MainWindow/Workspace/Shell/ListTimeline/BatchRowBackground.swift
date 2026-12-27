import SwiftUI
import AppKit

/// Table has no per-row background API on macOS. Anchor this decoration
/// in the name cell and keep the native selection, focus and AX machinery.
struct BatchRowBackground: NSViewRepresentable {
    let active: Bool
    let accent: Color

    func makeNSView(context: Context) -> Anchor { Anchor() }

    func updateNSView(_ anchor: Anchor, context: Context) {
        let palette = BatchSelectionPalette(
            dark: context.environment.colorScheme == .dark,
            active: active,
            accent: NSColor(Color(accent.resolve(in: context.environment)))
        )
        anchor.band.fill = palette.fill
        anchor.band.mark = palette.mark
        anchor.band.needsDisplay = true
        anchor.attach()
    }

    static func dismantleNSView(_ anchor: Anchor, coordinator: ()) {
        anchor.band.removeFromSuperview()
    }

    final class Anchor: NSView {
        let band = Band()
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            attach()
        }

        func attach() {
            var parent = superview
            while let view = parent, !(view is NSTableRowView) { parent = view.superview }
            guard let row = parent as? NSTableRowView, window != nil else {
                band.removeFromSuperview()
                return
            }
            guard band.superview !== row else { return }
            band.removeFromSuperview()
            band.frame = row.bounds
            band.autoresizingMask = [.width, .height]
            row.addSubview(band, positioned: .below, relativeTo: nil)
        }
    }

    final class Band: NSView {
        var fill = NSColor.clear
        var mark = NSColor.clear
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func draw(_ dirtyRect: NSRect) {
            fill.setFill()
            bounds.fill()
            mark.setFill()
            NSRect(x: 0, y: 0, width: 3, height: bounds.height).fill()
        }
    }
}
