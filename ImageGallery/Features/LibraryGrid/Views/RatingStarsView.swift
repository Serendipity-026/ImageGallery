//
//  RatingStarsView.swift
//  ImageGallery
//
//  5 颗 ⭐ 点选条——macOS Photos 风格 hover 预览, hover 时预览填充范围, 同星再点归 0.
//

import SwiftUI

struct RatingStarsView: View {
    let rating: Int
    let onSet: (Int) -> Void

    @State private var hoverRating: Int = 0
    // EnvironmentValues.colorScheme 在 macOS SDK 是非 optional, 直接拿
    @Environment(\.colorScheme) private var colorScheme: ColorScheme

    /// 暗色下 unfilled star 用 0.65 (跟 filled yellow 形成对比), 浅色 0.5
    private var unfilledStarColor: Color {
        Surface.ratingUnfilled(for: colorScheme)
    }

    /// 显示的填充范围——max(rating, hoverRating). hover 时 hoverRating > rating, 星星被"推"过去预览
    private var displayedRating: Int {
        RatingStarsMath.displayedRating(current: rating, hover: hoverRating)
    }

    var body: some View {
        HStack(spacing: Spacing.sm) {
            ForEach(1...5, id: \.self) { n in
                Button {
                    // 同星再点归 0（清除）
                    onSet(RatingStarsMath.nextRating(after: n, current: rating))
                } label: {
                    Image(systemName: n <= displayedRating ? IconNames.starFill : "star")
                        .font(Typography.detailCount)
                        .foregroundStyle(n <= displayedRating ? Surface.ratingFilled : unfilledStarColor)
                }
                .buttonStyle(.plain)
                .onHover { isHovered in
                    // 鼠标进入该星 → hoverRating = n（覆盖至 N）
                    // 鼠标离开该星 → hoverRating = 0（恢复 actual rating）
                    hoverRating = isHovered ? n : 0
                }
                .help(n <= rating ? Copy.ratingCurrent(n) : Copy.ratingSetTo(n))
            }
        }
    }
}
