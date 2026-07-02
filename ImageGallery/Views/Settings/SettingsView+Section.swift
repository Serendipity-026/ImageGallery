//
//  SettingsView+Section.swift
//  ImageGallery
//
//  V6.140.2: 抽 SettingsSection struct → SettingsView+Section.swift
//    抽 1 段 (L235-L285, 51 行) — Settings 通用 section 容器
//    跟 V6.137 + V6.139 主 file 收口范式一致 — 抽 struct View 段到独立 file
//    0 业务逻辑改动, 0 调用方变化 (SettingsSection 公开 API 不变, call site 兼容)
//
//  关联字段:
//    - SettingsMetrics.titleSubtitleGap (SettingsView+Types.swift V6.140.1 抽) — section header 跟 Form 间距
//    - Surface.textSecondary (DesignTokens) — subtitle 颜色
//    - Typography.body / .caption (DesignTokens) — section title / subtitle 字体
//    - SettingsView+Components.swift (V6.140 之前已抽) — 用 SettingsSection 容器
//    - SettingsView+General.swift / +Appearance+About+AccentSwatch.swift / +Library+Language.swift
//      — 全部用 SettingsSection 容器
//

import Foundation
import SwiftUI

struct SettingsSection<Content: View>: View {
    let title: String
    let subtitle: String?
    @ViewBuilder let content: () -> Content

    init(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content
    }

    var body: some View {
        // V6.92.2: VStack spacing Spacing.md (12pt) → Spacing.lg (16pt)
        //   section header 跟 Form 间距 12pt 偏紧, 跟 macOS Sonoma+ System Settings 真版 16-20pt 接近
        //   改 16pt 让 section header 跟 Form 视觉分组更清晰, 跟真版一致
        VStack(alignment: .leading, spacing: Spacing.lg) {
            VStack(alignment: .leading, spacing: SettingsMetrics.titleSubtitleGap) {
                // V6.92.1: section header 颜色克制 — accentColor → .primary
                //   V6.91.1 改 accentColor 跟 segmented 选中色统一 — 但 macOS 真版 System Settings
                //   section header 用 .primary (跟 row title 同色), 不用 accent
                //   改 .primary 让 section header 跟 PhotosSettingRadios.title (.primary) 颜色统一
                //   视觉更克制 (跟真版一致)
                Text(title)
                    .font(Typography.body)
                    .foregroundStyle(.primary)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(Typography.caption)
                        .foregroundStyle(Surface.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // V6.86.1: macOS 14+ SwiftUI 原生 Form + GroupBox
            //   原手写 VStack + Color(nsColor: .controlBackgroundColor) + RoundedRectangle(8pt)
            //   改后 Form 自动用 Sonoma+ grouped 圆角 12pt + Material-based 背景
            //   跟 macOS Sonoma+ System Settings 真版容器像素级一致
            //   (Photos Preferences / System Settings / Xcode Preferences 都是 Form + GroupBox 模式)
            Form {
                GroupBox {
                    content()
                }
            }
            .formStyle(.grouped)  // macOS 14+ explicit grouped, 跟 Sonoma+ System Settings 一致
        }
    }
}

