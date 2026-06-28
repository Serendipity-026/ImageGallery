//
//  TagTests.swift
//  ImageGalleryTests
//
//  V6.95.1 (audit C10.1 follow-up): Tag + Color(hex:) 单元测试
//
//  上下文: 之前审计 V2 提到 "Tag / GridViewModel+BatchOps/Rename/Operations 补 test"
//  本文件覆盖最关键的 Color(hex:) 解析逻辑 — 6 个分支:
//   1. 空字符串
//   2. 长度 6 (RGB)
//   3. 长度 8 (RGBA)
//   4. 带 # 前缀
//   5. 长度异常 (5/7/9/...)
//   6. 非法字符 (如 "ZZZZZZ")
//
//  Tag 模型本身的关系 (Photo.tags) 需要 ModelContext, 不在本 unit test 范围
//  (集成测试在 ImageGalleryUITests)
//
//  设计:
//  - 纯函数 + SwiftUI Color (RGBA 字段验证)
//  - 跟 Tag.swift 内 Color(hex:) 行为对齐
//  - 0 SwiftData 依赖
//

import Testing
import Foundation
import SwiftUI
import AppKit  // NSColor
@testable import ImageGallery

struct TagTests {

    // MARK: - Color(hex:) length-6 (RGB)

    @Test func hexLength6ParsesCorrectly() {
        // #FF6B6B → (1.0, 0.42, 0.42, 1.0)
        let c = Color(hex: "FF6B6B")
        let rgba = c.rgba
        #expect(abs(rgba.r - 1.0) < 0.01)
        #expect(abs(rgba.g - 0x6B / 255.0) < 0.01)
        #expect(abs(rgba.b - 0x6B / 255.0) < 0.01)
        #expect(abs(rgba.a - 1.0) < 0.01)
    }

    @Test func hexLength6Zeros() {
        // 000000 → 黑
        let c = Color(hex: "000000")
        let rgba = c.rgba
        #expect(rgba.r == 0)
        #expect(rgba.g == 0)
        #expect(rgba.b == 0)
        #expect(rgba.a == 1.0)
    }

    @Test func hexLength6MaxValues() {
        // FFFFFF → 白
        let c = Color(hex: "FFFFFF")
        let rgba = c.rgba
        #expect(rgba.r == 1.0)
        #expect(rgba.g == 1.0)
        #expect(rgba.b == 1.0)
        #expect(rgba.a == 1.0)
    }

    // MARK: - Color(hex:) length-8 (RGBA)

    @Test func hexLength8ParsesAlpha() {
        // 80FF6B6B → alpha=0x80/0xFF ≈ 0.502, RGB = FF6B6B
        let c = Color(hex: "80FF6B6B")
        let rgba = c.rgba
        #expect(abs(rgba.a - 0x80 / 255.0) < 0.01)
        #expect(abs(rgba.r - 1.0) < 0.01)
    }

    @Test func hexLength8Transparent() {
        // 00000000 → 全透明
        let c = Color(hex: "00000000")
        let rgba = c.rgba
        #expect(rgba.a == 0)
    }

    @Test func hexLength8Opaque() {
        // FFFFFFFF → 不透明白
        let c = Color(hex: "FFFFFFFF")
        let rgba = c.rgba
        #expect(rgba.a == 1.0)
    }

    // MARK: - # 前缀

    @Test func hexWithHashPrefixStripped() {
        // #5B8FF9 == 5B8FF9
        let withHash = Color(hex: "#5B8FF9").rgba
        let withoutHash = Color(hex: "5B8FF9").rgba
        #expect(abs(withHash.r - withoutHash.r) < 0.001)
        #expect(abs(withHash.g - withoutHash.g) < 0.001)
        #expect(abs(withHash.b - withoutHash.b) < 0.001)
    }

    // MARK: - 长度异常 (fallback 到默认蓝 0.4/0.4/0.9)

    @Test func hexLength5FallsBack() {
        // "12345" 是合法 hex 但 5 字符
        let c = Color(hex: "12345")
        let rgba = c.rgba
        // 兜底蓝
        #expect(abs(rgba.r - 0.4) < 0.01)
        #expect(abs(rgba.g - 0.4) < 0.01)
        #expect(abs(rgba.b - 0.9) < 0.01)
        #expect(rgba.a == 1.0)
    }

    @Test func hexLength7FallsBack() {
        let c = Color(hex: "1234567")
        let rgba = c.rgba
        #expect(abs(rgba.b - 0.9) < 0.01)
    }

    @Test func hexLength9FallsBack() {
        let c = Color(hex: "123456789")
        let rgba = c.rgba
        #expect(abs(rgba.b - 0.9) < 0.01)
    }

    // MARK: - 非法字符

    @Test func hexWithInvalidCharsFallsBack() {
        // "ZZZZZZ" — 非 hex 字符
        let c = Color(hex: "ZZZZZZ")
        let rgba = c.rgba
        #expect(abs(rgba.b - 0.9) < 0.01)  // 兜底蓝
    }

    @Test func hexEmptyFallsBack() {
        let c = Color(hex: "")
        let rgba = c.rgba
        #expect(abs(rgba.b - 0.9) < 0.01)
    }

    @Test func hexOnlyHashFallsBack() {
        let c = Color(hex: "#")
        let rgba = c.rgba
        #expect(abs(rgba.b - 0.9) < 0.01)
    }

    // MARK: - 空白处理

    @Test func hexWithWhitespaceStripped() {
        // " FF6B6B " 应等同 "FF6B6B"
        let withWS = Color(hex: "  FF6B6B  ").rgba
        let clean = Color(hex: "FF6B6B").rgba
        #expect(abs(withWS.r - clean.r) < 0.001)
        #expect(abs(withWS.g - clean.g) < 0.001)
        #expect(abs(withWS.b - clean.b) < 0.001)
    }

    // MARK: - 跟 TagColors.presets 兼容 (业务 10 色板)

    @Test func tagColorsPresetsAllParseable() {
        // 业务依赖: Tag 颜色从 presets 选, 必须 10 个都能 parse
        for hex in TagColors.presets {
            // # 5B8FF9 → 6 字符 (RGB)
            let stripped = hex.replacingOccurrences(of: "#", with: "")
            #expect(stripped.count == 6, "Preset \(hex) 应为 6 字符 RGB hex, 实际 \(stripped.count)")
            let c = Color(hex: hex)
            let rgba = c.rgba
            // 兜底蓝是 (0.4, 0.4, 0.9, 1), 任何 preset 不应该是这个值
            let isFallbackBlue = abs(rgba.b - 0.9) < 0.01 && abs(rgba.r - 0.4) < 0.01
            #expect(!isFallbackBlue, "Preset \(hex) 不应触发兜底蓝")
        }
    }

    @Test func tagColorsPresetsCount() {
        // 10 色板是设计常量, 防意外修改
        #expect(TagColors.presets.count == 10)
    }

    @Test func tagColorsPresetsAllUnique() {
        // 重复色 = 设计 bug
        let unique = Set(TagColors.presets)
        #expect(unique.count == TagColors.presets.count)
    }

    @Test func tagColorsPresetsAllHaveHashPrefix() {
        // 设计约定: hex 字符串带 #
        for hex in TagColors.presets {
            #expect(hex.hasPrefix("#"), "Preset \(hex) 应以 # 开头")
        }
    }
}

// MARK: - Color RGBA extraction helper

extension Color {
    /// V6.95.1 (audit C10.1 follow-up): 提取 SwiftUI Color 的 RGBA 用于 unit test
    /// - SwiftUI Color 没有公开 RGBA getter, 通过 CGColor 桥接
    /// - 仅测试用, 走 NSColor 路径 (macOS only)
    var rgba: (r: Double, g: Double, b: Double, a: Double) {
        let nsColor = NSColor(self).usingColorSpace(.sRGB) ?? NSColor(self)
        return (
            r: Double(nsColor.redComponent),
            g: Double(nsColor.greenComponent),
            b: Double(nsColor.blueComponent),
            a: Double(nsColor.alphaComponent)
        )
    }
}
