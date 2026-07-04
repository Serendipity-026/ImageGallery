//
//  SettingsView+Components+SettingRow.swift
//  ImageGallery
//
//  V6.304: 重建 PhotosSettingRow — V6.151.1 抽到独立 file, V6.304 重构被误删, 重建
//   struct PhotosSettingRow<Trailing: View>: View — Photos 风格 setting row
//   关联字段: Typography / Surface / Spacing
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
