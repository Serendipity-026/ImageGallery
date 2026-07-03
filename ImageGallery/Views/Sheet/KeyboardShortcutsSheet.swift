//
//  KeyboardShortcutsSheet.swift
//  ImageGallery
//
//  V5.60-7: ⌘? cheat sheet——列出 23 个快捷键分 6 类
//    file / edit / view / sidebar / sort / navigation
//  macOS System Settings 风格——HStack[描述 + .frame(maxWidth:.infinity, alignment:.trailing) + kbd style 快捷键]
//
//  触发: ImageGalleryApp CommandGroup(replacing: .help) Button → showShortcutsSheet = true
//

import SwiftUI

struct KeyboardShortcutsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            // V5.60-7: sheet 顶部——标题 + 关闭按钮
            HStack {
                Text(Copy.keyboardShortcutsTitle)  // V6.12.15: 硬编码英文入库
                    .font(Typography.title2)
                Spacer()
                Button(Copy.done) { dismiss() }  // V6.12.15: 硬编码英文入库
                    .keyboardShortcut(.cancelAction)
            }
            .padding(Spacing.lg)
            .background(Surface.panel)

            Divider()

            // V5.60-7: 6 类快捷键 HStack 列表
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    shortcutsSection(
                        title: Copy.shortcutsSectionFile,
                        items: [
                            .init(icon: "square.and.arrow.down", label: Copy.shortcutsImportImage, keys: "⌘O"),
                            .init(icon: IconNames.folderBadgePlus, label: Copy.shortcutsNewFolder, keys: "⌘N"),
                            .init(icon: "square.and.arrow.up", label: Copy.shortcutsExportSelected, keys: "⌘E")
                        ]
                    )
                    shortcutsSection(
                        title: Copy.shortcutsSectionEdit,
                        items: [
                            .init(icon: IconNames.docOnDoc, label: Copy.shortcutsCopyToPasteboard, keys: "⌘C"),
                            .init(icon: IconNames.arrowUturnBackward, label: Copy.shortcutsUndo, keys: "⌘Z"),
                            .init(icon: IconNames.arrowUturnForward, label: Copy.shortcutsRedo, keys: "⌘⇧Z")
                        ]
                    )
                    shortcutsSection(
                        title: Copy.shortcutsSectionView,
                        items: [
                            .init(icon: IconNames.squareGrid2x2, label: Copy.shortcutsViewGrid, keys: "⌥1"),
                            .init(icon: IconNames.listBullet, label: Copy.shortcutsViewList, keys: "⌥2"),
                            .init(icon: "calendar", label: Copy.shortcutsViewTimeline, keys: "⌥3"),
                            .init(icon: "eye", label: Copy.shortcutsQuickLook, keys: "⌘Y"),
                            .init(icon: IconNames.arrowUpLeftArrowDownRight, label: Copy.shortcutsImmersive, keys: "⌘↩")
                        ]
                    )
                    shortcutsSection(
                        title: Copy.shortcutsSectionSidebar,
                        items: [
                            .init(icon: IconNames.sidebarLeading, label: Copy.shortcutsToggleSidebar, keys: "⌘\\"),
                            .init(icon: IconNames.sidebarRight, label: Copy.shortcutsToggleDetail, keys: "⌃⌘D"),
                            .init(icon: IconNames.infoCircle, label: Copy.shortcutsToggleInfo, keys: "⌘I")
                        ]
                    )
                    shortcutsSection(
                        title: Copy.shortcutsSectionSortFilter,
                        items: [
                            .init(icon: IconNames.arrowUpArrowDown, label: Copy.shortcutsToggleSort, keys: "⌘⇧S"),
                            .init(icon: "line.3.horizontal.decrease", label: Copy.shortcutsResetFilter, keys: "⌘R"),
                            .init(icon: "magnifyingglass", label: Copy.shortcutsFocusSearch, keys: "⌘F")
                        ]
                    )
                    shortcutsSection(
                        title: Copy.shortcutsSectionNavigation,
                        items: [
                            .init(icon: IconNames.arrowLeft, label: Copy.shortcutsPrevPhoto, keys: "⌘["),
                            .init(icon: IconNames.arrowRight, label: Copy.shortcutsNextPhoto, keys: "⌘]"),
                            .init(icon: IconNames.plusMagnifyingglass, label: Copy.shortcutsZoomIn, keys: "⌘+"),
                            .init(icon: IconNames.minusMagnifyingglass, label: Copy.shortcutsZoomOut, keys: "⌘-"),
                            .init(icon: "1.magnifyingglass", label: Copy.shortcutsResetZoom, keys: "⌘0"),
                            .init(icon: "gearshape", label: Copy.shortcutsOpenSettings, keys: "⌘,")
                        ]
                    )
                }
                .padding(Spacing.xl)
            }
        }
        .frame(width: 540, height: 480)
        .accessibilityLabel("键盘快捷键")
    }

    /// V5.60-7: 单个 section——title + 列表
    @ViewBuilder
    private func shortcutsSection(title: String, items: [ShortcutItem]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(title)
                .font(Typography.headline)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ForEach(items) { item in
                    ShortcutRow(item: item)
                }
            }
        }
    }
}

/// V5.60-7: 单行快捷键——icon + label + keys (右侧)
private struct ShortcutItem: Identifiable {
    let id = UUID()
    let icon: String
    let label: String
    let keys: String
}

private struct ShortcutRow: View {
    let item: ShortcutItem

    var body: some View {
        HStack {
            Image(systemName: item.icon)
                .frame(width: 20)
                .foregroundStyle(.secondary)
            Text(item.label)
                .font(Typography.body)
            Spacer()
            // V5.60-7: 快捷键显示——单格 monospace Text 模拟 kbd
            // V6.95.23 (V-6 P1 T9): 改芯片描边——1pt secondary.opacity(0.3) 边 + quaternary.opacity(0.2) 填
            //   之前 .quaternary.opacity(0.5) 纯填充跟 macOS Sonoma+ System Settings 风格对比露馅
            //   描边让'芯片'感更明确, 跟 Photos 真版 keyboard hints 一致
            //   padding 保留 (horizontal Spacing.sm + vertical 2), 圆角 Radius.xs 不动
            Text(item.keys)
                .font(Typography.captionMono)
                .foregroundStyle(.secondary)
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xxs)
                .background(
                    RoundedRectangle(cornerRadius: Radius.xs)
                        .fill(.quaternary.opacity(0.2))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.xs)
                        .stroke(.secondary.opacity(0.3), lineWidth: 1)
                )
        }
    }
}
