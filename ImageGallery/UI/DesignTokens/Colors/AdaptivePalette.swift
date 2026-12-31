//
//  AdaptivePalette.swift
//  DesignTokens
//
//  Shared AppKit / SwiftUI colour resolution for the warm-neutral palettes.
//

import AppKit

/// A palette is defined only by its name and its four resolved RGB values;
/// brightness, dynamic-provider and appearance handling live here once.
nonisolated protocol AdaptivePaletteProviding {
    /// Stable NSColor name used for the dynamic provider.
    static var paletteName: String { get }
    /// Explicit RGB values for dark/light and Increase Contrast variants.
    static func rgb(
        isDark: Bool,
        increaseContrast: Bool
    ) -> (red: CGFloat, green: CGFloat, blue: CGFloat)
}

extension AdaptivePaletteProviding {
    static func color(isDark: Bool, increaseContrast: Bool) -> NSColor {
        let rgb = rgb(isDark: isDark, increaseContrast: increaseContrast)
        return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
    }

    static func color(for appearance: NSAppearance, increaseContrast: Bool) -> NSColor {
        let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return color(isDark: isDark, increaseContrast: increaseContrast)
    }

    /// Appearance-aware color shared by SwiftUI tokens and AppKit views.
    /// A dynamic provider lets one instance follow light/dark switches and
    /// Increase Contrast changes.
    static var dynamicColor: NSColor {
        NSColor(name: paletteName) { appearance in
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
