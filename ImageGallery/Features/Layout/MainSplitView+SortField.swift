//
//  MainSplitView+SortField.swift
//  ImageGallery
//
//  MainSplitView sortFieldRow helper (sort popover item — Label + active 选中态)
//  V6.96.42.1 (UI refactor): 从 MainSplitView.swift 抽出 — 1 抽 18 行 (1-indexed 416-433)
//
//  抽走段:
//   - V6.80 注释 (暂不引入 toolbarBackground API — 跟 sortFieldRow 无关, 误置)
//   - V6.154 注释 (private → internal — FilterToolbar extension 跨 file 调)
//   - sortFieldRow (16 行): HStack Label + spacer + direction Text + 选中态 background
//
//  范式: 跟 V6.96.40 抽 DetailRatingPickerRow / V6.96.42 抽 dropOverlay 范式一致
//   - private func → func (跨 extension file internal, FilterToolbar.swift L107/121/135 调)
//   - 0 业务逻辑改动 (sort popover 视觉/行为 0 改)
//
//  V6.80: 暂不引入 toolbarBackground API (跟 sortFieldRow 无关, 误置注释跟随)
//  V6.95.32: 4pt → Radius.xs (V6.63 P5.2 已加 token) 选中态背景层圆角
//  V6.154: private → internal — FilterToolbar extension 跨 file 调 (V6.143 抽 file 漏)
//

import SwiftUI

extension MainSplitView {
    // V6.80: 暂不引入 toolbarBackground API — SDK 签名未实测验证, 后续 V6.81+ 实施
    // V6.154: private → internal — FilterToolbar extension 跨 file 调 (V6.143 抽 file 漏)
    func sortFieldRow(icon: String, name: String, isActive: Bool, direction: String?) -> some View {
        HStack {
            Label(name, systemImage: icon).font(Typography.body).foregroundStyle(isActive ? .primary : .secondary)
            Spacer()
            if let dir = direction {
                Text(dir).font(Typography.caption).foregroundStyle(.secondary)
            }
        }
// V6.229 audit mark: padding 10 字面量保留 — SortField 特殊 chip 尺寸, 跟 Photos 真版一致
        .padding(.horizontal, 10).padding(.vertical, Spacing.xsPlus)
        .background(isActive ? Surface.selected(for: colorScheme) : Color.clear)
        // V6.95.32 (polish P1-2 残部): 4pt → Radius.xs (V6.63 P5.2 已加 token)
        //   sortFieldRow 选中态背景层圆角, 跟 viewMode popover item 同族
        //   macOS sort menu 选中态 4pt 是 NSMenuItem 内置范式
        .cornerRadius(Radius.xs)
        .contentShape(Rectangle())
    }
}
