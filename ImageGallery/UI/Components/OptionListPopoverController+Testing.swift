//
//  OptionListPopoverController+Testing.swift
//  ImageGallery
//
//  V6.158.2: 抽 extension V5.97 测试 hook → 独立 file
//    - V5.97 测试用 hook: row 视觉状态快照 (单一 row + 所有 row)
//      struct RowState + rowState(at:) + allRowStates()
//    - 锁住 invariant: 切换 currentItem 后, 4 个视觉 (✓/bg/icon tint) 立即同步
//    - 跟 V6.156 / V6.157 / V6.158.1 范式一致: 顶层 extension 整块抽到独立 file
//    - 主 file 236 → 211 (-25 行, -11%)
//    - 业务 0 改动, 测试可继续访问 .rowState / .allRowStates
//

import AppKit

// MARK: - V5.97: 测试 hook——返回 row 视觉状态快照
extension OptionListPopoverController {
    /// V5.97: 测试用——单一 row 的视觉状态
    ///   锁住 invariant: 切换 currentItem 后, 4 个视觉 (✓/bg/icon tint) 立即同步
    // swift6-mode-scan: ignore sendable_struct_missing 测试用 — 持 generic T (类型由 OptionListPopoverController 推, 跨域测试仅内 file 用, 不需要 Sendable)
    struct RowState {
        let item: T
        let isCheckmarkHidden: Bool
        let hasSelectionBackground: Bool
        let iconTintIsAccent: Bool
    }

    /// V5.97: 测试用——返回当前所有 row 的视觉状态
    ///   内部访问 private OptionItemView<T>——同文件 cast 安全
    var _rowStatesForTesting: [RowState] {
        stackView.arrangedSubviews.compactMap { row -> RowState? in
            guard let typed = row as? OptionItemView<T> else { return nil }
            return RowState(
                item: typed.item,
                isCheckmarkHidden: typed.checkmarkView?.isHidden ?? true,
                hasSelectionBackground: typed.selectionBackgroundLayer?.backgroundColor != nil,
                iconTintIsAccent: typed.iconView?.contentTintColor == .controlAccentColor
            )
        }
    }
}
