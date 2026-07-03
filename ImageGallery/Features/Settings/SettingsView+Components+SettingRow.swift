//
//  SettingsView+Components+SettingRow.swift
//  ImageGallery
//
//  V6.151.1: 抽 SettingsView+Components PhotosSettingRow → 独立 file
//    struct PhotosSettingRow<Trailing: View>: View (L18-L52, 35 行)
//      - V6.42 起点: Photos 风格 setting row — 单行设置 (title + description + trailing control)
//      - Title 16pt semibold + 11pt secondary description (跟截图 iCloud 行的 visual hierarchy 一致)
//      - trailing control 在 right (Picker / Toggle / Slider)
//    之前在 SettingsView+Components.swift (跟 5 struct View 同 file, 260 行)
//    抽出理由: 5 struct 独立跨 file 抽 — 跟 V6.150 MainSplitToolbar 4 type 范式一致
//    范式: struct View 跨 file 抽 (跟 V6.149 EmptyStateView 范式一致) — struct 抽出含整个 struct { ... } 块
//    0 业务改动, PhotosSettingRow 跨 file 可见
//
//  关联字段:
//    - SettingsView (Views/Settings) — 多个 section 用 PhotosSettingRow 配 Picker / Toggle / Slider
//    - Typography (Design tokens) — title font / description font
//

import SwiftUI

struct PhotosSettingRow<Trailing: View>: View {
    let title: String
    let description: String?
    @ViewBuilder let trailing: () -> Trailing

    init(
        title: String,
        description: String? = nil,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.description = description
        self.trailing = trailing
    }

    var body: some View {
        // V6.42: Photos 风格 — leading 是 title/desc stack, trailing 是 control
        //   Spacer 让 control 推到右侧; baseline alignment 让 control 跟 title 对齐
        HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title)
                    .font(Typography.body)
                    .foregroundStyle(.primary)
                if let description {
                    Text(description)
                        .font(Typography.caption)
                        .foregroundStyle(Surface.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: Spacing.md)
            trailing()
        }
    }
}
