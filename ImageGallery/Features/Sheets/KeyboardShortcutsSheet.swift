//
//  KeyboardShortcutsSheet.swift
//  ImageGallery
//
//  Keyboard shortcuts cheat sheet.
//    file / edit / view / sidebar / sort / navigation
//  macOS System Settings 风格——HStack[描述 + .frame(maxWidth:.infinity, alignment:.trailing) + kbd style 快捷键]
//
//  触发: ImageGalleryApp CommandGroup(replacing: .help) Button → showShortcutsSheet = true
//

import SwiftUI

struct KeyboardShortcutsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AppFormDialog(title: Copy.Feedback.keyboardShortcutsTitle, width: 540, height: DialogMetrics.maximumHeight) {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                shortcutsSection(
                    title: Copy.Settings.shortcutsSectionFile,
                    items: [
                        .init(icon: "square.and.arrow.down", label: Copy.Settings.shortcutsImportImage, keys: "⌘O"),
                        .init(icon: IconNames.folderBadgePlus, label: Copy.Settings.shortcutsNewFolder, keys: "⇧⌘N"),
                        .init(icon: "square.and.arrow.up", label: Copy.Settings.shortcutsExportSelected, keys: "⌘E")
                    ]
                )
                shortcutsSection(
                    title: Copy.Settings.shortcutsSectionEdit,
                    items: [
                        .init(icon: IconNames.docOnDoc, label: Copy.Settings.shortcutsCopyToPasteboard, keys: "⌘C"),
                        .init(icon: IconNames.arrowUturnBackward, label: Copy.Settings.shortcutsUndo, keys: "⌘Z"),
                        .init(icon: IconNames.arrowUturnForward, label: Copy.Settings.shortcutsRedo, keys: "⌘⇧Z")
                    ]
                )
                shortcutsSection(
                    title: Copy.Settings.shortcutsSectionOrganize,
                    items: [
                        .init(icon: "checkmark.circle", label: Copy.Settings.shortcutsSelectAll, keys: "⌘A"),
                        .init(icon: "xmark.circle", label: Copy.Settings.shortcutsDeselectAll, keys: "Esc"),
                        .init(icon: "star", label: Copy.Settings.shortcutsSetRating, keys: "⌘0–⌘5"),
                        .init(icon: "trash", label: Copy.Settings.shortcutsMoveToRecycleBin, keys: "⌘⌫")
                    ]
                )
                shortcutsSection(
                    title: Copy.Settings.shortcutsSectionView,
                    items: [
                        .init(icon: IconNames.squareGrid2x2, label: Copy.Settings.shortcutsViewGrid, keys: "⌥1"),
                        .init(icon: IconNames.listBullet, label: Copy.Settings.shortcutsViewList, keys: "⌥2"),
                        .init(icon: IconNames.arrowUpLeftArrowDownRight, label: Copy.Settings.shortcutsImmersive, keys: "↩")
                    ]
                )
                shortcutsSection(
                    title: Copy.Settings.shortcutsSectionSidebar,
                    items: [
                        .init(icon: IconNames.sidebarLeading, label: Copy.Settings.shortcutsToggleSidebar, keys: "⌃⌘S"),
                        .init(icon: IconNames.sidebarRight, label: Copy.Settings.shortcutsToggleDetail, keys: "⌃⌘D"),
                        .init(icon: IconNames.infoCircle, label: Copy.Settings.shortcutsToggleInfo, keys: "⌘I")
                    ]
                )
                shortcutsSection(
                    title: Copy.Settings.shortcutsSectionSortFilter,
                    items: [
                        .init(icon: IconNames.arrowUpArrowDown, label: Copy.Settings.shortcutsToggleSort, keys: "⌘⇧S"),
                        .init(icon: "line.3.horizontal.decrease", label: Copy.Settings.shortcutsResetFilter, keys: "⌘R"),
                        .init(icon: "magnifyingglass", label: Copy.Settings.shortcutsFocusSearch, keys: "⌘F")
                    ]
                )
                shortcutsSection(
                    title: Copy.Settings.shortcutsSectionNavigation,
                    items: [
                        .init(icon: IconNames.arrowLeft, label: Copy.Settings.shortcutsPrevPhoto, keys: "← / ⌘["),
                        .init(icon: IconNames.arrowRight, label: Copy.Settings.shortcutsNextPhoto, keys: "→ / ⌘]"),
                        .init(icon: IconNames.plusMagnifyingglass, label: Copy.Settings.shortcutsZoomIn, keys: "⌘+"),
                        .init(icon: IconNames.minusMagnifyingglass, label: Copy.Settings.shortcutsZoomOut, keys: "⌘-"),
                        .init(icon: IconNames.fitWindow, label: Copy.Accessibility.zoomPopoverFit, keys: "⌥⌘0"),
                        .init(icon: "gearshape", label: Copy.Settings.shortcutsOpenSettings, keys: "⌘,")
                    ]
                )
                shortcutsSection(
                    title: String(localized: "videoShortcuts", defaultValue: "音视频播放"),
                    items: [
                        .init(icon: "play.fill", label: String(localized: "videoPlayPause", defaultValue: "播放或暂停"), keys: "Space / K"),
                        .init(icon: "forward.end.fill", label: String(localized: "videoJump", defaultValue: "后退或前进 10 秒"), keys: "J / L"),
                        .init(icon: "speaker.wave.2", label: String(localized: "videoToggleMute", defaultValue: "静音或取消静音"), keys: "M"),
                        .init(icon: "speedometer", label: String(localized: "videoChangeRate", defaultValue: "减速、加速、恢复原速"), keys: "[ / ] / \\")
                    ]
                )
            }
        } actions: {
            Button(Copy.Feedback.done, role: .cancel) { dismiss() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("shortcutsDone")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.Accessibility.a11yKeyboardShortcuts)
    }

    /// 单个 section: title + 列表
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

/// 单行快捷键: icon + label + keys (右侧)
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
                .foregroundStyle(Surface.textSecondary)
                .accessibilityHidden(true)
            Text(item.label)
                .font(Typography.body)
                .lineLimit(2)
                .layoutPriority(1)
            Spacer()
            // 单格 monospace Text 模拟 kbd chip。
            Text(item.keys)
                .font(Typography.captionMono)
                .foregroundStyle(Surface.textSecondary)
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xxs)
                .background(
                    RoundedRectangle(cornerRadius: Radius.xs)
                        .fill(Surface.hover)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.xs)
                        .strokeBorder(Surface.separator, lineWidth: 1)
                )
                .fixedSize(horizontal: true, vertical: false)
        }
        .accessibilityElement(children: .combine)
    }
}
