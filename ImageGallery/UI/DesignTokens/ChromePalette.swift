//
//  ChromePalette.swift
//  DesignTokens
//
//  Window chrome shared by the toolbar and the sidebar surfaces.
//

import AppKit

/// Explicit RGB values for window chrome. The chrome and the content canvas
/// intentionally use two close, warm-neutral values from the product palette;
/// a 1pt separator, not a large luminance jump, defines the panel edge.
nonisolated enum ChromePalette {
    static func rgb(
        isDark: Bool,
        increaseContrast: Bool
    ) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
        if isDark {
            return increaseContrast
                ? (0.230, 0.230, 0.226)
                : (0.182, 0.182, 0.178)
        }
        return increaseContrast
            ? (1.000, 1.000, 0.997)
            : (0.984, 0.984, 0.981)
    }

    static func color(isDark: Bool, increaseContrast: Bool) -> NSColor {
        let rgb = rgb(isDark: isDark, increaseContrast: increaseContrast)
        return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
    }

    static func color(for appearance: NSAppearance, increaseContrast: Bool) -> NSColor {
        let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return color(isDark: isDark, increaseContrast: increaseContrast)
    }

    /// Appearance-aware color shared by SwiftUI chrome tokens and AppKit views.
    static var dynamicColor: NSColor {
        NSColor(name: "ImageGalleryWindowChrome") { appearance in
            color(
                for: appearance,
                increaseContrast: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
            )
        }
    }

    /// Resolved red/green/blue components for tests and AppKit bridges.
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
