//
//  DetailOperationsCard.swift
//  ImageGallery
//
//  V6.129 (UI refactor): 从 DetailView.swift 抽 operationsCard computed view
//    跟 V6.115 R-15a (RatingStarsView / TagChip / FlowLayout) 范式一致
//
//  V5.8: 5 颗 ⭐ 点选条 (取代 V5.7 砍掉的"收藏"按钮)
//  V5.7: 砍"收藏"和"在 Finder 中显示"两个按钮
//   只保留"删除"——最关键的危险操作必须显眼
//

import SwiftUI

/// Detail panel operations card: rating picker + delete button
///   之前 DetailView.operationsCard
internal struct DetailOperationsCard: View {
    let onDelete: () -> Void
    @ViewBuilder var ratingRow: () -> DetailRatingPickerRow

    var body: some View {
        DetailCard {
            VStack(spacing: Spacing.md) {
                // V5.8: 5 颗 ⭐ 点选条
                ratingRow()
                // V5.7: 3 按钮 → 1 按钮（删除）——单按钮 fullWidth 占满
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "trash")
                        Text(Copy.delete)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                // V6.123: 删除 button 提示可撤销
                .accessibilityHint(Copy.a11yDeletePhoto)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// V5.11 升级: 5 颗 ⭐ 点选条 macOS Photos 风格
///   - 实心 N 颗 (systemYellow) + 空心 (5-N) 颗 (Color.secondary.opacity(0.5))
///   - hover 预览: 鼠标悬停 N 颗 → 这 N 颗也显示填充（预览将要设置的评分）
///   - 整体高度增加 6pt: padding(.vertical, 4) → padding(.vertical, 8)——更舒展
///   - star 字号 22pt medium weight——比 .title2 略重，与按钮视觉一致
///   - label 字号 .callout → .caption2——更 subtle
///   仿 Photos.app 评分 popover 视觉锤
internal struct DetailRatingPickerRow: View {
    let rating: Int
    let onSet: (Int) -> Void

    var body: some View {
        HStack(spacing: Spacing.sm) {
            RatingStarsView(
                rating: rating,
                onSet: { newRating in
                    onSet(newRating)
                }
            )
            Spacer()
            Text(rating > 0 ? Copy.ratingStars(rating) : Copy.detailNoRating)
                .font(Typography.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
    }
}
