//
//  ContentCanvasPalette.swift
//  DesignTokens
//
//  Content canvas shared by the library surfaces and the media viewers.
//

import AppKit

/// Explicit grayscale values for the content canvas.
///
/// Every content surface - library grid, list, album/tag overviews, duplicate
/// review, empty state, and the image/PDF/document viewer - sits on this one
/// matte while the window toolbar keeps the native window background. The
/// matte must therefore stay visibly below the chrome in both appearances:
/// dark chrome is 0.118 (windowBackgroundColor), light chrome is 1.0, so the
/// default mattes are 0.05 (dark) and 0.90 (light). Increase Contrast pushes
/// the matte farther away from the chrome.
nonisolated enum ContentCanvasPalette {
    static func gray(isDark: Bool, increaseContrast: Bool) -> CGFloat {
        if isDark {
            return increaseContrast ? 0.0 : 0.05
        }
        return increaseContrast ? 0.82 : 0.90
    }

    static func color(isDark: Bool, increaseContrast: Bool) -> NSColor {
        let value = gray(isDark: isDark, increaseContrast: increaseContrast)
        return NSColor(srgbRed: value, green: value, blue: value, alpha: 1)
    }

    static func color(for appearance: NSAppearance, increaseContrast: Bool) -> NSColor {
        let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return color(isDark: isDark, increaseContrast: increaseContrast)
    }

    /// Appearance-aware color shared by the SwiftUI token and AppKit views.
    /// A dynamic provider lets one instance follow light/dark switches and
    /// Increase Contrast changes.
    static var dynamicColor: NSColor {
        NSColor(name: "ImageGalleryContentCanvas") { appearance in
            color(
                for: appearance,
                increaseContrast: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
            )
        }
    }

    /// Resolved grayscale for the given appearance. Keeps the separation
    /// policy inspectable in tests instead of relying on the dynamic NSColor
    /// alone.
    static func currentGray(for appearance: NSAppearance) -> CGFloat? {
        color(for: appearance, increaseContrast: false)
            .usingColorSpace(.sRGB)?
            .redComponent
    }
}
