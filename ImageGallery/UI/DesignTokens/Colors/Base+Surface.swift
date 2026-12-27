//
//  Base+Surface.swift
//  DesignTokens
//
//  语义化表面色: canvas, panel, interaction states, text, status, cards.
//

import SwiftUI
import AppKit

// MARK: - 表面色
//
// 设计原则：
// - 用 NSColor 系统色，自动适配浅色/暗色
// - 用 primary.opacity 而非 gray.opacity，让文字/分隔线在两种模式下都自然
// - 透明度数字小（0.04-0.16），让 UI 安静地"退后"

enum Surface {
    // ─── 画布层级（从底到顶） ───
    /// Window chrome used by the toolbar and both sidebars. The exact warm
    /// neutral comes from the product palette, not from the system's adaptive
    /// window background, so the toolbar and navigation panes match in both
    /// appearances.
    static let chrome = Color(nsColor: ChromePalette.dynamicColor)
    /// AppKit bridge for the chrome color (toolbar backgrounds, panels).
    static let chromeNSColor = ChromePalette.dynamicColor
    /// Backwards-compatible name for the chrome surface. New code should use
    /// Surface.chrome; Surface.canvas remains for older toolbar/presentation
    /// call sites that mean "window chrome".
    static let canvas = chrome
    /// Shared content canvas for every library surface (grid, list, overviews,
    /// duplicate review, empty state) and every viewer (image, PDF, document).
    ///
    /// One matte keeps the content pane distinct from the chrome in every
    /// mode. The panel divider carries the edge; the two colors are close by
    /// design.
    static let contentCanvas = Color(nsColor: ContentCanvasPalette.dynamicColor)
    /// AppKit bridge for the same content canvas (for example PDFView).
    static let contentCanvasNSColor = ContentCanvasPalette.dynamicColor
    /// Panel separator between sidebar/chrome and content. System semantic so
    /// it follows Increase Contrast and appearance automatically.
    static let separator = Color(nsColor: .separatorColor)
    static let panel = Color(NSColor.controlBackgroundColor)
    static let elevated = Color(NSColor.controlBackgroundColor)

    // ─── 交互态 ───
    /// hover 时的微妙高亮（两种模式下都自然）
    /// macOS 原生 hover 高亮约 0.06–0.08 opacity——0.04 太微妙，提升可见度
    static let hoverOpacity = 0.06
    static let pressedOpacity = 0.10
    static let hover = Surface.textPrimary.opacity(hoverOpacity)
    static let pressed = Surface.textPrimary.opacity(pressedOpacity)

    static func selectionOpacity(isDark: Bool) -> Double { isDark ? 0.12 : 0.10 }
    /// Light mode 选中态, 使用克制 accent tint, 避免抢图视觉主导.
    static let selectedLight = SidebarAccent.selection.opacity(selectionOpacity(isDark: false))
    /// Dark mode 选中态, 比 light mode 略强以适配暗色背景.
    static let selectedDark = SidebarAccent.selection.opacity(selectionOpacity(isDark: true))
    /// 选中态, 调用方传 environment(\.colorScheme) 拿到的 ColorScheme.
    static func selected(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? selectedDark : selectedLight
    }
    /// Light mode 多选/强选中态, 比普通选中态略强.
    static func choiceOpacity(isDark: Bool) -> Double { isDark ? 0.16 : 0.13 }
    static let selectedStrongLight = SidebarAccent.selection.opacity(choiceOpacity(isDark: false))
    /// Dark mode 多选/强选中态.
    static let selectedStrongDark = SidebarAccent.selection.opacity(choiceOpacity(isDark: true))
    /// 多选/强选中态, 调用方传 environment(\.colorScheme) 拿到的 ColorScheme.
    static func selectedStrong(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? selectedStrongDark : selectedStrongLight
    }
    /// Drop target 强 accent 背景, 表达即将落入的 drag 状态.
    static let dropTargetLight = SidebarAccent.selection.opacity(0.28)
    static let dropTargetDark = SidebarAccent.selection.opacity(0.32)
    static func dropTarget(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? dropTargetDark : dropTargetLight
    }

    // ─── 分隔线 ───
    // ─── 文本层级 ───
    static let textPrimary = InkPalette.primary
    static let textSecondary = InkPalette.secondary
    /// Active toolbar glyphs and selection labels share the same legible,
    /// appearance-aware product ink on neutral chrome and content surfaces.
    static let activeControl = InkPalette.link
    /// Secondary ink with a little more distance; still product-neutral rather
    /// than the system's slightly blue tertiary label color.
    static let textTertiary = InkPalette.secondary.opacity(0.72)

    // ─── 状态色 ───
    // System semantic colors adapt to Increase Contrast / appearance; fixed
    // palette values (.yellow/.red/.orange) do not. Keep the semantic names
    // so call sites stay stable while the resolved color follows the system.
    static let destructive = Color(nsColor: .systemRed)
    /// Deeper warm fill for controls whose labels stay white. The lighter
    /// sidebar accent only reaches 3.73:1 against white in light and 2.96:1 in
    /// dark, so primary buttons and count badges use this fixed fill:
    /// white clears 5.16:1 in both appearances. The sidebar keeps the lighter
    /// brand accent and near-black labels.
    static let controlAccentNSColor = NSColor(
        srgbRed: 0.541,
        green: 0.353,
        blue: 0.235,
        alpha: 1
    )
    /// SwiftUI bridge for `controlAccentNSColor`.
    static let controlAccent = Color(nsColor: controlAccentNSColor)
    /// Compact count badges use an opaque, contrast-checked pair. Keeping the
    /// foreground and background together prevents a lighter accent from being
    /// combined with white text when appearance or user tint changes.
    static let countBadgeBackgroundNSColor = controlAccentNSColor
    static let countBadgeForegroundNSColor = NSColor.white
    static let countBadgeBackground = Color(nsColor: countBadgeBackgroundNSColor)
    static let countBadgeForeground = Color(nsColor: countBadgeForegroundNSColor)
    /// Readable error ink for text and icons. Badges have a separate fill.
    static let error = InkPalette.errorInk
    /// Success/status tint for import results and completion feedback.
    static let success = Color(nsColor: .systemGreen)
    // 警告色: 回收站 badge / drop target 高亮 / 待人工处理的问题.
    static let warningOrange = Color(nsColor: .systemOrange)
    /// 评分已点亮色 (rating stars 实心)
    static let ratingFilled = Color(nsColor: .systemYellow)
    /// 评分未点亮色 (rating stars 空心).
    static let ratingUnfilledLight = Surface.textSecondary.opacity(0.5)
    static let ratingUnfilledDark = Surface.textSecondary.opacity(0.65)
    /// ColorScheme-aware 评分未点亮色.
    static func ratingUnfilled(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? ratingUnfilledDark : ratingUnfilledLight
    }

    // ─── 卡片 ───
    /// 缩略图解码前或失败时的中性占位表面.
    static let thumbnailPlaceholder = Color(nsColor: .quaternaryLabelColor)

    // ─── 工具栏专用 ───
    /// 工具栏内分组背景（segments、菜单、搜索）
}

extension Surface {
    /// Drawer surfaces sit between the window chrome and the content matte.
    @MainActor struct WorkspaceLayer: ShapeStyle {
        private let light: Color
        private let dark: Color
        private let increased: Color

        static var inspector: Self {
            let fill = chrome.mix(with: contentCanvas, by: 0.25)
            return Self(light: fill, dark: fill, increased: chrome)
        }

        static var boundary: Self { line(light: 0.13, dark: 0.16) }
        static var rule: Self { line(light: 0.08, dark: 0.095) }

        private static func line(light: Double, dark: Double) -> Self {
            Self(light: textPrimary.opacity(light), dark: textPrimary.opacity(dark), increased: Surface.separator)
        }

        private let strong = increaseContrastOverride

        nonisolated func resolve(in environment: EnvironmentValues) -> Color {
            if strong || environment.colorSchemeContrast == .increased { return increased }
            return environment.colorScheme == .dark ? dark : light
        }
    }
}
