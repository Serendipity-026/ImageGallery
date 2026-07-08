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
//    - SettingsMetrics.titleSubtitleGap (SettingsView+Types.swift V6.140.1 抽) — footer 文字间距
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
        Section {
            content()
        } footer: {
            if let subtitle = subtitle {
                Text(subtitle)
                    .font(Typography.caption)
                    .foregroundStyle(Surface.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
