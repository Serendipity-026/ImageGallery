//
//  SettingsView+Section.swift
//  ImageGallery
//
//  Settings 通用 section 容器。
//
//  关联字段:
//    - SettingsMetrics.titleSubtitleGap — footer 文字间距
//    - Surface.textSecondary (DesignTokens) — subtitle 颜色
//    - Typography.body / .caption (DesignTokens) — section title / subtitle 字体
//    - SettingsView+Components.swift — 用 SettingsSection 容器
//    - SettingsView+General.swift / +Library.swift / +Advanced.swift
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
