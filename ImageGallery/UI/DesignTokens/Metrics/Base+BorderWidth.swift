//
//  Base+BorderWidth.swift
//  DesignTokens
//
//  边框宽度系统: hairline, standard, selected, focus.
//

import SwiftUI

// MARK: - 边框宽度系统

enum BorderWidth {
    /// 0.5pt — hairline (ToastView 边框 / StorageErrorBanner 边框 / ViewMode 分隔线)
    ///   跟 macOS Sonoma+ system hairline 一致, 极细视觉边界
    static let hairline: CGFloat = 0.5

    /// 1.5pt — standard (PhotoThumbnailView cell 描边)
    ///   Photos.app 缩略图 cell 默认描边 (1-1.5pt) — 选中态前的中性态
    static let standard: CGFloat = 1.5

    /// 2pt — selected (PhotoThumbnailView 选中描边 / BoxSelectionOverlay 框 / Sidebar drop target / MarkupSheet 边框)
    ///   选中态 / 高亮态统一 2pt 实线, 跟 Photos/Finder 1.5-2pt 一致
    static let selected: CGFloat = 2

    /// 4pt — focus (MainSplitView+ViewHelpers 焦点高亮)
    ///   accessibility focus indicator 粗框 (系统默认 3-4pt)
    static let focus: CGFloat = 4
}
