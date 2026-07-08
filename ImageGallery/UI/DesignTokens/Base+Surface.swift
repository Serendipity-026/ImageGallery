//
//  Base+Surface.swift
//  DesignTokens
//
//  V6.162.3: 抽 enum Surface → 独立 file (V6.162 最大段 99 行)
//    - V3.1 NEW Photos.app 风格语义化表面色
//    - 用 NSColor 系统色 + primary.opacity (自动适配浅色/暗色)
//    - 透明度数字小 (0.04-0.16) 让 UI 安静地"退后"
//    - 段: 画布 (canvas/panel/raised) + 文字 (textPrimary/Secondary/Tertiary) +
//      背景 (hover/selected) + 边框 (separator/cardBorder) + 卡片 (cardBackground) +
//      工具栏 + colorScheme-aware rating color (V6.54) + toast background
//    - 跟 V6.154 Visual / V6.162.1 Spacing 范式一致: 顶层 enum 整块抽到独立 file
//    - 主 file 176 → 83 (-93 行, -53%)
//    - 业务 0 改动, 引用方 Surface.canvas / Surface.textPrimary 等不变
//

import SwiftUI
import AppKit

// MARK: - 表面色（V3.1 NEW：Photos.app 风格语义化）
//
// 设计原则：
// - 用 NSColor 系统色，自动适配浅色/暗色
// - 用 primary.opacity 而非 gray.opacity，让文字/分隔线在两种模式下都自然
// - 透明度数字小（0.04-0.16），让 UI 安静地"退后"

enum Surface {
    // ─── 画布层级（从底到顶） ───
    static let canvas = Color(NSColor.windowBackgroundColor)
    static let panel = Color(NSColor.controlBackgroundColor)
    static let elevated = Color(NSColor.controlBackgroundColor)

    // ─── 交互态 ───
    /// hover 时的微妙高亮（两种模式下都自然）
    /// macOS 原生 hover 高亮约 0.06–0.08 opacity——0.04 太微妙，提升可见度
    static let hover = Color.primary.opacity(0.06)
    /// V6.P1.2 (Phase 1 缩略图打磨, 2026-07-07): selectedLight 0.15 → 0.10, selectedDark 0.22 → 0.18
    ///   之前 V6.32.1: 0.15 / 0.22 偏重 — 选中 cell accent tint 抢图视觉主导
    ///   macOS Photos 真版 (Sonoma+) cell 选中态: 0.10 / 0.18, subtle accent (不抢图)
    ///     - light mode: 0.10 opacity accent tint, cell 视觉仍是图片主导
    ///     - dark mode:  0.18 opacity (略强以适配暗色背景)
    ///   Photos 真版范式: 选中态跟未选中 cell 视觉差异通过"subtle accent + border", 不是强 tint
    ///   0 业务代码改动 (Surface.selected 是 token, 改 1 处全局生效)
    static let selectedLight = Color.accentColor.opacity(0.10)
    /// dark 模式选中态 0.22 → 0.18 — 跟 light 模式 0.10 保持 0.08 差值, 暗色下也克制
    static let selectedDark = Color.accentColor.opacity(0.18)
    /// 选中态 — V6.32.1 加 colorScheme 参数 (light/dark opacity 不同)
    ///   调用方传 environment(\.colorScheme) 拿到的 ColorScheme
    static func selected(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? selectedDark : selectedLight
    }
    /// V6.P1.2: selectedStrongLight 0.18 → 0.13 — 多选态比单选态强 0.03 (Photos 真版)
    ///   之前 V6.32.1: 0.18 / 0.26 偏重 (跟 selected 0.15/0.22 差值仅 0.03-0.04)
    ///   macOS Photos 真版: 多选态跟单选态视觉一致 (同一 accent border + tint), 仅 count badge 区分
    ///   改: selectedStrongLight 0.18 → 0.13, selectedStrongDark 0.26 → 0.20
    ///     - 跟 selected 保持 0.03 差值 (跟原范式一致)
    ///     - 但绝对值降低, cell 视觉不被多选 tint 抢戏
    ///   注: 当前 .multi 不再显示 ✓ checkmark (V6.P1.2 删), 视觉靠 count badge 区分
    static let selectedStrongLight = Color.accentColor.opacity(0.13)
    /// dark mode 多选态 0.26 → 0.20 — 跟 light 模式 0.13 保持 0.07 差值
    static let selectedStrongDark = Color.accentColor.opacity(0.20)
    /// 多选/强选中态 — V6.32.1 加 colorScheme 参数
    static func selectedStrong(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? selectedStrongDark : selectedStrongLight
    }
    /// V6.95.3 (visual V-1.1): drop target 强 accent 背景 — Photos.app drag 高亮风格
    ///   介于 selectedStrong (0.18/0.22) 跟 accentEmphasis (0.6) 之间, 表达"即将落入"
    ///   0.28 light / 0.32 dark — 跟 V3.6.36 旧值 0.28 平滑过渡, 暗色下略增强
    static let dropTargetLight = Color.accentColor.opacity(0.28)
    static let dropTargetDark = Color.accentColor.opacity(0.32)
    static func dropTarget(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? dropTargetDark : dropTargetLight
    }
    /// V6.12: 半饱和 accent——空状态 icon / 拖拽预览描边 (Q12)
    ///   - 0.6 opacity 让 accent 在装饰性场景"说话"但不抢戏
    ///   - 比 selected (0.12) / selectedStrong (0.16) 强得多, 但仍低于 1.0 全饱和
    ///   - 用法: PhotoGridEmptyState iconColor, PhotoThumbnailView 拖拽预览 strokeBorder
    static let accentEmphasis = Color.accentColor.opacity(0.6)

    // ─── 分隔线 ───
    /// V6.95.5 (visual V-3 P2-2): 暗色下可见 — Color.primary.opacity(0.10)
    ///   之前用 NSColor.separatorColor 系统色, 暗色下偏弱 (系统色约 0.06 opacity)
    // ─── 文本层级 ───
    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    /// 用 NSColor.tertiaryLabelColor 替代 secondary.opacity(0.7)——系统色自动适配暗色
    static let textTertiary = Color(nsColor: .tertiaryLabelColor)

    // ─── 状态色 ───
    static let favorite = Color.yellow
    static let destructive = Color.red
    // V6.40 (Polish): 警告色 — 回收站 badge / drop target 高亮
    //   之前散落 Color.orange (PhotoThumbnailView trash badge / SidebarView drop target)
    //   token 化确保暗色下色彩统一 (Photos.app 暗色用稍深橙)
    static let warningOrange = Color.orange
    /// 评分已点亮色 (rating stars 实心)
    ///   之前 DetailView.swift:631 用 Color.yellow 字面量
    ///   favorite 跟 rating 是同一语义 (评分 ≥ 1 = "感兴趣"), 但语义不同 token 命名更清晰
    ///   实际值一样 (都是 Color.yellow), 区分命名便于未来差异化调整
    static let ratingFilled = Color.yellow
    /// V6.54 NEW: 评分未点亮色 (rating stars 空心)
    ///   之前 RatingStarsView.swift:610 写 Color.secondary.opacity(0.5) (light) / 0.65 (dark)
    ///   收口到 token, 跟 ratingFilled 对仗, 未来统一调整 (例如改 .secondary.opacity(0.4) 全局生效)
    static let ratingUnfilledLight = Color.secondary.opacity(0.5)
    static let ratingUnfilledDark = Color.secondary.opacity(0.65)
    /// V6.54 NEW: colorScheme-aware 未点亮色 — 调用方传 environment(\.colorScheme) 拿到的 ColorScheme
    static func ratingUnfilled(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? ratingUnfilledDark : ratingUnfilledLight
    }

    // ─── 卡片 ───
    static let cardBackground = Color(NSColor.controlBackgroundColor)
    // V3.6.14: 暗色下用 NSColor.separatorColor 系统色（自动适配亮/暗）
    static let cardBorder = Color(nsColor: .separatorColor)

    // ─── 工具栏专用（V3.1 Phase 1.5） ───
    /// 工具栏内分组背景（segments、菜单、搜索）
}
