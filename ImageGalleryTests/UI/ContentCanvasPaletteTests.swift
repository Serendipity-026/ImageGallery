import AppKit
import Testing
@testable import ImageGallery

/// The product palette pins chrome and content to explicit RGB values. The
/// two surfaces sit close together by design; a 1pt separator, not a large
/// luminance step, carries the panel edge.
struct ContentCanvasPaletteTests {
    @Test func darkCanvasUsesProductRGB() {
        let rgb = ContentCanvasPalette.rgb(isDark: true, increaseContrast: false)
        #expect(abs(rgb.red - 0.141) < 0.0001)
        #expect(abs(rgb.green - 0.141) < 0.0001)
        #expect(abs(rgb.blue - 0.136) < 0.0001)
    }

    @Test func lightCanvasUsesProductRGB() {
        let rgb = ContentCanvasPalette.rgb(isDark: false, increaseContrast: false)
        #expect(abs(rgb.red - 0.959) < 0.0001)
        #expect(abs(rgb.green - 0.959) < 0.0001)
        #expect(abs(rgb.blue - 0.954) < 0.0001)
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
        #expect(abs(lightRGB.red - 0.959) < 0.0001)
        #expect(abs(darkRGB.red - 0.141) < 0.0001)
        #expect(lightRGB.red > darkRGB.red)
    }

    @Test func dynamicChromeColorFollowsTheAppearance() throws {
        let light = try #require(NSAppearance(named: .aqua))
        let dark = try #require(NSAppearance(named: .darkAqua))
        let lightRGB = try #require(ChromePalette.currentRGB(for: light))
        let darkRGB = try #require(ChromePalette.currentRGB(for: dark))
        #expect(abs(lightRGB.red - 0.984) < 0.0001)
        #expect(abs(darkRGB.red - 0.182) < 0.0001)
        #expect(lightRGB.red > darkRGB.red)
    }

    @Test func chromeAndCanvasStayCloseEnoughForASeparatorToCarryTheEdge() {
        let darkChrome = ChromePalette.rgb(isDark: true, increaseContrast: false)
        let darkCanvas = ContentCanvasPalette.rgb(isDark: true, increaseContrast: false)
        let lightChrome = ChromePalette.rgb(isDark: false, increaseContrast: false)
        let lightCanvas = ContentCanvasPalette.rgb(isDark: false, increaseContrast: false)
        #expect(abs(darkChrome.red - darkCanvas.red) <= 0.05)
        #expect(abs(lightChrome.red - lightCanvas.red) <= 0.05)
    }
}
