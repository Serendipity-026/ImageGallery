//
//  PhotoNavigationOverlay.swift
//  ImageGallery
//
//  V6.448 — PhotoDetail 大重构
//  左右 chevron 大圆形翻页按钮
//
//  搬迁来源:
//    - ImmersivePhotoView+Navigation.swift edgeChevronButton (L67-104)
//    - ImmersivePhotoView.swift @State isHoveringLeft / isHoveringRight
//
//  现状 (V6.447 → V6.166.31.3): HStack 左右两端 56pt 圆形 pill, 14pt chevron
//  hover 状态由 viewModel.isHoveringLeft/Right 驱动
//    - V6.166.31 早期: PhotoDetailView 顶层 .overlay { HStack Color.clear.contentShape(Rectangle()).onHover }
//    - V6.166.31.3 改: 直接在 chevronButton 自身 .onHover 改 viewModel state
//      原因: 之前外层 overlay 的 .contentShape(Rectangle()) 拦截 hit test, 底下 Button 收不到点击
//    - PhotoNavigationOverlay 读 viewModel.isHoveringLeft/Right 控制 chevron 视觉反馈 (scale + opacity)
//
//  兼容性保证:
//    - V6.435 P2.17: disabled opacity 0.15 (首末图永久极淡提示)
//    - V6.95.1 follow-up-12: 56pt 圆形 pill + 18pt chevron + Elevation.dragging shadow
//    - V6.95.5: chrome 高光描边 → glassChromeHighlightCircle
//    - V6.95.4: shadow 走 Elevation.dragging token
//

import SwiftUI

/// 左右 chevron overlay
/// HStack: 左 chevron (disabled = !canPrev) + Spacer + 右 chevron (disabled = !canNext)
struct PhotoNavigationOverlay: View {
    @Bindable var viewModel: PhotoDetailViewModel
    let onPrev: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack {
            chevronButton(
                systemName: IconNames.chevronLeft,
                isVisible: viewModel.isHoveringLeft,
                action: onPrev,
                disabled: !viewModel.canPrev
            )
            .accessibilityLabel(Copy.a11yImmersivePrevHint)
            .accessibilityHint(Copy.a11yImmersivePrevHint)

            Spacer()

            chevronButton(
                systemName: IconNames.chevronRight,
                isVisible: viewModel.isHoveringRight,
                action: onNext,
                disabled: !viewModel.canNext
            )
            .accessibilityLabel(Copy.a11yImmersiveNextHint)
            .accessibilityHint(Copy.a11yImmersiveNextHint)
        }
        .padding(.horizontal, Spacing.xxl)
    }

    /// 大圆形翻页按钮
    /// 56pt 圆形 pill + 18pt chevron + hover 高亮
    /// 位置: 大图水平居中, 距屏幕左/右 24pt
    @ViewBuilder
    private func chevronButton(
        systemName: String,
        isVisible: Bool,
        action: @escaping () -> Void,
        disabled: Bool
    ) -> some View {
        Button {
            action()
        } label: {
            Image(systemName: systemName)
                .font(Typography.chromeIslandIcon)
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(
                    Circle()
                        .fill(.thinMaterial)
                        .environment(\.colorScheme, .dark)
                )
                .clipShape(Circle())
                .shadow(color: Elevation.dragging.color, radius: Elevation.dragging.radius, x: 0, y: 2)
                // V6.166.31 (P0 大图页 bug fix, 2026-07-07): 修"按钮在深色背景上看不见"真因
                //   之前: isVisible: false 时 opacity=0.8 + scaleEffect(0.8) → 56pt 圆形 pill
                //         在 Color.black 背景上 .thinMaterial + 0.8 opacity 几乎隐没
                //         用户截图反馈「点击左右导航箭头无反应」= 看不到 → 没点
                //   修: 默认 opacity=0.9 (清晰可见提示"这里能点"), hover 时 1.0 + 1.05 scale
                //         disabled (首/末图) 维持 0.15 (Photos 真版范式)
                .opacity(disabled ? 0.15 : (isVisible ? 1.0 : 0.9))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .scaleEffect(isVisible ? 1.05 : 1.0)
        // V6.166.31.3: hover 反馈搬回 button 自身
        //   真因: V6.166.31 在 PhotoDetailView 顶层加 .overlay { Color.clear.contentShape(Rectangle()).onHover }
        //         Color.clear 默认不接收 hit test, 但 .contentShape(Rectangle()) 显式声明接收
        //         overlay z-order 高于 PhotoNavigationOverlay → 拦截 hit test
        //         + .allowsHitTesting(true) 强化拦截 → 底下 Button 收不到点击
        //   修: 删 PhotoDetailView 的 overlay 块, 在 chevronButton 自身加 .onHover
        //       Button 自身有 hit test region, onHover 不冲突, 视觉反馈完全保留
        .onHover { hovering in
            if systemName == IconNames.chevronLeft {
                viewModel.isHoveringLeft = hovering
            } else if systemName == IconNames.chevronRight {
                viewModel.isHoveringRight = hovering
            }
        }
        .animation(Animations.standard, value: isVisible)
        .animation(Animations.standard, value: disabled)
    }
}
