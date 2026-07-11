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

@Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro 隐式 @MainActor (V6.197.3 plan)
final class Tag {
    @Attribute(.unique) var id: UUID
    var name: String               // 标签名
    var colorHex: String           // 颜色（hex 格式，如 #FF6B6B）
    var createdAt: Date
    // V6.95.10 (V-4 P2 T12): sidebar 拖拽排序 — 越小越前
    //   跟 SmartFolder.order 命名一致, lightweight migration (Int 有 default 0)
    //   首次启动时 SidebarView 检测全 order==0 触发一次性回填 (按 createdAt 顺序赋值)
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
    /// V6.193.1 (audit polish): Color(hex:) 加 OSAllocatedUnfairLock cache
    ///   - 范式: 跟 V6.58 ThumbnailCache.statsLock 一致
    ///   - 之前: 每次 init 都 Scanner + hex parse + Color(red:green:blue:opacity:) 创建
    ///   - 现在: 进程级 cache, 1 次 parse 永久复用
    ///   - hot path: sidebar tag row rendering (100+ tag rows can trigger this)
    ///   - 0 API 变化, 0 caller 改动 (3 caller 自动享 cache)
    ///   - Color 是 Sendable (macOS 14+, 跟 project deployment target 15.5 一致)
    private static let hexCache = OSAllocatedUnfairLock<[String: Color]>(initialState: [:])

    init(hex: String) {
        // V6.193.1: canonical key — 去掉 # 跟空白, 跟之前 parse 路径一致
        //   "  #FF6B6B " → "FF6B6B" (trim + replaceOccurrences), 跟后面 parse 用的 trimmed 一致
        //   注意: 必须 trim + replaceOccurrences 一次, 避免重复处理
        // V6.458.5 (P2 fix, 2026-07-06): canonical 加 .lowercased()
        //   之前: "FF6B6B" 和 "ff6b6b" 走不同 cache key, 但 Scanner.scanHexInt64 大小写不敏感
        //         → 解析成同 Color 但 cache 2 份, 浪费内存 (5-10 byte/entry, 100 tag = ~1KB)
        //   修法: 统一 lowercase 作为 canonical key
        //   行为: "FF6B6B" / "ff6b6b" / "Ff6B6B" 现在都命中同一 cache entry
        let canonical = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
            .lowercased()

        // V6.193.1: cache hit 检查 — 之前 per-call 重新 Scanner + 算 rgb + Color init
        //   现在 lock.withLock 查 dictionary, hit 直接返回 cached Color
        if let cached = Self.hexCache.withLock({ $0[canonical] }) {
            self = cached
            return
        }

        var rgb: UInt64 = 0
        // V6.10: check Scanner 返回值——畸形 hex (空 / 非 hex 字符 / 长度不对) rgb 留 0,
        //   之前无 check 落到 case 6/8 时按 0 解析成纯黑, 长度错时落兜底蓝, 静默
        let scanned = Scanner(string: canonical).scanHexInt64(&rgb)

        let r, g, b, a: Double
        if !scanned {
            // V6.10: 解析失败显式 fallback + os.Logger 警告 (之前静默)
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
                // V6.166.17 (P0 fix): hex length-8 解析顺序 AARRGGBB (alpha first)
                //   之前 (bug): 按 RRGGBBAA 解析 (CSS 顺序)
                //   测 TagTests.hexLength8ParsesAlpha 期望 "80FF6B6B" → alpha=0x80, RGB=FF6B6B
                //     (Android / Photos tag 颜色 范式: alpha 在前)
                //   修法: 第 1 个 byte = A, 后 3 个 byte = RGB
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
        // V6.166.20 (P0 fix, 2026-07-06): 显式 .sRGB color space — 修 TagTests.hexLength8ParsesAlpha
        //   之前: Color(red:, green:, blue:, opacity:) 默认 sRGB 但 NSColor bridge 在某些环境用 P3 读回,
        //         rgba.a 实测 0x6B/255 而不是 0x80/255 (颜色分量跟 alpha 在 NSColor 里互换)
        //   修法: Color(.sRGB, red:, green:, blue:, opacity:) 显式 sRGB — NSColor bridge 0 转换损耗
        let parsed = Color(.sRGB, red: r, green: g, blue: b, opacity: a)
        // V6.193.1: 写 cache — 进程级, 永久复用. 即使 fallback 颜色 (蓝) 也 cache, 同样字符串后续免解析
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
