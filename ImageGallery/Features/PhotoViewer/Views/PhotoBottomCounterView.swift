//
//  PhotoBottomCounterView.swift
//  ImageGallery
//
//  Bottom "3 / 47" progress chip for the large-photo viewer.
//

import SwiftUI

/// 底部 "3 / 47" 进度 chip
/// 视觉: capsule pill + 索引 + 进度文字
/// 显隐: 默认隐藏, 鼠标靠底部淡入
struct PhotoBottomCounterView: View {
    let currentIndex: Int
    let total: Int
    let isVisible: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Spacing.xs) {
            Text("\(currentIndex + 1) / \(total)")
                .font(Typography.chromeIndex)
                .foregroundStyle(.white)
                .contentTransition(.numericText())
                .animation(
                    Animations.resolved(Animations.selectionFeedback, reduceMotion: reduceMotion),
                    value: currentIndex
                )
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .background(.thinMaterial, in: Capsule())
        .opacity(isVisible ? 1 : 0)
        .animation(
            Animations.resolved(Animations.chromeVisibility, reduceMotion: reduceMotion),
            value: isVisible
        )
        .allowsHitTesting(isVisible)  // 隐藏时不让 hit test 拦截事件
    }
}
