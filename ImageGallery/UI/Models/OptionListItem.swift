//
//  OptionListItem.swift
//  ImageGallery
//
//  Generic option list protocol for reusable popover option lists.
//
//  复用: 任何 enum 满足 OptionListItem 即可用通用 popover, 加新 popover 只需 10 行 conformance
//

import Foundation

/// 通用 popover 选项协议: displayName + iconName。
///   约束: CaseIterable (遍历所有选项) + Equatable (识别当前选中)
protocol OptionListItem: CaseIterable, Equatable {
    /// 选项显示名 (e.g. "方格" / "极小" / "导入时间 ↓")
    var displayName: String { get }
    /// 选项 SF Symbol 名 (e.g. "square.grid.3x3" / "arrow.up")
    var iconName: String { get }
}

// MARK: - 3 个工具栏 enum conformance

extension ThumbnailLayoutMode: OptionListItem {
    // ThumbnailLayoutMode.icon -> OptionListItem.iconName (alias)
    var iconName: String { icon }
}

extension ThumbnailDensity: OptionListItem {
    // ThumbnailDensity.label -> OptionListItem.displayName (alias)
    var displayName: String { label }
}

extension SortOption: OptionListItem {
    // Use toolbarIcon so the popover shows both sort field and direction.
    var displayName: String { label }
    var iconName: String { toolbarIcon }
}
