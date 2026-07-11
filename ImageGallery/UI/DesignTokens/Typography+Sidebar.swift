//
//  Typography+Sidebar.swift
//  DesignTokens
//
//  Sidebar and badge typography tokens.
//  These are kept separate from the main typography ladder because sidebar rows,
//  counts, and chrome badges have tighter desktop-specific sizing needs.
//

import SwiftUI

extension Typography {
    /// Sidebar count numbers, such as category counts.
    /// Uses macOS semantic caption sizing so it responds to Dynamic Type.
    static let sidebarCount = Font.caption

    /// Toolbar badge 数字 (ⓘ 红点 / filter active badge 等)
    /// Uses macOS semantic caption2 sizing so small badges remain adaptive.
    static let badge = Font.caption2

    /// Sidebar row icon (SF Symbol icon)
    /// Uses macOS semantic body sizing to match sidebar row labels.
    static let sidebarIcon = Font.body
}
