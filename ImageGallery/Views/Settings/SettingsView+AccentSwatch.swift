//
//  SettingsView+AccentSwatch.swift
//  ImageGallery
//
//  V6.155.1: 抽 struct AccentSwatch → 独立 file
//    - Photos 风格 setting row 组件 (强调色 swatch + 文字 label)
//    - 跟 V6.144 Copy 范式一致: 纯 struct View 整块抽到独立 file
//    - 主 file SettingsView+Appearance+About+AccentSwatch.swift 248 → 210 (-38 行, -15%)
//    - 业务 0 改动, 引用方 AccentSwatch(accent:isSelected:onTap:) 不变
//

import SwiftUI

// MARK: - V6.42: Photos 风格 setting row 组件

struct AccentSwatch: View {
    let accent: AccentColor
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: Spacing.xs) {
                ZStack {
                    Circle()
                        .fill(accent.color)
                        .frame(width: LayoutMetrics.buttonMd, height: LayoutMetrics.buttonMd)
                    if isSelected {
                        Image(systemName: IconNames.checkmark)
                            .font(Typography.headline)
                            .foregroundStyle(.white)
                    }
                }
                .overlay {
                    Circle()
                        .stroke(
                            isSelected ? Surface.textPrimary : Surface.cardBorder,
                            lineWidth: isSelected ? 2 : 1
                        )
                }

                Text(accent.displayName)
                    .font(Typography.caption)
                    .foregroundStyle(Surface.textSecondary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
    }
}
