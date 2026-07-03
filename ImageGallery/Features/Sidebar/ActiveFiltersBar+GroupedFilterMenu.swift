//
//  ActiveFiltersBar+GroupedFilterMenu.swift
//  ImageGallery
//
//  V6.165.1: 从 ActiveFiltersBar.swift 抽 groupedFilterMenu (L116-L151, 36 行) 到独立 file.
//  业务边界: 同类合并 chip 容器 (folder / tag 数量爆时合并) — 5+ folder → 1 个 "folder · 5" Menu.
//  Photos 风格紧凑化, 节省横向 ~200pt.
//
//  V5.61-2 引入, V6.52 改 .quaternary 容器色, V4.56.0 渐出过渡.
//

import SwiftUI

extension ActiveFiltersBar {
    /// V5.61-2: 同类合并 chip——外部显示 "icon label · count", 点击 Menu 展开各 item
    ///   - macOS Menu 自动渲染 popup (类似 right-click menu)——比 popover 紧凑
    ///   - 内嵌 Button 列表——点击单项触发 onTap callback
    @ViewBuilder
    func groupedFilterMenu<Content: View>(
        icon: String,
        count: Int,
        label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        Menu {
            content()
        } label: {
            HStack(spacing: Spacing.xs) {
                Image(systemName: icon)
                    .font(Typography.caption2)
                Text(Copy.activeFilterChip(label: label, count: count))
                    .font(Typography.caption)
                // V5.61-2: chevron 暗示"可展开"——macOS 标准 Menu 视觉
                Image(systemName: IconNames.chevronDown)
                    .font(Typography.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xs)
            // V6.52 (design polish): .quaternary 容器色 — 跟单 chip 的 accent 实色区分
            //   视觉: 单 chip = "已激活", grouped menu = "容器 (可展开)"
            //   Photos 真版 .quaternary 是 popover/segmented container 标准
            //   之前用 Color.accentColor.opacity(0.15) 跟单 chip 同色 — 视觉"都是已激活"失分层
            .background(.quaternary, in: Capsule())
        }
        .menuStyle(.borderlessButton)  // V5.61-2: 去掉 Menu 默认边框, 视觉与 chip 一致
        .menuIndicator(.hidden)  // V5.61-2: 隐藏默认 chevron (我们手动加了)
        // V4.56.0: 渐出过渡——filterState 变化时 chip 从 ForEach 移除触发
        .transition(.scale(scale: 0.8).combined(with: .opacity))
    }
}
