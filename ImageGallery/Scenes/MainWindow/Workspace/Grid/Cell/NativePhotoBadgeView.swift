//
//  NativePhotoBadgeView.swift
//  ImageGallery
//
//  Type badge drawn as a capsule so the text is centred by geometry rather
//  than by spaces in the string. Used by the AppKit grid cell.
//

import AppKit

@MainActor
final class NativePhotoBadgeView: NSView {
    private static let horizontalPadding: CGFloat = 6
    private static let verticalPadding: CGFloat = 3
    private static let textAttributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold),
        .foregroundColor: NSColor.white
    ]

    var showsPlay = false {
        didSet { if showsPlay != oldValue { needsDisplay = true } }
    }

    private var iconWidth: CGFloat { showsPlay ? 10 : 0 }

    var text: String = "" {
        didSet {
            guard text != oldValue else { return }
            needsDisplay = true
        }
    }

    var fillColor: NSColor = .clear {
        didSet {
            guard fillColor != oldValue else { return }
            needsDisplay = true
        }
    }

    var borderColor: NSColor = .clear {
        didSet {
            guard borderColor != oldValue else { return }
            needsDisplay = true
        }
    }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }

    func sizeThatFits() -> NSSize {
        let textSize = (text as NSString).size(withAttributes: Self.textAttributes)
        return NSSize(
            width: ceil(textSize.width) + iconWidth + Self.horizontalPadding * 2,
            height: ceil(textSize.height) + Self.verticalPadding * 2
        )
    }

    override func draw(_ dirtyRect: NSRect) {
        let radius = bounds.height / 2
        let path = NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius)
        fillColor.setFill()
        path.fill()
        if borderColor.alphaComponent > 0 {
            borderColor.setStroke()
            path.lineWidth = 1
            path.stroke()
        }

        let textSize = (text as NSString).size(withAttributes: Self.textAttributes)
        let textRect = NSRect(
            x: (bounds.width + iconWidth - textSize.width) / 2,
            y: (bounds.height - textSize.height) / 2,
            width: textSize.width,
            height: textSize.height
        )
        if showsPlay {
            let icon = NSBezierPath()
            let x = Self.horizontalPadding + 1
            icon.move(to: CGPoint(x: x, y: bounds.midY - 3.5))
            icon.line(to: CGPoint(x: x + 6, y: bounds.midY))
            icon.line(to: CGPoint(x: x, y: bounds.midY + 3.5))
            icon.close()
            NSColor.white.setFill()
            icon.fill()
        }
        (text as NSString).draw(in: textRect, withAttributes: Self.textAttributes)
    }
}
