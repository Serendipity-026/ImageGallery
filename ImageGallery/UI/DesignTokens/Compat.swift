//
//  Compat.swift
//  DesignTokens
//
//  V6.101.0 (P1-b): 从 DesignTokens.swift 拆出, 兼容层:
//  - Palette (V3.1 旧 Palette 兼容, 重定向到 Surface, Phase 2+ 逐步替换)
//  - AccentColor (V3.5.x App Accent: EnvironmentValues 扩展, 可主题化强调色)
//
//  旧 Palette 内部用 Surface.elevated / Surface.destructive, 跨 enum 引用但语义兼容。
//

import SwiftUI
import AppKit
// MARK: - 旧 Palette 兼容层（V3.1 保留，Phase 2+ 逐步替换）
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

// MARK: - V6.95.51 (P3 清理) 历史记录 (3 个删 enum)
// V6.95.51 (P3 清理): 删 ToolbarStyle — 0 reader
//   V4.3.0 已删大部分 token (highlightRadius / buttonTint*), 剩 3 个 static 也 0 reader
// V6.95.51 (P3 清理): 删 StatusBarMetrics — 0 reader
//   V4.0.1 加, 状态栏走 SwiftUI 自动化布局, 不需要手工 height
// V6.95.51 (P3 清理): 删 SearchFieldMetrics — 0 reader
//   V4.0.1 加, 走 NSSearchField 自动布局 (V4.8.1) 后 token 0 reader
