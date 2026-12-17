//
//  Base+Spacing.swift
//  DesignTokens
//
//  Spacing tokens based on a compact 4pt grid, with a small 6pt half-step for
//  Photos-style chips and dense desktop labels.
//

import SwiftUI

// MARK: - 间距系统（4 的倍数）

nonisolated enum Spacing {
    static let xxs: CGFloat = 2     // 极紧：icon 描边 inset / checkmark 背景
    static let xs: CGFloat = 4      // 紧凑：chip 内边距
    static let sm: CGFloat = 8      // 小：元素间
    static let md: CGFloat = 12     // 中：组件内（默认）
    static let lg: CGFloat = 16     // 大：组件间
    static let xl: CGFloat = 20     // 特大：区域间
    static let xxl: CGFloat = 24    // 超大：主区域分隔

    // 6pt half-step for Photos-style chip spacing and compact settings labels.
    static let xsPlus: CGFloat = 6
}
