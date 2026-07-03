//
//  ActiveFiltersBar+ChipAndHelpers.swift
//  ImageGallery
//
//  V6.165.2: 从 ActiveFiltersBar.swift 抽 chip (单 chip 视觉) + folderName/tagName (ID 查找 helper) 到独立 file.
//  业务边界: 跟 +GroupedFilterMenu 并列 — 一个管"单 chip", 一个管"合并 chip 容器".
//  helper 段纯函数, 抽 file 跟 V6.154 / V6.163 范式一致 (private → internal).
//

import SwiftUI

extension ActiveFiltersBar {
    @ViewBuilder
    func chip(icon: String, label: String, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: icon)
                .font(Typography.caption2)
            Text(label)
                .font(Typography.caption)
            Button(action: onRemove) {
                Image(systemName: IconNames.xmarkCircleFill)
                    .font(Typography.caption2)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help(Copy.activeFiltersRemoveFilterTooltip)
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        // V6.52 (design polish): 单 chip 保留 accent.opacity(0.15) — "已激活" 视觉锤
        //   跟 grouped menu 的 .quaternary 容器色形成对比:
        //   - 单 chip = "已激活" (accent 实色暗示激活状态)
        //   - grouped menu = "容器 (可展开)" (.quaternary 暗示中性容器)
        .background(Surface.selected(for: colorScheme))
        .clipShape(Capsule())
        // V4.56.0: chip 渐出过渡——filterState 变化时（chip 从 ForEach 移除）触发
        //   仿 V3.6.38 多选 ✓ 圆点 .transition(.scale.combined(with: .opacity))
        .transition(.scale(scale: 0.8).combined(with: .opacity))
    }

    // MARK: - 名称查找 helper

    func folderName(for id: UUID) -> String? {
        allFolders.first(where: { $0.id == id })?.name
    }
    func tagName(for id: UUID) -> String? {
        allTags.first(where: { $0.id == id })?.name
    }
}
