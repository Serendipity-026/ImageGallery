//
//  SettingsView+Components+Radio.swift
//  ImageGallery
//
//  V6.151.2: 抽 SettingsView+Components PhotosRadioOption → 独立 file
//    struct PhotosRadioOption<Trailing: View>: View (L23-L80, 58 行)
//      - V6.43 起点: Photos 风格 radio option — 单选选项 (radio 圆圈 + title + description + trailing control)
//      - 圆圈 + label, **indented +32pt** from group (跟截图 iCloud 行的 visual hierarchy 一致)
//      - trailing control 在 right (Switch / Checkmark 等)
//    之前在 SettingsView+Components.swift (跟 4 struct View 同 file, V6.151.1 抽走 PhotosSettingRow 后剩 225 行)
//    抽出理由: 4 struct 独立跨 file 抽 — 跟 V6.150 MainSplitToolbar 4 type 范式一致
//    范式: struct View 跨 file 抽 (跟 V6.151.1 范式一致)
//    0 业务改动, PhotosRadioOption 跨 file 可见
//
//  关联字段:
//    - PhotosSettingRadios (主 file, V6.151.5 续抽) — PhotosRadioOption 配对使用, VStack 多 radio 选项
//    - SettingsView (Views/Settings) — multiple section 用 PhotosRadioOption 配 binding
//    - Typography (Design tokens) — title font / description font
//

import SwiftUI

struct PhotosRadioOption<Trailing: View>: View {
    let title: String
    let description: String?
    let isSelected: Bool
    let onTap: () -> Void
    @ViewBuilder let trailing: (() -> Trailing)?
    // V6.58 (audit P1.6 follow-up): @State 提到 struct 字段
    @State private var isHovered = false

    init(
        title: String,
        description: String? = nil,
        isSelected: Bool,
        onTap: @escaping () -> Void,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }
    ) {
        self.title = title
        self.description = description
        self.isSelected = isSelected
        self.onTap = onTap
        self.trailing = trailing
    }

    var body: some View {
        // V6.45: hover state — radio option 在鼠标悬停时背景微微变深
        //   Photos 真版 feedback: hover 给用户"可点"暗示, 不像 click 按钮那么重
        return Button(action: onTap) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                Image(systemName: isSelected ? IconNames.circleInsetFilled : "circle")
                    .font(Typography.subheadline)
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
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
                if let trailing {
                    trailing()
                }
            }
            .padding(.horizontal, Spacing.xs)
            .padding(.vertical, Spacing.xxs)
            .background(
                isHovered && !isSelected ? Surface.hover : .clear,
                in: RoundedRectangle(cornerRadius: Radius.sm)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
