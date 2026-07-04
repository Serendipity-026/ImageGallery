//
//  SettingsView+Components+SettingRadios.swift
//  ImageGallery
//
//  V6.304: 重建 PhotosSettingRadios — V6.151.4 抽到独立 file, V6.304 重构被误删, 重建
//   struct PhotosSettingRadios<Option: Hashable & Identifiable, Label: View>: View
//   VStack 多 radio 选项 (title + description + 子 radios)
//

import SwiftUI

struct PhotosSettingRadios<Option: Hashable & Identifiable, Label: View>: View {
    let title: String
    let description: String?
    let options: [Option]
    @Binding var selection: Option
    @ViewBuilder let label: (Option) -> Label
    let optionDescription: (Option) -> String?

    init(
        title: String,
        description: String?,
        options: [Option],
        selection: Binding<Option>,
        @ViewBuilder label: @escaping (Option) -> Label,
        optionDescription: @escaping (Option) -> String? = { _ in nil }
    ) {
        self.title = title
        self.description = description
        self.options = options
        self._selection = selection
        self.label = label
        self.optionDescription = optionDescription
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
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
            VStack(alignment: .leading, spacing: Spacing.sm) {
                ForEach(options) { option in
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                        Image(systemName: selection == option ? "largecircle.fill.circle" : "circle")
                            .foregroundStyle(selection == option ? Color.accentColor : .secondary)
                            .font(.system(size: 16))
                        VStack(alignment: .leading, spacing: 2) {
                            label(option)
                                .font(Typography.body)
                            if let optionDesc = optionDescription(option) {
                                Text(optionDesc)
                                    .font(Typography.caption)
                                    .foregroundStyle(Surface.textSecondary)
                            }
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selection = option
                    }
                }
            }
        }
    }
}
