//
//  GlassChromeModifier.swift
//  ImageGallery
//
//  Shared highlight stroke for translucent chrome surfaces.
//

import SwiftUI

struct GlassChromeHighlight<S: InsettableShape>: ViewModifier {
    let shape: S
    let lineWidth: CGFloat

    init(shape: S, lineWidth: CGFloat = 0.5) {
        self.shape = shape
        self.lineWidth = lineWidth
    }

    func body(content: Content) -> some View {
        content.overlay(
            shape.strokeBorder(
                LinearGradient(
                    // Subtle white edge highlight for glass-like chrome.
                    colors: [Color.white.opacity(0.10), Color.white.opacity(0.02)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: lineWidth
            )
        )
    }
}

extension View {
    /// Adds a subtle highlight stroke that follows the supplied chrome shape.
    // access-scan: ignore duplicate_member Swift 合法 func 重载 — generic (S: InsettableShape) + 3 个 convenience (cornerRadius: / capsule / circle), 不同 shape 类型 + lineWidth default
    func glassChromeHighlight<S: InsettableShape>(_ shape: S, lineWidth: CGFloat = 0.5) -> some View {
        modifier(GlassChromeHighlight(shape: shape, lineWidth: lineWidth))
    }
}

// Convenience overloads for common chrome shapes.
extension View {
    /// Rounded-rectangle highlight stroke.
    func glassChromeHighlight(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous, lineWidth: CGFloat = 0.5) -> some View {
        modifier(GlassChromeHighlight(shape: RoundedRectangle(cornerRadius: cornerRadius, style: style), lineWidth: lineWidth))
    }
    /// Capsule highlight stroke.
    func glassChromeHighlightCapsule(lineWidth: CGFloat = 0.5) -> some View {
        modifier(GlassChromeHighlight(shape: Capsule(), lineWidth: lineWidth))
    }
    /// Circle highlight stroke.
    func glassChromeHighlightCircle(lineWidth: CGFloat = 0.5) -> some View {
        modifier(GlassChromeHighlight(shape: Circle(), lineWidth: lineWidth))
    }
}
