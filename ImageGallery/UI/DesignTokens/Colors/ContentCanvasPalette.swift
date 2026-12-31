//
//  ContentCanvasPalette.swift
//  DesignTokens
//
//  Content canvas shared by the library surfaces and the media viewers.
//

import AppKit

/// Explicit RGB values for the content canvas.
///
/// Every content surface - library grid, list, album/tag overviews, duplicate
/// review, empty state, and the image/PDF/document viewer - sits on this one
/// matte while the toolbar and sidebar use ChromePalette. The two values are
/// deliberately close: the panel divider, not a large luminance step, carries
/// the edge. Increase Contrast still pushes the matte away from the chrome.
nonisolated enum ContentCanvasPalette: AdaptivePaletteProviding {
    static let paletteName = "ImageGalleryContentCanvas"

    static func rgb(
        isDark: Bool,
        increaseContrast: Bool
    ) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
        if isDark {
            return increaseContrast
                ? (0.090, 0.090, 0.086)
                : (0.133, 0.133, 0.129)
        }
        return increaseContrast
            ? (0.900, 0.900, 0.895)
            : (0.949, 0.945, 0.933)
    }
}
