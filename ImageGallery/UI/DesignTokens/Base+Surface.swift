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
    /// Window chrome: the native window background used by the toolbar and as
    /// the sidebar base. Content must always read as a layer below this.
    static let canvas = Color(NSColor.windowBackgroundColor)
    /// Shared content canvas for every library surface (grid, list, overviews,
    /// duplicate review, empty state) and every viewer (image, PDF, document).
    ///
    /// One matte keeps the toolbar visibly above the content in every mode.
    /// Do not derive this from underPageBackgroundColor: on macOS 27 that
    /// color sits within a few percent of windowBackgroundColor
    /// (dark 0.157 vs 0.118, light 0.965 vs 1.0), so it no longer reads as a
    /// separate surface from the window toolbar, and its elevation even flips
    /// between appearances.
    static let contentCanvas = Color(nsColor: ContentCanvasPalette.dynamicColor)
    /// AppKit bridge for the same content canvas (for example PDFView).
    static let contentCanvasNSColor = ContentCanvasPalette.dynamicColor
    static let panel = Color(NSColor.controlBackgroundColor)
    static let elevated = Color(NSColor.controlBackgroundColor)

    // ─── 交互态 ───
    /// hover 时的微妙高亮（两种模式下都自然）
    /// macOS 原生 hover 高亮约 0.06–0.08 opacity——0.04 太微妙，提升可见度
    static let hover = Color.primary.opacity(0.06)
    /// Light mode 选中态, 使用克制 accent tint, 避免抢图视觉主导.
    static let selectedLight = Color.accentColor.opacity(0.10)
    /// Dark mode 选中态, 比 light mode 略强以适配暗色背景.
    static let selectedDark = Color.accentColor.opacity(0.18)
    /// 选中态, 调用方传 environment(\.colorScheme) 拿到的 ColorScheme.
    static func selected(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? selectedDark : selectedLight
    }
    /// Light mode 多选/强选中态, 比普通选中态略强.
    static let selectedStrongLight = Color.accentColor.opacity(0.13)
    /// Dark mode 多选/强选中态.
    static let selectedStrongDark = Color.accentColor.opacity(0.20)
    /// 多选/强选中态, 调用方传 environment(\.colorScheme) 拿到的 ColorScheme.
    static func selectedStrong(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? selectedStrongDark : selectedStrongLight
    }
    /// Drop target 强 accent 背景, 表达即将落入的 drag 状态.
    static let dropTargetLight = Color.accentColor.opacity(0.28)
    static let dropTargetDark = Color.accentColor.opacity(0.32)
    static func dropTarget(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? dropTargetDark : dropTargetLight
    }

    // ─── 分隔线 ───
    // ─── 文本层级 ───
    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    /// 用 NSColor.tertiaryLabelColor 替代 secondary.opacity(0.7)——系统色自动适配暗色
    static let textTertiary = Color(nsColor: .tertiaryLabelColor)

    // ─── 状态色 ───
    // System semantic colors adapt to Increase Contrast / appearance; fixed
    // palette values (.yellow/.red/.orange) do not. Keep the semantic names
    // so call sites stay stable while the resolved color follows the system.
    static let destructive = Color(nsColor: .systemRed)
    /// Error/status tint. Same system source as `destructive`, but kept as a
    /// separate semantic token so feedback states can diverge from buttons.
    static let error = Color(nsColor: .systemRed)
    /// Success/status tint for import results and completion feedback.
    static let success = Color(nsColor: .systemGreen)
    // 警告色: 回收站 badge / drop target 高亮 / 待人工处理的问题.
    static let warningOrange = Color(nsColor: .systemOrange)
    /// 评分已点亮色 (rating stars 实心)
    static let ratingFilled = Color(nsColor: .systemYellow)
    /// 评分未点亮色 (rating stars 空心).
    static let ratingUnfilledLight = Color.secondary.opacity(0.5)
    static let ratingUnfilledDark = Color.secondary.opacity(0.65)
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
