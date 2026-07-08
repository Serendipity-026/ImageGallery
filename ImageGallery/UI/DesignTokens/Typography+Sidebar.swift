//
//  Typography+Sidebar.swift
//  DesignTokens
//
//  V6.164.2: 从 Typography.swift 抽 sidebar 相关 token (L139-L161) 到独立 file.
//  业务边界: SidebarView / SidebarRow / Toolbar badge 专用,
//  跟 main UI 字号体系区分, 跟 chrome 浮层 (+ChromeOverlay) 并列.
//
//  注: L139-L143 "V6.78 sidebar section header" 注释孤儿 (缺 static let) 一起带过来
//      保留作为历史记录 — 跟主 file L68-69 "V5.45 沉浸式大数字" 孤儿注释同病
//

import SwiftUI

extension Typography {
    /// V6.78: 侧边栏 section header (SidebarView "LIBRARY" / "SMART FOLDERS" 等分类标题)
    ///   V6.40 之前 .system(size: 13, weight: .semibold) 硬编码不响应 Dynamic Type
    ///   V6.95: 改 .caption2.weight(.semibold) (11pt + semibold) + 调用处 .textCase(.uppercase).tracking(0.8)
    ///   Photos 真版 sidebar section header 风格 — 11pt semibold uppercase + 字间距 0.8pt
    ///   字号更小 + 全大写 + tracking 让 section 跟 row 视觉层级清晰拉开
    // 注: V6.78 注释写完, 缺 static let sidebarSectionHeader 定义 — 历史遗留, 跟 L68-69 同

    /// V6.78: 侧边栏 count 数字 (SidebarView "5 张" / "12 个" 等分类计数)
    ///   V6.95: 改 .caption (12pt regular) — 跟新 section header 11pt 形成 1pt 字号差
    ///   V6.40 之前 .system(size: 13) 硬编码不响应 Dynamic Type
    ///   改 .footnote → .caption (V6.95) — macOS caption (12pt) 默认 regular, 自动响应 Dynamic Type
    ///   调用处 .formatted(.number) 千分位 (V6.95 D)
    static let sidebarCount = Font.caption

    /// V6.78: Toolbar badge 数字 (V6.73 ⓘ 红点 / filter active badge 等)
    ///   V6.73 之前 .system(size: 10) 硬编码不响应 Dynamic Type
    ///   改 .caption2 — macOS caption2 (11pt) 默认 regular, 自动响应 Dynamic Type
    ///   跟 Photos 真版 toolbar badge 风格对齐
    static let badge = Font.caption2

    /// V6.78: Sidebar row icon (SidebarRow SF Symbol icon)
    ///   V5.45 之前 .system(size: SidebarStyle.iconSize) 硬编码不响应 Dynamic Type
    ///   改 .body — macOS body (13pt) 默认 regular, 自动响应 Dynamic Type
    static let sidebarIcon = Font.body
}
