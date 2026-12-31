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
                .foregroundStyle(Surface.textPrimary)
                // A numeric roll is useful position feedback in the default
                // presentation, but remains motion. Disable the transition
                // itself (rather than only its surrounding animation) when
                // the system requests reduced motion.
                .contentTransition(reduceMotion ? .identity : .numericText())
                .animation(
                    Animations.resolved(Animations.selectionFeedback, reduceMotion: reduceMotion),
                    value: currentIndex
                )
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .viewerChromeCapsuleSurface()
        .opacity(isVisible ? 1 : 0)
        .accessibilityHidden(!isVisible)
        .accessibilityLabel(
            Copy.Accessibility.a11yViewerCurrentPosition(current: currentIndex + 1, total: total)
        )
        .animation(
            Animations.resolved(Animations.chromeVisibility, reduceMotion: reduceMotion),
            value: isVisible
        )
        // The counter is contextual feedback, never an action. Let bottom
        // canvas gestures and the filmstrip retain their native hit targets
        // even while the current position is briefly visible.
        .allowsHitTesting(false)
    }
}
