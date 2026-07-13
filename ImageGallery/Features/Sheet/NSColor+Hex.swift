//
//  NSColor+Hex.swift
//  ImageGallery
//
//  NSColor hex serialization helpers for markup paths.
//

import AppKit

extension NSColor {
    // access-scan: ignore string_format_per_call NSColor hex 转换, 跟 markup 颜色序列化 (MarkupCanvasView.currentColor) 配对, 不是高频 view body hot path (IO 才是瓶颈)
    var hexString: String {
        guard let rgbColor = usingColorSpace(.deviceRGB) else { return "#000000" }
        let r = Int(rgbColor.redComponent * 255)
        let g = Int(rgbColor.greenComponent * 255)
        let b = Int(rgbColor.blueComponent * 255)
        // access-scan: ignore string_format_per_call 同 L18 reason
        return String(format: "#%02X%02X%02X", r, g, b)
    }
    static func fromHex(_ hex: String) -> NSColor? {
        var hexClean = hex.trimmingCharacters(in: .whitespaces)
        if hexClean.hasPrefix("#") { hexClean.removeFirst() }
        guard hexClean.count == 6, let val = UInt32(hexClean, radix: 16) else { return nil }
        let r = CGFloat((val >> 16) & 0xFF) / 255.0
        let g = CGFloat((val >> 8) & 0xFF) / 255.0
        let b = CGFloat(val & 0xFF) / 255.0
        return NSColor(red: r, green: g, blue: b, alpha: 1)
    }
}
