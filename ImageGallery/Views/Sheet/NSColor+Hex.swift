//
//  NSColor+Hex.swift
//  ImageGallery
//
//  V6.134.1: 抽 extension NSColor (hexString + fromHex, V6.94.1 markup 颜色序列化) 到独立 file
//    跟 V6.119-133 范式平行 — extension 抽 file 范式 (跟 V6.130.1 / V6.132.1 同 pattern)
//    0 业务改动, 1 extension (2 computed/method) 抽走
//
//  关联字段:
//    - MarkupCanvasView.currentColor (主 file NSView) — V6.94.1 通过 hexString 序列化保存
//    - MarkupService (Services/MarkupService.swift) — 跟 compose 流程可能也用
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
