//
//  Base+Radius.swift
//  DesignTokens
//
//  圆角系统: base controls, thumbnails, app icon, popovers, sheets, floating chrome.
//

import SwiftUI

// MARK: - 圆角系统

enum Radius {
    static let sm: CGFloat = 6      // 小：输入框、按钮
    static let md: CGFloat = 8      // 中：卡片
    static let lg: CGFloat = 12     // 大：大卡片、tag chip

    /// 缩略图 cell 专用圆角。所有缩略图相关 RoundedRectangle 统一引用该 token.
    /// 6pt 在常见缩略图尺寸上保持接近直角, 同时给选中边框和占位层一致的裁切轮廓.
    static let thumb: CGFloat = 6

    /// Settings/About 页 app icon 圆角, 介于 md 和 lg 之间.
    static let appIcon: CGFloat = 10

    /// 微圆角, 用于 chip / tag / 紧凑边框.
    static let xs: CGFloat = 4

    // 浮层圆角三档: popover, sheet, floating chrome.
    static let popover: CGFloat = 8
    static let sheet: CGFloat = 10
    static let floating: CGFloat = 12
}
