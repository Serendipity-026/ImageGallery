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
