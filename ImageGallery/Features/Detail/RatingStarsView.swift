//
//  RatingStarsView.swift
//  ImageGallery
//
//  V5.11: 5 颗 ⭐ 点选条私有组件——macOS Photos 风格 hover 预览
//    - 5 颗 22pt medium weight ⭐ 横向排列
//    - hover 预览: @State 追踪鼠标位置——hover 到的星也显示填充（预览）— macOS Photos 同款
//    - 视觉:
//      - 实心 N 颗 (systemYellow) = max(rating, hoverRating) 之内的星
//      - 空心 (5-N) 颗 = Color.secondary.opacity(0.5)——比 V5.8 浅，更不抢眼
//    - 点击: 切换 rating——同星再点归 0（清除）
//    - 性能: @State 局部，hoverRating 变化只触发本 view 重绘
//
//  V6.115 (R-15a follow-up): 从 DetailView.swift 抽 RatingStarsView 独立 file
//   抽完后 DetailView.swift 788 → 627 行, sub-struct 集中到 Views/Detail/
//   (跟 R-1 Views/ 子目录化 + R-2 MainSplitToolbar 同 pattern, 0 业务逻辑改动)
//   access control: private struct RatingStarsView -> internal (默认, 跨 file 可见)
//
//  V6.150 (UI refactor 8/?): 修 Xcode "Type annotation missing in pattern" L23:45 编译错
//   原 file 缺 `import SwiftUI` (其他 file 走 module 隐式 import OK, RatingStarsView 在 Xcode 增量
//   编译时偶发解析失败, 跟 V6.150 ContentView+Sheets.swift 修 2 symbol 漏带 同 pattern)
//   + 加显式 type annotation ColorScheme (EnvironmentValues.colorScheme 在 macOS SDK 是非 optional)
//   + 修 L14-19 V6.115 注释块错放 struct 中间 + L64-65 残留 // 标签 chip 注释 (前次编辑漏清)
//   + 修 L60 `}` 缩进 0 (应 4) — 视觉清晰, 不影响 parse
//   0 业务逻辑改动, 0 视觉/行为变化
//  V6.156 (UI refactor 12/?): 撤 V6.150 误改 ColorScheme? → ColorScheme
//   V6.150 注释错引 iOS 14.5 历史 (iOS 当时改 optional), macOS SDK 一直 ColorScheme (非 optional)
//   Xcode 26.5 SDK 报 "cannot convert KeyPath<EnvironmentValues, ColorScheme> to ColorScheme?"
//   修: 删 `?` 标, 删 `?? .light` fallback (现 ColorScheme 非 optional, 必有值)
//   0 业务逻辑改动, 0 视觉/行为变化
//

import SwiftUI

struct RatingStarsView: View {
    let rating: Int
    let onSet: (Int) -> Void

    @State private var hoverRating: Int = 0
    // V6.32.2: 暗色模式感知 — unfilled star opacity
    // V6.150: 显式标 ColorScheme — 跟 EnvironmentValues.colorScheme 类型对齐
    // V6.156: 撤 V6.150 误改 ColorScheme? (iOS 14.5+ 历史) — macOS SDK 一直是非 optional
    @Environment(\.colorScheme) private var colorScheme: ColorScheme

    /// V6.32.2: 暗色下 unfilled star 用 0.65 (跟 filled yellow 形成对比)
    /// 浅色 0.5 (跟 Color.secondary 拉开)
    /// V6.54: 改走 Surface.ratingUnfilled(for: colorScheme) token — 收口, 跟 ratingFilled 对仗
    /// V6.156: colorScheme 是 ColorScheme (非 optional, V6.150 误改 ColorScheme? 已撤)
    private var unfilledStarColor: Color {
        Surface.ratingUnfilled(for: colorScheme)
    }

    /// 显示的填充范围——max(rating, hoverRating)
    /// hover 时 hoverRating > rating，星星被"推"过去，预览效果
    /// V5.13：抽到 RatingStarsMath.displayedRating 便于纯函数测试
    private var displayedRating: Int {
        RatingStarsMath.displayedRating(current: rating, hover: hoverRating)
    }

    var body: some View {
        HStack(spacing: Spacing.sm) {
            ForEach(1...5, id: \.self) { n in
                Button {
                    // 同星再点归 0（清除）——V5.8 行为不变
                    // V5.13：抽到 RatingStarsMath.nextRating 便于纯函数测试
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
