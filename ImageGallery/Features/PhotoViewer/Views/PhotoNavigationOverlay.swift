//
//  PhotoNavigationOverlay.swift
//  ImageGallery
//
//  Large circular chevron buttons for photo-to-photo navigation.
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
                // Keep idle chevrons visible against dark photo backgrounds.
                .opacity(disabled ? 0.15 : (isVisible ? 1.0 : 0.9))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .scaleEffect(isVisible ? 1.05 : 1.0)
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
