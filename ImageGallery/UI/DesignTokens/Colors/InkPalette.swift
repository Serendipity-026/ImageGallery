//
//  InkPalette.swift
//  DesignTokens
//
//  Explicit foreground colors for text and icon glyphs. The product palette
//  intentionally stays warmer and less bright than the system label colors so
//  the chrome, canvas, and type read as one neutral family.
//

import AppKit
import SwiftUI

/// Exact RGB values for primary and secondary foreground content. The values
/// are resolved per appearance so custom chrome never inherits the system's
/// slightly blue-black label color. Increase Contrast pushes each role toward
/// its appearance's extreme without changing the hue.
nonisolated enum InkPalette {
    static func primaryRGB(
        isDark: Bool,
        increaseContrast: Bool
    ) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
        if isDark {
            return increaseContrast
                ? (1.000, 1.000, 1.000)
                : (0.940, 0.940, 0.932)
        }
        return increaseContrast
            ? (0.000, 0.000, 0.000)
            : (0.146, 0.146, 0.141)
    }

    static func secondaryRGB(
        isDark: Bool,
        increaseContrast: Bool
    ) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
        if isDark {
            return increaseContrast
                ? (0.840, 0.838, 0.826)
                : (0.698, 0.695, 0.683)
        }
        return increaseContrast
            ? (0.330, 0.327, 0.320)
            : (0.420, 0.416, 0.408)
    }

    static func color(isDark: Bool, increaseContrast: Bool, secondary: Bool) -> NSColor {
        let rgb = secondary
            ? secondaryRGB(isDark: isDark, increaseContrast: increaseContrast)
            : primaryRGB(isDark: isDark, increaseContrast: increaseContrast)
        return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
    }

    static func color(for appearance: NSAppearance, increaseContrast: Bool, secondary: Bool) -> NSColor {
        let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return color(isDark: isDark, increaseContrast: increaseContrast, secondary: secondary)
    }

    private static func dynamicColor(name: String, secondary: Bool) -> NSColor {
        NSColor(name: name) { appearance in
            color(
                for: appearance,
                increaseContrast: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast,
                secondary: secondary
            )
        }
    }

    /// Appearance-aware primary text/icon color.
    static var primaryNSColor: NSColor {
        dynamicColor(name: "ImageGalleryInkPrimary", secondary: false)
    }

    /// Appearance-aware secondary text/icon color.
    static var secondaryNSColor: NSColor {
        dynamicColor(name: "ImageGalleryInkSecondary", secondary: true)
    }

    /// Warm action ink keeps 4.5:1 on chrome and canvas, including
    /// high-contrast surfaces under the pressed overlay.
    static func linkRGB(isDark: Bool) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
        isDark
            ? (0.930, 0.710, 0.570)
            : (0.480, 0.290, 0.180)
    }

    /// Appearance-aware link/action color.
    static var linkNSColor: NSColor {
        NSColor(name: "ImageGalleryInkLink") { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let rgb = linkRGB(isDark: isDark)
            return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        }
    }

    /// Foreground for actions that replace library data. Never used for user color labels.
    static func replacementColor(isDark: Bool, increaseContrast: Bool) -> NSColor {
        if increaseContrast {
            return isDark
                ? NSColor(srgbRed: 1, green: 0.74, blue: 0.66, alpha: 1)
                : NSColor(srgbRed: 0.50, green: 0.17, blue: 0.13, alpha: 1)
        }
        return isDark
            ? NSColor(srgbRed: 0.937, green: 0.592, blue: 0.518, alpha: 1)
            : NSColor(srgbRed: 0.635, green: 0.251, blue: 0.196, alpha: 1)
    }

    static var replacementNSColor: NSColor {
        NSColor(name: "ImageGalleryReplacementInk") { appearance in
            replacementColor(
                isDark: appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua,
                increaseContrast: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
            )
        }
    }

    // Validation and replacement share ink, independently of user-defined color labels.
    static var errorInk: Color { Color(nsColor: replacementNSColor) }

    static var replacement: Color { Color(nsColor: replacementNSColor) }

    /// SwiftUI bridge for primary text and glyphs.
    static var primary: Color { Color(nsColor: primaryNSColor) }

    /// SwiftUI bridge for secondary text and glyphs.
    static var secondary: Color { Color(nsColor: secondaryNSColor) }

    /// SwiftUI bridge for link and inline action text.
    static var link: Color { Color(nsColor: linkNSColor) }

    /// Resolved red/green/blue components for tests and AppKit bridges.
    static func currentRGB(
        for appearance: NSAppearance,
        secondary: Bool
    ) -> (red: CGFloat, green: CGFloat, blue: CGFloat)? {
        var resolved: (red: CGFloat, green: CGFloat, blue: CGFloat)?
        appearance.performAsCurrentDrawingAppearance {
            let color = (secondary ? secondaryNSColor : primaryNSColor).usingColorSpace(.sRGB)
            guard let color else { return }
            resolved = (
                red: color.redComponent,
                green: color.greenComponent,
                blue: color.blueComponent
            )
        }
        return resolved
    }
}
