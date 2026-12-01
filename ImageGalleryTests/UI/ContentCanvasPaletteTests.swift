import AppKit
import Testing
@testable import ImageGallery

/// The content canvas must stay visibly separate from the window chrome in
/// both appearances, because it now backs the library surfaces as well as the
/// media viewers. Chrome resolves to windowBackgroundColor (0.118 dark, 1.0
/// light on macOS 27); these tests pin the separation instead of the system
/// colors that used to provide it through underPageBackgroundColor.
struct ContentCanvasPaletteTests {
    @Test func darkCanvasStaysClearlyBelowTheDarkChrome() {
        let chrome: CGFloat = 0.118
        let canvas = ContentCanvasPalette.gray(isDark: true, increaseContrast: false)
        #expect(chrome - canvas >= 0.06)
    }

    @Test func lightCanvasStaysClearlyBelowTheLightChrome() {
        let chrome: CGFloat = 1.0
        let canvas = ContentCanvasPalette.gray(isDark: false, increaseContrast: false)
        #expect(chrome - canvas >= 0.08)
    }

    @Test func increaseContrastPushesTheCanvasFartherFromChrome() {
        #expect(
            ContentCanvasPalette.gray(isDark: true, increaseContrast: true)
                < ContentCanvasPalette.gray(isDark: true, increaseContrast: false)
        )
        #expect(
            ContentCanvasPalette.gray(isDark: false, increaseContrast: true)
                < ContentCanvasPalette.gray(isDark: false, increaseContrast: false)
        )
    }

    @Test func appearanceMatchesTheExplicitGrayscale() throws {
        let light = try #require(NSAppearance(named: .aqua))
        let dark = try #require(NSAppearance(named: .darkAqua))
        let lightGray = try #require(ContentCanvasPalette.currentGray(for: light))
        let darkGray = try #require(ContentCanvasPalette.currentGray(for: dark))
        #expect(abs(lightGray - ContentCanvasPalette.gray(isDark: false, increaseContrast: false)) < 0.0001)
        #expect(abs(darkGray - ContentCanvasPalette.gray(isDark: true, increaseContrast: false)) < 0.0001)
    }

    @Test func sharedDynamicColorFollowsTheAppearance() throws {
        let light = try #require(NSAppearance(named: .aqua))
        let dark = try #require(NSAppearance(named: .darkAqua))
        let lightGray = try #require(resolveGray(ContentCanvasPalette.dynamicColor, in: light))
        let darkGray = try #require(resolveGray(ContentCanvasPalette.dynamicColor, in: dark))
        #expect(darkGray < lightGray)
        #expect(darkGray <= 0.06)
        #expect(lightGray >= 0.88)
        #expect(lightGray - darkGray >= 0.8)
    }

    /// Resolve against the real chrome color so a future macOS change to
    /// windowBackgroundColor cannot silently collapse the hierarchy.
    @Test func canvasSeparatesFromTheResolvedWindowChrome() throws {
        let light = try #require(NSAppearance(named: .aqua))
        let dark = try #require(NSAppearance(named: .darkAqua))
        let lightChrome = try #require(resolveGray(.windowBackgroundColor, in: light))
        let darkChrome = try #require(resolveGray(.windowBackgroundColor, in: dark))
        let lightCanvas = try #require(resolveGray(ContentCanvasPalette.dynamicColor, in: light))
        let darkCanvas = try #require(resolveGray(ContentCanvasPalette.dynamicColor, in: dark))
        #expect(lightChrome - lightCanvas >= 0.08)
        #expect(darkChrome - darkCanvas >= 0.06)
    }
}

private func resolveGray(_ color: NSColor, in appearance: NSAppearance) -> CGFloat? {
    var resolved: CGFloat?
    appearance.performAsCurrentDrawingAppearance {
        resolved = color.usingColorSpace(.sRGB)?.redComponent
    }
    return resolved
}
