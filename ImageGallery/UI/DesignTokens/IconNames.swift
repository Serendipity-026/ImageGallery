//
//  IconNames.swift
//  DesignTokens
//
//  Centralized SF Symbol names used across the app.
//  Keeping repeated symbols here avoids string typos at call sites.
//

import SwiftUI
// MARK: - Icon Names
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
    /// SF Symbol "folder" — 8+ 处 (侧栏/DetailView 等)
    static let folder = "folder"
    /// SF Symbol "trash" — 5+ 处 (DetailView/ContextualSelectionBar 等)
    static let trash = "trash"
    /// SF Symbol "tag" — 5+ 处 (侧栏/标签 UI 等)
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
    /// SF Symbol "arrow.clockwise" — rotation action
    static let arrowClockwise = "arrow.clockwise"
    /// SF Symbol "plus.circle" — add/create action
    static let plusCircle = "plus.circle"
    /// SF Symbol "sparkles" — smart/automatic feature marker
    static let sparkles = "sparkles"

    // Frequently reused symbols.
    /// SF Symbol "star.fill" — shared rating indicator
    static let starFill = "star.fill"
    /// SF Symbol "square.grid.2x2" — 3+ 处 (非 enum 内部, KeyboardShortcutsSheet 等)
    static let squareGrid2x2 = "square.grid.2x2"
    /// SF Symbol "doc.on.doc" — 6+ 处 (CellContextMenu/Sidebar/Duplicates 等)
    static let docOnDoc = "doc.on.doc"
    /// SF Symbol "doc.text" — 1 处 (CellContextMenu 复制文件名)
    static let docText = "doc.text"
    /// SF Symbol "chevron.right" — 6+ 处 (Detail nav/CategoryRowView 等)
    static let chevronRight = "chevron.right"
    /// SF Symbol "chevron.compact.left" — 1 处 (Inspector resize handle)
    static let chevronCompactLeft = "chevron.compact.left"
    /// SF Symbol "chevron.compact.right" — 1 处 (Inspector resize handle)
    static let chevronCompactRight = "chevron.compact.right"
    /// SF Symbol "photo.on.rectangle.angled" — shared empty-state/photo placeholder icon
    static let photoOnRectangleAngled = "photo.on.rectangle.angled"
    /// SF Symbol "line.3.horizontal.decrease.circle" — toolbar filter idle
    static let line3HorizontalDecreaseCircle = "line.3.horizontal.decrease.circle"
    /// SF Symbol "line.3.horizontal.decrease.circle.fill" — toolbar filter active/open
    static let line3HorizontalDecreaseCircleFill = "line.3.horizontal.decrease.circle.fill"

    // Medium-frequency symbols.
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
    /// SF Symbol "chevron.down" — 3+ 处 (ActiveFilters/CategoryRowView 等)
    static let chevronDown = "chevron.down"
    /// SF Symbol "exclamationmark.triangle.fill" — 3+ 处 (StorageError/Toast/BatchRename 等)
    static let exclamationmarkTriangleFill = "exclamationmark.triangle.fill"
    /// SF Symbol "arrow.uturn.backward" — 3+ 处 (Trash restore/Undo 等)
    static let arrowUturnBackward = "arrow.uturn.backward"
    /// SF Symbol "arrow.up.right.square" — 3+ 处 (Settings About 等)
    static let arrowUpRightSquare = "arrow.up.right.square"
    /// SF Symbol "arrow.up.arrow.down" — 3+ 处 (SortOption.customOrder/KeyboardShortcuts 等)
    static let arrowUpArrowDown = "arrow.up.arrow.down"

    // Paired and cross-feature symbols.
    /// SF Symbol "rotate.left" — 2 处 (ImportToolbar/CellContextMenu 向左旋转)
    static let rotateLeft = "rotate.left"
    /// SF Symbol "pencil.tip.crop.circle" — 2 处 (ImportToolbar/CellContextMenu 标注)
    static let pencilTipCropCircle = "pencil.tip.crop.circle"
    /// SF Symbol "plus.magnifyingglass" — 2 处 (LayoutToolbar/KeyboardShortcuts 放大)
    static let plusMagnifyingglass = "plus.magnifyingglass"
    /// SF Symbol "minus.magnifyingglass" — 2 处 (LayoutToolbar/KeyboardShortcuts 缩小)
    static let minusMagnifyingglass = "minus.magnifyingglass"
    /// SF Symbol "clock.arrow.circlepath" — 2 处 (最近 7 天/EmptyState)
    static let clockArrowCirclepath = "clock.arrow.circlepath"
    /// SF Symbol "checkmark.square.fill" — 2 处 (Settings Checkbox / FilterPanel 选中)
    static let checkmarkSquareFill = "checkmark.square.fill"
    /// SF Symbol "arrow.uturn.forward" — 2 处 (KeyboardShortcuts redo / Markup redo)
    static let arrowUturnForward = "arrow.uturn.forward"
    /// SF Symbol "info.circle.fill" — 2 处 (ImmersivePhotoView inspector / ToastView info)
    static let infoCircleFill = "info.circle.fill"

    // Business-critical symbols kept centralized for naming consistency.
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
    /// SF Symbol "star.slash" — rating clear action
    static let starSlash = "star.slash"
    /// SF Symbol "trash.fill" — destructive delete action
    static let trashFill = "trash.fill"
    /// SF Symbol "trash.slash" — empty trash action
    static let trashSlash = "trash.slash"
    /// SF Symbol "xmark.circle.fill" — destructive or dismiss action
    static let xmarkCircleFill = "xmark.circle.fill"
    /// SF Symbol "checkmark.circle.fill" — success indicator
    static let checkmarkCircleFill = "checkmark.circle.fill"
    /// SF Symbol "exclamationmark.triangle" — warning indicator
    static let exclamationmarkTriangle = "exclamationmark.triangle"
    /// SF Symbol "ellipsis.circle" — more actions
    static let ellipsisCircle = "ellipsis.circle"
    /// SF Symbol "tray" — library/tray action
    static let tray = "tray"
    /// SF Symbol "xmark" — close action
    static let xmark = "xmark"
    /// SF Symbol "checkmark.circle" — confirmation action
    static let checkmarkCircle = "checkmark.circle"
    /// SF Symbol "clock" — time-related UI
    static let clock = "clock"
    /// SF Symbol "eraser" — markup eraser tool
    static let eraser = "eraser"
    /// SF Symbol "eye" — preview or show action
    static let eye = "eye"
    /// SF Symbol "eye.fill" — active preview or visible state
    static let eyeFill = "eye.fill"
    /// SF Symbol "heart" — favorite action
    static let heart = "heart"
    static let heartFill = "heart.fill"
    /// SF Symbol "highlighter" — markup highlight tool
    static let highlighter = "highlighter"
    /// SF Symbol "house" — home/about link
    static let house = "house"
    /// SF Symbol "pencil" — edit action
    static let pencil = "pencil"
    /// SF Symbol "star" — rating action
    static let star = "star"
    /// SF Symbol "tag.fill" — active tag state
    static let tagFill = "tag.fill"
    /// SF Symbol "textformat" — filename sort field icon
    static let textformat = "textformat"
}
