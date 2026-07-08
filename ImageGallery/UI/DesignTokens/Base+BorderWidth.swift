//
//  Base+BorderWidth.swift
//  DesignTokens
//
//  V6.230.1: 抽 enum BorderWidth → 独立 file
//    - 边框宽度系统: hairline(0.5) / standard(1.5) / selected(2) / focus(4)
//    - 跟 V6.162.1 Spacing / V6.162.2 Radius / V6.154 Visual 范式一致: 顶层 enum 整块抽到独立 file
//    - 14 处 lineWidth 字面量收口: 0.5 (6) / 1.5 (3) / 2 (4) / 4 (1)
//    - 业务 0 改动, 引用方 BorderWidth.hairline / BorderWidth.selected 等不变
//

import SwiftUI

// MARK: - 边框宽度系统

enum BorderWidth {
    /// 0.5pt — hairline (ToastView 边框 / StorageErrorBanner 边框 / TagChip overlay / ViewMode 分隔线)
    ///   跟 macOS Sonoma+ system hairline 一致, 极细视觉边界
    static let hairline: CGFloat = 0.5

    /// 1.5pt — standard (PhotoThumbnailView cell 描边)
    ///   Photos.app 缩略图 cell 默认描边 (1-1.5pt) — 选中态前的中性态
    ///   V6.12.9/11: 2pt @ 15% opacity 描边 — 选中态用 selected (2pt), 默认用 standard (1.5pt)
    static let standard: CGFloat = 1.5

    /// 2pt — selected (PhotoThumbnailView 选中描边 / BoxSelectionOverlay 框 / Sidebar drop target / MarkupSheet 边框)
    ///   选中态 / 高亮态统一 2pt 实线, 跟 Photos/Finder 1.5-2pt 一致
    static let selected: CGFloat = 2

    /// 4pt — focus (MainSplitView+ViewHelpers 焦点高亮)
    ///   accessibility focus indicator 粗框 (系统默认 3-4pt)
    static let focus: CGFloat = 4
}
