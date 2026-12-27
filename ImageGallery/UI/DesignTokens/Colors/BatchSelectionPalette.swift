import AppKit

/// The canvas carries most of the selection. Reserve the accent for the
/// leading edge, keeping filenames and metadata on the normal ink scale.
struct BatchSelectionPalette {
    let fill: NSColor
    let mark: NSColor

    init(dark: Bool, active: Bool, accent: NSColor) {
        let canvas = ContentCanvasPalette.color(isDark: dark, increaseContrast: false)
        let ink = InkPalette.color(isDark: dark, increaseContrast: false, secondary: false)
        let neutral = canvas.blended(withFraction: dark ? 0.11 : 0.09, of: ink) ?? canvas
        guard active, let rgb = accent.usingColorSpace(.sRGB) else {
            fill = neutral
            mark = ink.blended(withFraction: 0.32, of: canvas) ?? ink
            return
        }
        fill = neutral.blended(withFraction: 0.065, of: rgb) ?? neutral
        // Bring bright accents toward ink on light backgrounds and dark
        // accents toward ink on dark backgrounds, including graphite.
        let brightness = 0.2126 * rgb.redComponent + 0.7152 * rgb.greenComponent + 0.0722 * rgb.blueComponent
        let weak = dark ? brightness < 0.55 : brightness > 0.50
        mark = rgb.blended(withFraction: weak ? 0.68 : 0.34, of: ink) ?? ink
    }
}
