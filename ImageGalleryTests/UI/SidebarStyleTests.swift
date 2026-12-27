import AppKit
import SwiftUI
import Testing
@testable import ImageGallery

struct SidebarStyleTests {
    private let darkChrome = NSColor(srgbRed: 0.182, green: 0.182, blue: 0.178, alpha: 1)
    private let lightChrome = NSColor(srgbRed: 0.984, green: 0.984, blue: 0.981, alpha: 1)
    private let darkAccent = NSColor(srgbRed: 0.784, green: 0.532, blue: 0.394, alpha: 1)
    private let lightAccent = NSColor(srgbRed: 0.717, green: 0.453, blue: 0.320, alpha: 1)
    private let ink = NSColor(srgbRed: 0.082, green: 0.078, blue: 0.074, alpha: 1)

    @Test func batchSelectionKeepsTextAndRangeMarkerLegible() {
        for dark in [false, true] {
            let primary = InkPalette.color(isDark: dark, increaseContrast: false, secondary: false)
            for active in [false, true] {
                for accent in [lightAccent, darkAccent, .black, .white, .systemYellow, .systemBlue, .systemGray] {
                    let colors = BatchSelectionPalette(dark: dark, active: active, accent: accent)
                    #expect(contrastRatio(primary, over: colors.fill) >= 4.5)
                    let ratio = contrastRatio(colors.mark, over: colors.fill)
                    #expect(ratio >= 3, "dark=\(dark), active=\(active), accent=\(accent)")
                }
            }
        }
    }

    @Test func textRolesRemainReadableOnChromeAndCanvas() {
        for dark in [false, true] {
            for contrast in [false, true] {
                let surfaces = [
                    ChromePalette.color(isDark: dark, increaseContrast: contrast),
                    ContentCanvasPalette.color(isDark: dark, increaseContrast: contrast)
                ]
                let rgb = InkPalette.linkRGB(isDark: dark)
                let link = NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
                let commitText: NSColor = dark ? .black : .white
                #expect(contrastRatio(commitText, over: link) >= 4.5)
                let primary = InkPalette.color(isDark: dark, increaseContrast: contrast, secondary: false)
                let accent = dark ? SidebarAccent.darkNSColor : SidebarAccent.lightNSColor
                let risk = InkPalette.replacementColor(isDark: dark, increaseContrast: contrast)
                let overlays = [
                    primary.withAlphaComponent(Surface.hoverOpacity),
                    primary.withAlphaComponent(Surface.pressedOpacity),
                    accent.withAlphaComponent(Surface.selectionOpacity(isDark: dark)),
                    accent.withAlphaComponent(Surface.choiceOpacity(isDark: dark))
                ]
                for background in surfaces {
                    #expect(contrastRatio(link, over: background) >= 4.5)
                    for overlay in overlays {
                        let state = composited(overlay, over: background)
                        #expect(contrastRatio(link, over: state) >= 4.5)
                        #expect(contrastRatio(risk, over: state) >= 4.5)
                        #expect(contrastRatio(primary, over: state) >= 4.5)
                    }
                    #expect(contrastRatio(risk, over: background) >= 4.5)
                    for secondary in [false, true] {
                        let ink = InkPalette.color(isDark: dark, increaseContrast: contrast, secondary: secondary)
                        #expect(contrastRatio(ink, over: background) >= 4.5)
                    }
                }
            }
        }
    }

    @Test(arguments: [false, true])
    func feedbackTextStaysLegibleOverLightAndDarkArtwork(dark: Bool) {
        let chrome = ChromePalette.color(isDark: dark, increaseContrast: false)
        let risk = InkPalette.replacementColor(isDark: dark, increaseContrast: false)
        let secondary = InkPalette.color(isDark: dark, increaseContrast: false, secondary: true)
        let backing = chrome.withAlphaComponent(FeedbackSurfaceTone.neutralBackingOpacity)
        for artwork in [NSColor.white, NSColor.black] {
            #expect(contrastRatio(secondary, over: composited(backing, over: artwork)) >= 4.5)
        }
        let critical = composited(risk.withAlphaComponent(FeedbackSurfaceTone.criticalTintOpacity), over: chrome)
        #expect(contrastRatio(secondary, over: critical) >= 4.5)
        #expect(contrastRatio(risk, over: critical) >= 4.5)
    }

    @Test func productAccentUsesTheExactBrandRGB() {
        let light = SidebarAccent.lightNSColor.usingColorSpace(.sRGB)
        let dark = SidebarAccent.darkNSColor.usingColorSpace(.sRGB)
        #expect(abs((light?.redComponent ?? 0) - 0.717) < 0.0001)
        #expect(abs((dark?.redComponent ?? 0) - 0.784) < 0.0001)
    }

    @Test func activeLightSelectionKeepsInkAboveFourPointFiveToOne() {
        #expect(contrastRatio(ink, over: lightAccent) >= 4.5)
    }

    @Test func activeDarkSelectionKeepsInkAboveFourPointFiveToOne() {
        #expect(contrastRatio(ink, over: darkAccent) >= 4.5)
    }

    @Test func activeCountKeepsItsContrastOnBothAccents() {
        #expect(contrastRatio(selectedCount, over: lightAccent) >= 4.5)
        #expect(contrastRatio(selectedCount, over: darkAccent) >= 4.5)
    }

    @Test func settingsControlAccentKeepsWhiteLabelsAboveFourPointFiveToOne() {
        // Primary buttons and count badges keep the native white label;
        // their fill is deeper than the sidebar accent so it clears AA in
        // both appearances.
        #expect(contrastRatio(.white, over: Surface.controlAccentNSColor) >= 4.5)
    }

    @Test func countBadgeColorsKeepSmallTextLegibleInBothAppearances() throws {
        for name in [NSAppearance.Name.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua] {
            let appearance = try #require(NSAppearance(named: name))
            appearance.performAsCurrentDrawingAppearance {
                #expect(contrastRatio(Surface.countBadgeForegroundNSColor, over: Surface.countBadgeBackgroundNSColor) >= 4.5)
            }
        }
    }

    @Test func activeControlInkStaysLegibleOnChromeAndCards() throws {
        for (name, chrome) in [(NSAppearance.Name.aqua, lightChrome), (.darkAqua, darkChrome)] {
            let appearance = try #require(NSAppearance(named: name))
            appearance.performAsCurrentDrawingAppearance {
                let ink = InkPalette.linkNSColor
                #expect(contrastRatio(ink, over: chrome) >= 4.5)
                #expect(contrastRatio(ink, over: NSColor.controlBackgroundColor) >= 4.5)
            }
        }
    }

    @Test func compactSelectionSeparatesLabelAndOutlineFromTintedFill() throws {
        for dark in [false, true] {
            let appearance = try #require(NSAppearance(named: dark ? .darkAqua : .aqua))
            let tint = (dark ? darkAccent : lightAccent).withAlphaComponent(CGFloat(Surface.choiceOpacity(isDark: dark)))
            appearance.performAsCurrentDrawingAppearance {
                for contrast in [false, true] {
                    let primary = InkPalette.color(isDark: dark, increaseContrast: contrast, secondary: false)
                    for background in [
                        ChromePalette.color(isDark: dark, increaseContrast: contrast),
                        ContentCanvasPalette.color(isDark: dark, increaseContrast: contrast)
                    ] {
                        let fill = composited(tint, over: background)
                        #expect(contrastRatio(primary, over: fill) >= 4.5)
                        #expect(contrastRatio(InkPalette.linkNSColor, over: fill) >= 3)
                    }
                }
            }
        }
    }

    @Test(arguments: [false, true])
    func inactiveSelectionUsesActualTitleAndDetailInk(dark: Bool) {
        let accent = dark ? SidebarAccent.darkNSColor : SidebarAccent.lightNSColor
        for increased in [false, true] {
            let chrome = ChromePalette.color(isDark: dark, increaseContrast: increased)
            let primary = InkPalette.color(isDark: dark, increaseContrast: increased, secondary: false)
            let background = composited(inactiveFill(accent), over: chrome)
            #expect(contrastRatio(primary, over: background) >= 4.5)
            let detail = primary.withAlphaComponent(SidebarStyle.detailOpacity)
            #expect(contrastRatio(detail, over: background) >= 4.5)
            // The keyboard marker sits outside the selection, on the chrome.
            #expect(contrastRatio(primary, over: chrome) >= 3)
            #expect(contrastRatio(SidebarStyle.selectedForegroundNSColor, over: accent) >= 4.5)
        }
    }

    @Test func inactiveSelectionIsSofterThanTheActiveOne() {
        #expect(SidebarStyle.inactiveSelectionOpacity < 1)
    }

    @Test func increaseContrastAddsABorderAroundTheSelection() {
        let border = SidebarStyle.rowBorder(
            isSelected: true,
            isInactive: false,
            colorSchemeContrast: .increased
        )
        #expect(border != nil)
    }

    // MARK: - Color probes

    private var selectedCount: NSColor {
        ink.withAlphaComponent(SidebarStyle.detailOpacity)
    }

    private func inactiveFill(_ accent: NSColor) -> NSColor {
        accent.withAlphaComponent(SidebarStyle.inactiveSelectionOpacity)
    }

    private func composited(_ color: NSColor, over background: NSColor) -> NSColor {
        guard
            let foreground = color.usingColorSpace(.sRGB),
            let backdrop = background.usingColorSpace(.sRGB)
        else { return color }
        let alpha = foreground.alphaComponent
        return NSColor(
            srgbRed: foreground.redComponent * alpha + backdrop.redComponent * (1 - alpha),
            green: foreground.greenComponent * alpha + backdrop.greenComponent * (1 - alpha),
            blue: foreground.blueComponent * alpha + backdrop.blueComponent * (1 - alpha),
            alpha: 1
        )
    }

    private func contrastRatio(_ foreground: NSColor, over background: NSColor) -> CGFloat {
        let foregroundLuminance = relativeLuminance(composited(foreground, over: background))
        let backgroundLuminance = relativeLuminance(background)
        let lighter = max(foregroundLuminance, backgroundLuminance)
        let darker = min(foregroundLuminance, backgroundLuminance)
        return (lighter + 0.05) / (darker + 0.05)
    }

    private func relativeLuminance(_ color: NSColor) -> CGFloat {
        guard let resolved = color.usingColorSpace(.sRGB) else { return 0 }
        func linear(_ value: CGFloat) -> CGFloat {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(resolved.redComponent)
            + 0.7152 * linear(resolved.greenComponent)
            + 0.0722 * linear(resolved.blueComponent)
    }
}
