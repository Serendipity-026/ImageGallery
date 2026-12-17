import AppKit
import Testing
@testable import ImageGallery

/// The product palette pins chrome and content to explicit RGB values. The
/// two surfaces sit close together by design; a 1pt separator, not a large
/// luminance step, carries the panel edge.
struct ContentCanvasPaletteTests {
    @Test func darkCanvasUsesProductRGB() {
        let rgb = ContentCanvasPalette.rgb(isDark: true, increaseContrast: false)
        #expect(abs(rgb.red - 0.133) < 0.0001)
        #expect(abs(rgb.green - 0.133) < 0.0001)
        #expect(abs(rgb.blue - 0.129) < 0.0001)
    }

    @Test func lightCanvasUsesProductRGB() {
        let rgb = ContentCanvasPalette.rgb(isDark: false, increaseContrast: false)
        #expect(abs(rgb.red - 0.949) < 0.0001)
        #expect(abs(rgb.green - 0.945) < 0.0001)
        #expect(abs(rgb.blue - 0.933) < 0.0001)
    }

    @Test func darkChromeUsesProductRGB() {
        let rgb = ChromePalette.rgb(isDark: true, increaseContrast: false)
        #expect(abs(rgb.red - 0.182) < 0.0001)
        #expect(abs(rgb.green - 0.182) < 0.0001)
        #expect(abs(rgb.blue - 0.178) < 0.0001)
    }

    @Test func lightChromeUsesProductRGB() {
        let rgb = ChromePalette.rgb(isDark: false, increaseContrast: false)
        #expect(abs(rgb.red - 0.984) < 0.0001)
        #expect(abs(rgb.green - 0.984) < 0.0001)
        #expect(abs(rgb.blue - 0.981) < 0.0001)
    }

    @Test func increaseContrastPushesTheCanvasAwayFromChrome() {
        #expect(
            ContentCanvasPalette.rgb(isDark: true, increaseContrast: true).red
                < ContentCanvasPalette.rgb(isDark: true, increaseContrast: false).red
        )
        #expect(
            ContentCanvasPalette.rgb(isDark: false, increaseContrast: true).red
                < ContentCanvasPalette.rgb(isDark: false, increaseContrast: false).red
        )
        #expect(
            ChromePalette.rgb(isDark: true, increaseContrast: true).red
                > ChromePalette.rgb(isDark: true, increaseContrast: false).red
        )
        #expect(
            ChromePalette.rgb(isDark: false, increaseContrast: true).red
                > ChromePalette.rgb(isDark: false, increaseContrast: false).red
        )
    }

    @Test func dynamicCanvasColorFollowsTheAppearance() throws {
        let light = try #require(NSAppearance(named: .aqua))
        let dark = try #require(NSAppearance(named: .darkAqua))
        let lightRGB = try #require(ContentCanvasPalette.currentRGB(for: light))
        let darkRGB = try #require(ContentCanvasPalette.currentRGB(for: dark))
        let increased = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        let expectedLight = ContentCanvasPalette.rgb(isDark: false, increaseContrast: increased)
        let expectedDark = ContentCanvasPalette.rgb(isDark: true, increaseContrast: increased)
        #expect(abs(lightRGB.red - expectedLight.red) < 0.0001)
        #expect(abs(darkRGB.red - expectedDark.red) < 0.0001)
        #expect(lightRGB.red > darkRGB.red)
    }

    @Test func dynamicChromeColorFollowsTheAppearance() throws {
        let light = try #require(NSAppearance(named: .aqua))
        let dark = try #require(NSAppearance(named: .darkAqua))
        let lightRGB = try #require(ChromePalette.currentRGB(for: light))
        let darkRGB = try #require(ChromePalette.currentRGB(for: dark))
        let increased = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        let expectedLight = ChromePalette.rgb(isDark: false, increaseContrast: increased)
        let expectedDark = ChromePalette.rgb(isDark: true, increaseContrast: increased)
        #expect(abs(lightRGB.red - expectedLight.red) < 0.0001)
        #expect(abs(darkRGB.red - expectedDark.red) < 0.0001)
        #expect(lightRGB.red > darkRGB.red)
    }

    @Test(arguments: [false, true])
    func chromeStaysSlightlyBrighterThanCanvas(isDark: Bool) {
        func gap(increased: Bool) -> CGFloat {
            let chrome = ChromePalette.rgb(isDark: isDark, increaseContrast: increased)
            let canvas = ContentCanvasPalette.rgb(isDark: isDark, increaseContrast: increased)
            return 0.2126 * (chrome.red - canvas.red)
                + 0.7152 * (chrome.green - canvas.green)
                + 0.0722 * (chrome.blue - canvas.blue)
        }
        let normal = gap(increased: false)
        #expect((0.03...0.05).contains(normal))
        #expect(gap(increased: true) > normal)
    }
}
