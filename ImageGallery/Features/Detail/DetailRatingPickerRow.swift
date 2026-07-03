//
//  DetailRatingPickerRow.swift
//  ImageGallery
//
//  V6.96.40 (UI refactor): 从 DetailOperationsCard.swift 抽 DetailRatingPickerRow 独立 file
//   原位置: DetailOperationsCard.swift L47-75 (29 行, 1-indexed)
//   抽走原因:
//     - 跟 DetailOperationsCard 内的删除 button 视觉/职责完全不同
//     - 跨 card 复用潜力 (未来 DetailBigImageCard 底部 caption, QuickLook preview 评分条)
//     - DetailOperationsCard.swift 75 → 46 行, 单一职责 (操作 button 容器)
//   跟 V6.115 R-15a (RatingStarsView / TagChip / FlowLayout) 范式一致 (独立 component → 独立 file)
//
//  V5.11 升级: 5 颗 ⭐ 点选条 macOS Photos 风格
//   - 实心 N 颗 (systemYellow) + 空心 (5-N) 颗 (Color.secondary.opacity(0.5))
//   - hover 预览: 鼠标悬停 N 颗 → 这 N 颗也显示填充 (预览将要设置的评分)
//   - 整体高度增加 6pt: padding(.vertical, 4) → padding(.vertical, 8) — 更舒展
//   - star 字号 22pt medium weight — 比 .title2 略重, 与按钮视觉一致
//   - label 字号 .callout → .caption2 — 更 subtle
//   仿 Photos.app 评分 popover 视觉锤
//
//  0 业务代码改动, 0 视觉/行为变化
//

import SwiftUI

/// 5 颗 ⭐ 点选条 macOS Photos 风格 — 接收当前 rating + onSet 回调
///   之前 DetailOperationsCard.swift 内部 struct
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
        .padding(.vertical, Spacing.sm)
    }
}
