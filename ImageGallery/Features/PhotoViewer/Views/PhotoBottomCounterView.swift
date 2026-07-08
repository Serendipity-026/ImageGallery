//
//  PhotoBottomCounterView.swift
//  ImageGallery
//
//  V6.448 — PhotoDetail 大重构
//  底部 "3 / 47" 进度 chip (Q1=A: 默认隐藏 + 鼠标靠底部淡入)
//
//  搬迁来源:
//    - ImmersivePhotoView+Chrome.swift bottomChrome 索引部分
//      (currentIndex / total 索引显示)
//
//  现状 (V6.447): 一直显示 (V6.433 决定)
//  目标 (Q1=A): 默认隐藏 (isBottomVisible = false)
//    - PhotoDetailView 顶层 .onContinuousHover 检测鼠标 Y 坐标
//    - 鼠标距底部 < 80pt 时 → isBottomVisible = true (淡入 0.3s)
//    - 鼠标移开 > 1.5s → isBottomVisible = false (淡出 0.5s)
//    - Q1=A 推翻 V6.433 "浮岛保持显示"
//
//  兼容性保证:
//    - V6.435 P1.9: 数字 numericText 过渡 (contentTransition)
//    - V6.447: V6.437 的 % chip 已挪到 PhotoDetailToolbarView, 此处仅保留 "3 / 47"
//

import SwiftUI

/// 底部 "3 / 47" 进度 chip
/// 视觉: capsule pill + 索引 + 进度文字
/// 显隐: 默认隐藏 (Q1=A), 鼠标靠底部淡入
struct PhotoBottomCounterView: View {
    let currentIndex: Int
    let total: Int
    let isVisible: Bool

    var body: some View {
        HStack(spacing: Spacing.xs) {
            Text("\(currentIndex + 1) / \(total)")
                .font(Typography.chromeIndex)
                .foregroundStyle(.white)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .background(VisualEffectMaterial())
        .clipShape(Capsule())
        .opacity(isVisible ? 1 : 0)
        .animation(Animations.standard, value: isVisible)
        .allowsHitTesting(isVisible)  // 隐藏时不让 hit test 拦截事件
    }
}
