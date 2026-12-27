//
//  Layout+LayoutMetrics.swift
//  DesignTokens
//
//  Local layout metrics for icons, buttons, thumbnails, and toolbar
//  controls.
//

import SwiftUI
// MARK: - Layout Metrics
//
// 用途: 收口 view 内部 .frame(width: N, height: N) 字面量
// 范围: toolbar 尺寸 / 表格与侧栏列宽
//
// 设计原则 (跟 SheetMetrics / Spacing 一致):
//   - 高频字面量 (跨 3+ 文件) 才收 token, 单文件用 1 次保留字面量
//   - 跟 Photos.app 真版尺寸对齐 (16/20/24/28 + 28/32/36/44 button + 96 thumb drag)

nonisolated enum LayoutMetrics {
    // Shared minimum hit heights. Larger text can expand these controls.
    static let compactControlHeight: CGFloat = 24
    static let controlHeight: CGFloat = 28
    static let navigationHeight: CGFloat = 32

    // MARK: - Native table
    static let tableThumbnail: CGFloat = 36
    static let tableRowInset = Spacing.xxs
    // Include the native inset style’s 8 pt vertical cell padding in the
    // offscreen estimate as well as the preview’s own margins.
    static let tableRowMinimum = tableThumbnail + 2 * tableRowInset + Spacing.sm
    static let tableNameColumnMin: CGFloat = 220
    static let tableNameColumnIdeal: CGFloat = 224
    static let tableDimensionsColumn: CGFloat = 104
    static let tableSizeColumn: CGFloat = 76
    static let tableDateColumn: CGFloat = 128
    /// 5 颗 24pt 命中格 = 120pt（WCAG 2.5.8 目标尺寸）
    static let tableRatingColumn: CGFloat = 90

    // MARK: - Photos sidebar
    /// 28pt keeps custom rows on the same comfortable rhythm as a native
    /// macOS source list; the previous 22pt read as a compact table.
    static let sidebarRowMinHeight = controlHeight
    /// Vertical air between neighbouring sidebar rows.
    static let sidebarRowSpacing: CGFloat = 4
    /// Vertical air between sidebar sections.
    static let sidebarSectionSpacing = Spacing.xl
    static let sidebarSectionHeaderMinHeight: CGFloat = 24
    static let sidebarCreateButton: CGFloat = 20

    // MARK: - Main window content
    /// Keeps every library/viewer mode usable while allowing compact windows.
    // This is a pure layout constant used by nonisolated presentation
    // policies while a window is being resized; it must not require a main
    // actor hop to calculate responsive breakpoints.
    nonisolated static let mainContentMinWidth: CGFloat = 500
    /// Keep the inspector inline while retaining a usable collection canvas.
    nonisolated static let mainContentMinWidthWithInspector: CGFloat = 220
    static let mainContentMinHeight: CGFloat = 340
}
