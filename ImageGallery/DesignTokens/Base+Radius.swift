//
//  Base+Radius.swift
//  DesignTokens
//
//  V6.162.2: 抽 enum Radius → 独立 file
//    - 圆角系统: sm(6) / md(8) / lg(10) / xl(12) / popover(8) / sheet(10) / floating(12)
//    - 跟 V6.154 Visual / V6.162.1 Spacing 范式一致: 顶层 enum 整块抽到独立 file
//    - 主 file 221 → 176 (-45 行, -20%)
//    - 业务 0 改动, 引用方 Radius.sm / Radius.lg / Radius.popover 等不变
//

import SwiftUI

// MARK: - 圆角系统

enum Radius {
    static let sm: CGFloat = 6      // 小：输入框、按钮
    static let md: CGFloat = 8      // 中：卡片
    static let lg: CGFloat = 12     // 大：大卡片、tag chip

    /// V4.4.0 NEW: 缩略图 cell 专用——统一所有缩略图相关圆角
    /// 之前 cell 外层 cornerRadius 6 vs selectionOverlay/加载占位/多选蒙层
    /// 用 Radius.md (8pt) 不一致 → 选中边框 8pt 罩在 6pt cell 上漏 1pt 白边
    /// 现在所有缩略图相关 RoundedRectangle 统一引用 Radius.thumb
    /// V5.27: 6pt → 3pt——macOS Photos / Finder thumbnail 标准
    ///   - 6pt 偏大，让 cell "卡片" 感强 (iOS Photos 风格)
    ///   - 3pt 更 "原生"，不抢图
    ///   - 一处改全局一致：cell image clip / loading shimmer / failure placeholder / selection overlay
    /// V5.28: 3pt → 0pt——严格直角 (Photos.app Library 实际无圆角)
    ///   - macOS Photos.app Library cell 是 0 圆角 (严格直角)
    ///   - V5.26 1.5pt border + V5.27 3pt 圆角都是 Photos 痕迹
    /// V5.39.1: 0pt → 8pt——selection 框正方形 bug 修复 + 统一 square/masonry 圆角
    ///   - 0pt 让 cell/image clip/selection 全部退化为直角正方形
    ///   - 用户反馈"选中图片的框是正方形的, 不是选中整个缩略图"
    ///   - 4pt 圆角在 200pt cell 上太微妙 (2%), 6pt 仍读作"接近正方形"
    ///   - 8pt 圆角: square 模式 1:1 cell 也明显带圆角 (4%), masonry 模式 cell 形状变化时
    ///     圆角视觉一致, 不再有"square 无圆角 / masonry 有圆角"的割裂感
    ///   - 8pt 仍在 macOS Photos / Finder 缩略图圆角范围 (4-8pt) 内
    static let thumb: CGFloat = 8
    /// V6.12: SettingsView About 页 app icon 圆角 (Q13)
    ///   - 48x48 app icon 用 10pt 圆角 (21% 比例) — 比 Radius.lg (12) 略小, 视觉更"紧致"
    ///   - 与 Radius.lg/md 区别: 介于两者之间, 专用于 macOS app icon 风格 (Photos.app 偏好设置风格)
    static let appIcon: CGFloat = 10

    /// V6.63 (P5.2): 微圆角——最小档, 用于 chip / tag / 紧凑边框
    ///   4pt 是 macOS Photos / Finder 缩略图圆角下限 (3-4pt), 视觉上"接近直角但有柔和过渡"
    ///   替换 KeyboardShortcutsSheet / ImmersivePhotoView / OnboardingView 3 处字面量 cornerRadius: 4
    static let xs: CGFloat = 4

    // V6.95.4 (visual V-2.0): 浮层圆角三档 — Photos.app 浮层体系
    //   - popover (8pt): macOS 标准 popover 圆角 (跟 NSPopover 系统一致)
    //   - sheet (10pt): SwiftUI sheet 圆角 (Photos 真版 Settings 用 8-10pt)
    //   - floating (12pt): 浮在主内容上的 chrome (toast / immersive overlay)
    //   之前 cornerRadius: 8/10/12 字面量 12+ 处散落, 改 token 统一
    static let popover: CGFloat = 8
    static let sheet: CGFloat = 10
    static let floating: CGFloat = 12
}
