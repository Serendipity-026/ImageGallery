//
//  OptionListPopoverController+Testing.swift
//  ImageGallery
//
//  Testing hooks for option-list row visual state.
//

import AppKit

// MARK: - Testing Hooks
extension OptionListPopoverController {
    /// Snapshot of one rendered option row.
    // swift6-mode-scan: ignore sendable_struct_missing 测试用 — 持 generic T (类型由 OptionListPopoverController 推, 跨域测试仅内 file 用, 不需要 Sendable)
    struct RowState {
        let item: T
        let isCheckmarkHidden: Bool
        let hasSelectionBackground: Bool
        let iconTintIsAccent: Bool
    }

    /// Returns the visual state for every arranged option row.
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
