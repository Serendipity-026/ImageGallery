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
nonisolated enum ContentCanvasPalette {
    static func rgb(
        isDark: Bool,
        increaseContrast: Bool
    ) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
        if isDark {
            return increaseContrast
                ? (0.090, 0.090, 0.086)
                : (0.141, 0.141, 0.136)
        }
        return increaseContrast
            ? (0.900, 0.900, 0.895)
            : (0.959, 0.959, 0.954)
    }

    static func color(isDark: Bool, increaseContrast: Bool) -> NSColor {
        let rgb = rgb(isDark: isDark, increaseContrast: increaseContrast)
        return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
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

    /// Resolved red/green/blue components for the given appearance. Keeps the
    /// palette inspectable in tests instead of relying on the dynamic NSColor
    /// alone.
    static func currentRGB(
        for appearance: NSAppearance
    ) -> (red: CGFloat, green: CGFloat, blue: CGFloat)? {
        var resolved: (red: CGFloat, green: CGFloat, blue: CGFloat)?
        appearance.performAsCurrentDrawingAppearance {
            guard let color = dynamicColor.usingColorSpace(.sRGB) else { return }
            resolved = (
                red: color.redComponent,
                green: color.greenComponent,
                blue: color.blueComponent
            )
        }
        return resolved
    }
}
