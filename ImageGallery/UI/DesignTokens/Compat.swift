//
//  Compat.swift
//  DesignTokens
//
//  V6.101.0: 从 DesignTokens.swift 拆出兼容层 (Palette 重定向到 Surface, App Accent 环境值).
//

import SwiftUI
import AppKit
// MARK: - Palette 兼容层
//
// 旧代码引用的 token 仍然可用，内部重定向到 Surface。

enum Palette {
    // 背景层级
    static let cellBackground = Surface.elevated
    // V3.6.14: 暗色下用 NSColor.quaternaryLabelColor 系统色（自动适配）
    static let cellEmpty = Color(nsColor: .quaternaryLabelColor)
    static let cellFilled = Color(nsColor: .quaternaryLabelColor).opacity(0.7)

    // 状态色
    static let destructive = Surface.destructive
}

// MARK: - App Accent（V3.5.x 引入：可主题化的应用强调色）
//
// 设计意图：让占位/装饰性视图（如 MultiSelectDetailView 的图标）引用一个
// 语义化的"app 强调色"。
// V3.5.18：用户可在 SettingsView 里切换强调色，setter 重新启用。

private struct AppAccentEnvironmentKey: EnvironmentKey {
    static let defaultValue: Color = .accentColor
}

extension EnvironmentValues {
    /// App 级别的强调色，供装饰性视图使用
    var appAccent: Color {
        get { self[AppAccentEnvironmentKey.self] }
        set { self[AppAccentEnvironmentKey.self] = newValue }
    }
}
