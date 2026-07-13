//
//  Compat.swift
//  DesignTokens
//
//  兼容层: Palette 重定向到 Surface, 并提供 App Accent 环境值.
//

import SwiftUI
import AppKit
// MARK: - Palette 兼容层
//
// 旧代码引用的 token 仍然可用，内部重定向到 Surface。

enum Palette {
    // 背景层级
    static let cellBackground = Surface.elevated
    // 暗色下用 NSColor.quaternaryLabelColor 系统色自动适配.
    static let cellEmpty = Color(nsColor: .quaternaryLabelColor)
    static let cellFilled = Color(nsColor: .quaternaryLabelColor).opacity(0.7)

    // 状态色
    static let destructive = Surface.destructive
}

// MARK: - App Accent
//
// 设计意图：让占位/装饰性视图引用一个
// 语义化的"app 强调色"。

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
