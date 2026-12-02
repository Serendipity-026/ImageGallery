import AppKit
import Testing
@testable import ImageGallery

/// The product palette pins text and glyph colors to explicit RGB values so
/// custom chrome, controls, and type share one neutral family. Increase
/// Contrast only pushes each role toward its appearance's extreme.
struct InkPaletteTests {
    @Test func darkPrimaryUsesProductRGB() {
        let rgb = InkPalette.primaryRGB(isDark: true, increaseContrast: false)
        #expect(abs(rgb.red - 0.940) < 0.0001)
        #expect(abs(rgb.green - 0.940) < 0.0001)
        #expect(abs(rgb.blue - 0.932) < 0.0001)
    }

    @Test func lightPrimaryUsesProductRGB() {
        let rgb = InkPalette.primaryRGB(isDark: false, increaseContrast: false)
        #expect(abs(rgb.red - 0.146) < 0.0001)
        #expect(abs(rgb.green - 0.146) < 0.0001)
        #expect(abs(rgb.blue - 0.141) < 0.0001)
    }

    @Test func darkSecondaryUsesProductRGB() {
        let rgb = InkPalette.secondaryRGB(isDark: true, increaseContrast: false)
        #expect(abs(rgb.red - 0.698) < 0.0001)
        #expect(abs(rgb.green - 0.695) < 0.0001)
        #expect(abs(rgb.blue - 0.683) < 0.0001)
    }

    @Test func lightSecondaryUsesProductRGB() {
        let rgb = InkPalette.secondaryRGB(isDark: false, increaseContrast: false)
        #expect(abs(rgb.red - 0.483) < 0.0001)
        #expect(abs(rgb.green - 0.479) < 0.0001)
        #expect(abs(rgb.blue - 0.469) < 0.0001)
    }

    @Test func increaseContrastMovesInkAwayFromTheBackground() {
        #expect(
            InkPalette.primaryRGB(isDark: true, increaseContrast: true).red
                > InkPalette.primaryRGB(isDark: true, increaseContrast: false).red
        )
        #expect(
            InkPalette.secondaryRGB(isDark: true, increaseContrast: true).red
                > InkPalette.secondaryRGB(isDark: true, increaseContrast: false).red
        )
        #expect(
            InkPalette.primaryRGB(isDark: false, increaseContrast: true).red
                < InkPalette.primaryRGB(isDark: false, increaseContrast: false).red
        )
        #expect(
            InkPalette.secondaryRGB(isDark: false, increaseContrast: true).red
                < InkPalette.secondaryRGB(isDark: false, increaseContrast: false).red
        )
    }

    @Test func dynamicInkFollowsTheAppearance() throws {
        let light = try #require(NSAppearance(named: .aqua))
        let dark = try #require(NSAppearance(named: .darkAqua))
        let lightPrimary = try #require(InkPalette.currentRGB(for: light, secondary: false))
        let darkPrimary = try #require(InkPalette.currentRGB(for: dark, secondary: false))
        let lightSecondary = try #require(InkPalette.currentRGB(for: light, secondary: true))
        let darkSecondary = try #require(InkPalette.currentRGB(for: dark, secondary: true))
        #expect(abs(lightPrimary.red - 0.146) < 0.0001)
        #expect(abs(darkPrimary.red - 0.940) < 0.0001)
        #expect(abs(lightSecondary.red - 0.483) < 0.0001)
        #expect(abs(darkSecondary.red - 0.698) < 0.0001)
        #expect(lightPrimary.red < darkPrimary.red)
    }
}
