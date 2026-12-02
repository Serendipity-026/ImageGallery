import AppKit
import SwiftUI

/// The warm brand accent shared by the main window sidebar and the
/// settings window sidebar.
enum SidebarAccent {
    /// Product accent for the light appearance.
    static let lightNSColor = NSColor(srgbRed: 0.717, green: 0.453, blue: 0.320, alpha: 1)
    /// Product accent for the dark appearance. It is intentionally lighter so
    /// the warm brand color keeps the same perceived weight on dark chrome.
    static let darkNSColor = NSColor(srgbRed: 0.784, green: 0.532, blue: 0.394, alpha: 1)

    /// Appearance-aware brand accent shared by both sidebars and settings
    /// controls. Selected labels are near-black because the accent is light
    /// enough that white text would miss 4.5:1.
    static let dynamicNSColor = NSColor(name: "ImageGallerySidebarAccent") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? darkNSColor
            : lightNSColor
    }

    static let color = Color(nsColor: dynamicNSColor)
    static let selection = color

    /// Compatibility alias used by older tests and AppKit bridges.
    static let warmNSColor = lightNSColor
}

/// Palette and metrics for the custom sidebar rows. Both sidebar surfaces
/// paint the same warm selection so navigation looks identical even though
/// the settings window is a separate scene.
enum SidebarStyle {
    static let cornerRadius = Radius.sm
    static let horizontalInset = Spacing.sm
    static let iconWidth: CGFloat = 18
    static let inactiveSelectionOpacity: CGFloat = 0.62

    static let hoverFill = InkPalette.primary.opacity(0.06)
    static let pressedFill = InkPalette.primary.opacity(0.10)

    /// Near-black reads as ink on the warm accent in both appearances. White
    /// labels on the lighter dark-mode accent would only reach about 2.9:1.
    static let selectedForegroundNSColor = NSColor(
        srgbRed: 0.082,
        green: 0.078,
        blue: 0.074,
        alpha: 1
    )
    static let selectedForeground = Color(nsColor: selectedForegroundNSColor)
    static let selectedTitle = selectedForeground
    static let selectedIcon = selectedForeground
    static let selectedCount = selectedForeground.opacity(0.92)
    static let selectedSubtitle = selectedForeground.opacity(0.92)

    static func selectionFill(isInactive: Bool) -> Color {
        isInactive
            ? SidebarAccent.selection.opacity(inactiveSelectionOpacity)
            : SidebarAccent.selection
    }

    static func rowFill(
        isSelected: Bool,
        isHovered: Bool,
        isPressed: Bool,
        isInactive: Bool
    ) -> Color? {
        if isSelected { return selectionFill(isInactive: isInactive) }
        if isPressed { return pressedFill }
        if isHovered { return hoverFill }
        return nil
    }

    static func titleColor(isSelected: Bool, isInactive: Bool) -> Color {
        guard isSelected else { return InkPalette.primary }
        // Active selection uses the light accent and ink labels. When the
        // window is inactive the warm pill composites toward the chrome, so
        // the product primary ink stays readable in both appearances.
        return isInactive ? InkPalette.primary : selectedTitle
    }

    static func iconColor(isSelected: Bool, isInactive: Bool) -> Color {
        guard isSelected else { return InkPalette.secondary }
        return isInactive ? InkPalette.primary.opacity(0.85) : selectedIcon
    }

    static func countColor(isSelected: Bool, isInactive: Bool) -> Color {
        guard isSelected else { return InkPalette.secondary }
        return isInactive ? InkPalette.primary.opacity(0.92) : selectedCount
    }

    static func subtitleColor(isSelected: Bool, isInactive: Bool) -> Color {
        guard isSelected else { return InkPalette.secondary }
        return isInactive ? InkPalette.primary.opacity(0.92) : selectedSubtitle
    }

    /// Increase Contrast adds a hairline around the warm selection so it
    /// remains distinguishable even for users who asked for stronger edges.
    static func rowBorder(
        isSelected: Bool,
        isInactive: Bool,
        colorSchemeContrast: ColorSchemeContrast
    ) -> Color? {
        guard isSelected, colorSchemeContrast == .increased else { return nil }
        return isInactive
            ? InkPalette.primary.opacity(0.35)
            : selectedForeground.opacity(0.45)
    }
}

