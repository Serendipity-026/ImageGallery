//
//  IconNames.swift
//  DesignTokens
//
//  V6.101.0 (P1-b): 从 DesignTokens.swift 拆出。
//  V6.63 (P5.2): 高频 SF Symbol 字面量收口, 避免 caller 拼写错。
//

import SwiftUI
// MARK: - V6.63 (P5.2): Icon names — 高频 SF Symbol 字面量收口
//
// 设计原则：
// - 集中所有跨文件复用 SF Symbol 字符串（频率 >= 3 的高频 token）
// - 频率 < 3 的保留字面量 (低频 token 收口 ROI 低)
// - 用 static let 而非 enum case (类型 String, 直接作 systemImage/systemName 参数)
//
// 6 个高频 SF Symbol (frequency >= 3)：
//   folder / trash / tag / square.and.arrow.down / xmark.circle / square.and.arrow.up
//
nonisolated enum IconNames {
    /// SF Symbol "folder" — 8+ 处 (ActiveFiltersBar/SidebarView/DetailView 等)
    static let folder = "folder"
    /// SF Symbol "trash" — 5+ 处 (DetailView/ContextualSelectionBar 等)
    static let trash = "trash"
    /// SF Symbol "tag" — 5+ 处 (SidebarView/ActiveFiltersBar 等)
    static let tag = "tag"
    /// SF Symbol "square.and.arrow.down" — 5+ 处 (SettingsView/ImportButton 等)
    static let squareAndArrowDown = "square.and.arrow.down"
    /// SF Symbol "xmark.circle" — 4+ 处 (EmptyStateView/ToastView 等)
    static let xmarkCircle = "xmark.circle"
    /// SF Symbol "square.and.arrow.up" — 4+ 处 (ShareButton/Export 等)
    static let squareAndArrowUp = "square.and.arrow.up"
    /// SF Symbol "checkmark" — 3+ 处 (ToastView/OnboardingView 等)
    static let checkmark = "checkmark"
    /// SF Symbol "photo" — 6+ 处 (EmptyStateView/ToastView)
    static let photo = "photo"
    /// V6.95.53 P5 加: 旋转图标 (rotateSelected / batchRotate 用)
    /// V6.97.0 test-fix: 补 static let 定义 (DesignTokensP5Tests 引用)
    static let arrowClockwise = "arrow.clockwise"
    /// V6.95.53 P5 加: 新建文件夹 / addItem 等
    /// V6.97.0 test-fix: 补 static let 定义
    static let plusCircle = "plus.circle"
    /// V6.95.53 P5 加: "智能" / "Smart Folder" / "Auto" 标签
    /// V6.97.0 test-fix: 补 static let 定义
    static let sparkles = "sparkles"

    // V6.181.1: 收口 5 个高频 icon (frequency >= 5, 字面量 ≥ 5 处)
    //   之前 V6.63 (P5.2) 收口 6 个, V6.95.53 P5 加 7 个, 这次补 5 个
    //   跟 V6.176 段 enum defaultValue 范式一致 (P1 polish 统一收口)
    /// SF Symbol "star.fill" — 5+ 处 (RatingRowView/FilterPanelView/RatingStarsView 等)
    static let starFill = "star.fill"
    /// SF Symbol "square.grid.2x2" — 3+ 处 (非 enum 内部, KeyboardShortcutsSheet 等)
    static let squareGrid2x2 = "square.grid.2x2"
    /// SF Symbol "doc.on.doc" — 6+ 处 (CellContextMenu/Sidebar/Duplicates 等)
    static let docOnDoc = "doc.on.doc"
    /// SF Symbol "doc.text" — 1 处 (CellContextMenu 复制文件名)
    static let docText = "doc.text"
    /// SF Symbol "chevron.right" — 6+ 处 (Detail nav/CategoryRowView/DateSectionHeader 等)
    static let chevronRight = "chevron.right"
    /// SF Symbol "chevron.compact.left" — 1 处 (Inspector resize handle)
    static let chevronCompactLeft = "chevron.compact.left"
    /// SF Symbol "chevron.compact.right" — 1 处 (Inspector resize handle)
    static let chevronCompactRight = "chevron.compact.right"
    /// SF Symbol "photo.on.rectangle.angled" — 5+ 处 (PhotoGridEmptyState/TrashDetailView 等)
    static let photoOnRectangleAngled = "photo.on.rectangle.angled"
    /// SF Symbol "line.3.horizontal.decrease.circle" — toolbar filter idle
    static let line3HorizontalDecreaseCircle = "line.3.horizontal.decrease.circle"
    /// SF Symbol "line.3.horizontal.decrease.circle.fill" — toolbar filter active/open
    static let line3HorizontalDecreaseCircleFill = "line.3.horizontal.decrease.circle.fill"

    // V6.181.2: 收口 10 个中频 icon (frequency = 3)
    //   跟 V6.181.1 范式一致
    /// SF Symbol "square.fill" — 3+ 处 (PhotoShape 等)
    static let squareFill = "square.fill"
    /// SF Symbol "rotate.right" — 3+ 处 (Toolbar/CellContextMenu 等)
    static let rotateRight = "rotate.right"
    /// SF Symbol "list.bullet" — 3+ 处 (ViewMode.list/KeyboardShortcuts 等)
    static let listBullet = "list.bullet"
    /// SF Symbol "info.circle" — 3+ 处 (Settings/Immersive/KeyboardShortcuts 等)
    static let infoCircle = "info.circle"
    /// SF Symbol "chevron.left" — 3+ 处 (Detail nav/Immersive 等)
    static let chevronLeft = "chevron.left"
    /// SF Symbol "chevron.down" — 3+ 处 (ActiveFilters/CategoryRowView/DateSectionHeader 等)
    static let chevronDown = "chevron.down"
    /// SF Symbol "exclamationmark.triangle.fill" — 3+ 处 (StorageError/Toast/BatchRename 等)
    static let exclamationmarkTriangleFill = "exclamationmark.triangle.fill"
    /// SF Symbol "arrow.uturn.backward" — 3+ 处 (Trash restore/Undo 等)
    static let arrowUturnBackward = "arrow.uturn.backward"
    /// SF Symbol "arrow.up.right.square" — 3+ 处 (Settings About 等)
    static let arrowUpRightSquare = "arrow.up.right.square"
    /// SF Symbol "arrow.up.arrow.down" — 3+ 处 (SortOption.customOrder/KeyboardShortcuts 等)
    static let arrowUpArrowDown = "arrow.up.arrow.down"

    // V6.182.1: 收口 8 个 frequency=2 跨多 file 的 icon (非 enum 内部)
    //   跟 V6.181.1/2 范式一致 (P2 polish 统一收口)
    /// SF Symbol "rotate.left" — 2 处 (ImportToolbar/CellContextMenu 向左旋转)
    static let rotateLeft = "rotate.left"
    /// SF Symbol "pencil.tip.crop.circle" — 2 处 (ImportToolbar/CellContextMenu 标注)
    static let pencilTipCropCircle = "pencil.tip.crop.circle"
    /// SF Symbol "plus.magnifyingglass" — 2 处 (LayoutToolbar/KeyboardShortcuts 放大)
    static let plusMagnifyingglass = "plus.magnifyingglass"
    /// SF Symbol "minus.magnifyingglass" — 2 处 (LayoutToolbar/KeyboardShortcuts 缩小)
    static let minusMagnifyingglass = "minus.magnifyingglass"
    /// SF Symbol "clock.arrow.circlepath" — 2 处 (SidebarView recent 7 days / EmptyState)
    static let clockArrowCirclepath = "clock.arrow.circlepath"
    /// SF Symbol "checkmark.square.fill" — 2 处 (Settings Checkbox / FilterPanel 选中)
    static let checkmarkSquareFill = "checkmark.square.fill"
    /// SF Symbol "arrow.uturn.forward" — 2 处 (KeyboardShortcuts redo / Markup redo)
    static let arrowUturnForward = "arrow.uturn.forward"
    /// SF Symbol "info.circle.fill" — 2 处 (ImmersivePhotoView inspector / ToastView info)
    static let infoCircleFill = "info.circle.fill"

    // V6.182.2: 收口 20 个 frequency=1 业务关键 icon (单 file 集中, 拼写错风险统一收口)
    //   跟 V6.181.1/2 + V6.182.1 范式一致 (P2 polish 扩大覆盖)
    //   选 20 个标准: 业务关键 (share/folder/pen/edit/trash/star) + 跟已收口对齐 (chevron/arrow 配对)
    // V6.166.31.5 (P0 dead code 清理, 2026-07-07): 删 chevronBackward / chevronForward
    //   之前 V6.96.17 加这 2 个 symbol 给 toolbar back/forward 按钮, V6.166.31 删按钮后 0 caller
    //   chevron.left / chevron.right (大图页左右 chevron) 仍保留
    /// SF Symbol "arrow.left" — 1 处 (KeyboardShortcuts prev photo)
    static let arrowLeft = "arrow.left"
    /// SF Symbol "arrow.right" — 1 处 (KeyboardShortcuts next photo)
    static let arrowRight = "arrow.right"
    /// SF Symbol "arrow.up.left.and.arrow.down.right" — 1 处 (KeyboardShortcuts immersive)
    static let arrowUpLeftArrowDownRight = "arrow.up.left.and.arrow.down.right"
    /// SF Symbol "arrow.triangle.2.circlepath" — 1 处 (PhotoThumbnail retry 旋转)
    static let arrowTriangle2Circlepath = "arrow.triangle.2.circlepath"
    /// SF Symbol "arrow.clockwise.circle" — 1 处 (PhotoThumbnail retry fallback)
    static let arrowClockwiseCircle = "arrow.clockwise.circle"
    /// SF Symbol "arrowshape.turn.up.forward.fill" — 1 处 (ImportToolbar 分享)
    static let arrowshapeTurnUpForwardFill = "arrowshape.turn.up.forward.fill"
    /// SF Symbol "folder.badge.plus" — 1 处 (KeyboardShortcuts new folder)
    static let folderBadgePlus = "folder.badge.plus"
    /// SF Symbol "square.and.pencil" — 1 处 (CellContextMenu 编辑)
    static let squareAndPencil = "square.and.pencil"
    /// SF Symbol "pencil.tip" — 1 处 (MarkupSheet 笔工具)
    static let pencilTip = "pencil.tip"
    /// SF Symbol "square.and.arrow.down.fill" — 1 处 (ViewHelpers 下载 fill)
    static let squareAndArrowDownFill = "square.and.arrow.down.fill"
    /// SF Symbol "doc.badge.ellipsis" — 1 处 (Immersive inspector)
    static let docBadgeEllipsis = "doc.badge.ellipsis"
    /// SF Symbol "circle.inset.filled" — 1 处 (Settings Radio 选中)
    static let circleInsetFilled = "circle.inset.filled"
    /// SF Symbol "questionmark.circle" — 1 处 (Settings About 帮助)
    static let questionmarkCircle = "questionmark.circle"
    /// SF Symbol "exclamationmark.bubble" — 1 处 (Settings About 反馈)
    static let exclamationmarkBubble = "exclamationmark.bubble"
    /// SF Symbol "sidebar.leading" — 1 处 (KeyboardShortcuts toggle sidebar)
    static let sidebarLeading = "sidebar.leading"
    /// SF Symbol "sidebar.right" — 1 处 (KeyboardShortcuts toggle detail)
    static let sidebarRight = "sidebar.right"
    /// SF Symbol "photo.fill" — 1 处 (ThumbnailEffects 缩略图)
    static let photoFill = "photo.fill"
    /// SF Symbol "star.slash" — 1 处 (MultiSelectDetailView 清评分)
    static let starSlash = "star.slash"
    /// SF Symbol "trash.fill" — 1 处 (TrashDetailView 永久删除)
    static let trashFill = "trash.fill"
    /// SF Symbol "trash.slash" — 1 处 (TrashDetailView 清空回收站)
    static let trashSlash = "trash.slash"
    /// V6.95.53 P5 加: 删除/destructive icon (X 填充版)
    /// V6.97.0 test-fix: 补 static let 定义
    static let xmarkCircleFill = "xmark.circle.fill"
    /// V6.95.53 P5 加: 成功/success icon (对勾填充版)
    /// V6.97.0 test-fix: 补 static let 定义
    static let checkmarkCircleFill = "checkmark.circle.fill"
    /// V6.95.53 P5 加: 警告/warning icon (三角形 exclamation)
    /// V6.97.0 test-fix: 补 static let 定义
    static let exclamationmarkTriangle = "exclamationmark.triangle"
    /// V6.233 A.11.2 加: 跨 2 file MED (Toolbar/ImportToolbarButton / Toolbar/PhotoToolbarView)
    static let ellipsisCircle = "ellipsis.circle"
    /// V6.233 A.11.2 加: 跨 2 file MED (CellContextMenuModifier / MultiSelectDetailView)
    static let tray = "tray"
    /// V6.233 A.11.2 加: 跨 2 file MED (ImmersivePhotoView+Chrome / StorageErrorBanner)
    static let xmark = "xmark"
    /// V6.233 A.11.2 加: 业务关键 LOW (DuplicatesDetailView — 跟 checkmarkCircleFill 配对)
    static let checkmarkCircle = "checkmark.circle"
    /// V6.233 A.11.2 加: 业务关键 LOW (PhotoThumbnailView+Body — 时间相关)
    static let clock = "clock"
    /// V6.233 A.11.2 加: 业务关键 LOW (MarkupSheet+Sheet — 笔工具)
    static let eraser = "eraser"
    /// V6.233 A.11.2 加: 业务关键 LOW (CellContextMenuModifier — 预览)
    static let eye = "eye"
    /// V6.233 A.11.2 加: 业务关键 LOW (Toolbar/PhotoToolbarSelection — 显隐)
    static let eyeFill = "eye.fill"
    /// V6.233 A.11.2 加: 业务关键 LOW (Toolbar/ImportToolbarButton — 收藏)
    static let heart = "heart"
    static let heartFill = "heart.fill"
    /// V6.233 A.11.2 加: 业务关键 LOW (MarkupSheet+Sheet — 高亮笔)
    static let highlighter = "highlighter"
    /// V6.233 A.11.2 加: 业务关键 LOW (SettingsView+About — home)
    static let house = "house"
    /// V6.233 A.11.2 加: 业务关键 LOW (DetailInfoCard — 编辑, 跟 pencilTip 配对)
    static let pencil = "pencil"
    /// V6.233 A.11.2 加: 业务关键 LOW (MultiSelectDetailView — 评分, 跟 starFill 配对)
    static let star = "star"
    /// V6.233 A.11.2 加: 业务关键 LOW (MultiSelectDetailView — 标签, 跟 tag 配对)
    static let tagFill = "tag.fill"
    /// V6.459.9.14 加: SortOption filename 字段 icon (A 字符) — 替代 V6.96.8 textformat.size.larger/smaller (视觉错位)
    static let textformat = "textformat"
}
