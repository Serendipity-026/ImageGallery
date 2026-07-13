//
//  Tag.swift
//  ImageGallery
//
//  标签数据模型。标签可以附加到任意图片上，用于多维度分类。
//

import Foundation
import SwiftData
import SwiftUI
import os

@Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro 隐式 @MainActor
final class Tag {
    @Attribute(.unique) var id: UUID
    var name: String               // 标签名
    var colorHex: String           // 颜色（hex 格式，如 #FF6B6B）
    var createdAt: Date
    // sidebar 拖拽排序，越小越前；createdAt 作为兜底排序键。
    var order: Int = 0             // sidebar 显示顺序 (排序主键, createdAt 兜底)

    // 与 Photo 的反向关系：删除标签时，图片中的 tags 数组会自动移除该标签
    @Relationship(inverse: \Photo.tags)
    var photos: [Photo] = []

    init(name: String, colorHex: String = "#5B8FF9", order: Int = 0) {
        self.id = UUID()
        self.name = name
        self.colorHex = colorHex
        self.createdAt = Date()
        self.order = order
    }
}

// ─── Color 扩展：从 hex 字符串创建颜色 ───
extension Color {
    /// Process-wide parsed Color cache for tag hex strings.
    private static let hexCache = OSAllocatedUnfairLock<[String: Color]>(initialState: [:])

    init(hex: String) {
        // Canonical key: trim, remove "#", and lowercase so equivalent hex
        // strings share one cached Color.
        let canonical = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
            .lowercased()

        if let cached = Self.hexCache.withLock({ $0[canonical] }) {
            self = cached
            return
        }

        var rgb: UInt64 = 0
        // Invalid hex falls back to the default blue and logs a warning.
        let scanned = Scanner(string: canonical).scanHexInt64(&rgb)

        let r, g, b, a: Double
        if !scanned {
            Logger.color
                .warning("Color(hex:) 解析失败: \(canonical, privacy: .public)")
            r = 0.4; g = 0.4; b = 0.9; a = 1  // 兜底蓝色
        } else {
            switch canonical.count {
            case 6:
                r = Double((rgb & 0xFF0000) >> 16) / 255
                g = Double((rgb & 0x00FF00) >> 8) / 255
                b = Double(rgb & 0x0000FF) / 255
                a = 1
            case 8:
                // 8-character values use AARRGGBB order.
                a = Double((rgb & 0xFF000000) >> 24) / 255
                r = Double((rgb & 0x00FF0000) >> 16) / 255
                g = Double((rgb & 0x0000FF00) >> 8) / 255
                b = Double(rgb & 0x000000FF) / 255
            default:
                // scanned=true 但长度非 6/8 (如 "12345" hex 合法但 5 字符): 也走兜底
                Logger.color
                    .warning("Color(hex:) 长度异常: \(canonical.count) 字符")
                r = 0.4; g = 0.4; b = 0.9; a = 1
            }
        }
        // Explicit sRGB keeps Color/NSColor bridging stable in tests and UI.
        let parsed = Color(.sRGB, red: r, green: g, blue: b, opacity: a)
        Self.hexCache.withLock { $0[canonical] = parsed }
        self = parsed
    }
}

// 预设的标签颜色（用户新建标签时随机选一个）
enum TagColors {
    static let presets = [
        "#5B8FF9", "#5AD8A6", "#5D7092", "#F6BD16",
        "#E86452", "#6DC8EC", "#945FB9", "#FF9D4D",
        "#269A99", "#FF99C3"
    ]
}
