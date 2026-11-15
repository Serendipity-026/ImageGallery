//
//  Layout+LayoutMetrics.swift
//  DesignTokens
//
//  Local layout metrics for icons, buttons, thumbnails, popovers, and toolbar
//  controls.
//

import SwiftUI
// MARK: - Layout Metrics
//
// 用途: 收口 view 内部 .frame(width: N, height: N) 字面量
// 范围: 4 类 (icon 尺寸 / button 尺寸 / 缩略图拖拽预览尺寸 / 视图列宽)
//
// 设计原则 (跟 SheetMetrics / Spacing 一致):
//   - 高频字面量 (跨 3+ 文件) 才收 token, 单文件用 1 次保留字面量
//   - 跟 Photos.app 真版尺寸对齐 (16/20/24/28 + 28/32/36/44 button + 96 thumb drag)

enum LayoutMetrics {
    // MARK: - SF Symbol / Icon 尺寸 (4 档)
    /// 24pt — toolbar 主 icon / Settings row 标题 icon (大)
    static let iconMd: CGFloat = 24
    /// 28pt — immersive chrome button / 浮层大 icon (特大)
    static let iconLg: CGFloat = 28

    // MARK: - Button 尺寸 (3 档)
    /// 32pt — standard button (Photos 真版 button 默认)
    static let buttonMd: CGFloat = 32
    /// 44pt — 大 button (Photos 真版 toolbar slider track / immersive chrome 翻页按钮)
    static let buttonLg: CGFloat = 44

    // MARK: - 缩略图拖拽预览
    /// 96pt — drag preview 缩略图尺寸 (PhotoThumbnailView dragPreview)
    static let thumbDrag: CGFloat = 96

    // MARK: - 视图列宽 (跟 SheetMetrics 互补)
    /// 200pt — sort popover 完整宽度
    static let popoverMedium: CGFloat = 200

    // MARK: - Toolbar 尺寸
    /// 15pt — Photos-style toolbar SF Symbol size.
    static let toolbarIcon: CGFloat = 15
    /// 28pt — macOS NSToolbar standard item height.
    static let toolbarFrame: CGFloat = 28

    // MARK: - Native table
    static let tableThumbnail: CGFloat = 36
    static let tableNameColumnMin: CGFloat = 220
    static let tableNameColumnIdeal: CGFloat = 360
    static let tableDimensionsColumn: CGFloat = 104
    static let tableSizeColumn: CGFloat = 76
    static let tableDateColumn: CGFloat = 128
    static let tableRatingColumn: CGFloat = 72

    // MARK: - Photos sidebar
    static let sidebarRowMinHeight: CGFloat = 22
    static let sidebarSectionHeaderMinHeight: CGFloat = 21
    static let sidebarCreateButton: CGFloat = 20

    // MARK: - Grid
    static let gridEmptyStateIcon: CGFloat = 42
    static let thumbnailBadgeInset: CGFloat = 6

    // MARK: - Main window content
    /// Keeps every library/viewer mode usable while allowing compact windows.
    // This is a pure layout constant used by nonisolated presentation
    // policies while a window is being resized; it must not require a main
    // actor hop to calculate responsive breakpoints.
    nonisolated static let mainContentMinWidth: CGFloat = 500
    static let mainContentMinHeight: CGFloat = 340
}
