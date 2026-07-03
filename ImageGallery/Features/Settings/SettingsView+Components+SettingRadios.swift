//
//  SettingsView+Components+SettingRadios.swift
//  ImageGallery
//
//  V6.151.4: 抽 SettingsView+Components PhotosSettingRadios → 独立 file
//    struct PhotosSettingRadios<T: Hashable>: View (L32-L81, 50 行)
//      - V6.43 起点: Photos 风格 setting with radios — vertical stack of PhotosRadioOption
//      - 用于 settings 有多个选项 (替代 .menu Picker + SettingsSection 嵌套)
//      - 跟截图 iCloud page "iCloud 照片" group label 一样: title + description + 子 radios stacked
//    之前在 SettingsView+Components.swift (跟 2 struct View 同 file, V6.151.3 抽走 PhotosCheckbox 后剩 121 行)
//    抽出理由: 2 struct 独立跨 file 抽 — 跟 V6.150 MainSplitToolbar 4 type 范式一致
//    范式: struct View 跨 file 抽 (跟 V6.151.1-3 范式一致)
//    0 业务改动, PhotosSettingRadios 跨 file 可见
//
//  关联字段:
//    - PhotosRadioOption (+Radio.swift, V6.151.2 抽) — PhotosSettingRadios 内部用 PhotosRadioOption 配对
//    - SettingsView (Views/Settings) — multiple section 用 PhotosSettingRadios 配 binding
//    - Typography (Design tokens) — title font / description font
//

import SwiftUI

struct PhotosSettingRadios<T: Hashable>: View {
    let title: String
    let description: String?
    let options: [T]
    @Binding var selection: T
    let label: (T) -> String
    let optionDescription: (T) -> String?

    init(
        title: String,
        description: String? = nil,
        options: [T],
        selection: Binding<T>,
        label: @escaping (T) -> String,
        optionDescription: @escaping (T) -> String? = { _ in nil }
    ) {
        self.title = title
        self.description = description
        self.options = options
        self._selection = selection
        self.label = label
        self.optionDescription = optionDescription
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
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
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ForEach(options, id: \.self) { option in
                    PhotosRadioOption(
                        title: label(option),
                        description: optionDescription(option),
                        isSelected: selection == option,
                        onTap: { selection = option }
                    )
                }
            }
        }
    }
}
