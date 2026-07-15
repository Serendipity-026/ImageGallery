//
//  ToolbarIconStyle.swift
//  ImageGallery
//
//  Shared toolbar icon tokens.
//

import SwiftUI

/// Centralizes toolbar symbol size, weight, frame, and rendering mode.
enum ToolbarIconStyle {
    /// Toolbar SF Symbol size.
    static let size: CGFloat = LayoutMetrics.toolbarIcon

    /// Resting toolbar symbol weight.
    static let weight: Font.Weight = .regular

    /// Toolbar control frame size.
    static let frame: CGFloat = LayoutMetrics.toolbarFrame

    /// Monochrome rendering keeps toolbar tint behavior consistent.
    static let renderingMode: SymbolRenderingMode = .monochrome
}

extension View {
    /// Shared visual contract for icon-only items in the main macOS toolbar.
    /// It keeps menus and buttons on the same optical size and hit target while
    /// leaving hover, pressed, disabled, and accessibility behaviour native.
    func photosToolbarIconControl() -> some View {
        self
            .labelStyle(.iconOnly)
            .controlSize(.regular)
            .symbolRenderingMode(ToolbarIconStyle.renderingMode)
            .font(.system(size: ToolbarIconStyle.size, weight: ToolbarIconStyle.weight))
            .frame(width: ToolbarIconStyle.frame, height: ToolbarIconStyle.frame)
            .contentShape(Rectangle())
    }
}
