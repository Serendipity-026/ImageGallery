//
//  Typography+Sidebar.swift
//  DesignTokens
//
//  V6.164.2: 从 Typography.swift 抽 sidebar 相关 token 到独立 file.
//  业务边界: PhotosSidebar / sidebar row / toolbar badge 专用,
//  跟 main UI 字号体系区分, 跟 chrome 浮层 (+ChromeOverlay) 并列.
//

import SwiftUI

extension Typography {
    /// V6.78: 侧边栏 count 数字 ("5 张" / "12 个" 等分类计数)
    ///   V6.40 之前 .system(size: 13) 硬编码不响应 Dynamic Type
    ///   改 .caption — macOS caption (12pt) 默认 regular, 自动响应 Dynamic Type
    ///   调用处 .formatted(.number) 千分位 (V6.95)
    static let sidebarCount = Font.caption

    /// Toolbar badge 数字 (ⓘ 红点 / filter active badge 等)
    ///   之前 .system(size: 10) 硬编码不响应 Dynamic Type
    ///   改 .caption2 — macOS caption2 (11pt) 默认 regular, 自动响应 Dynamic Type
    static let badge = Font.caption2

    /// Sidebar row icon (SF Symbol icon)
    ///   之前 .system(size: SidebarStyle.iconSize) 硬编码不响应 Dynamic Type
    ///   改 .body — macOS body (13pt) 默认 regular, 自动响应 Dynamic Type
    static let sidebarIcon = Font.body
}
