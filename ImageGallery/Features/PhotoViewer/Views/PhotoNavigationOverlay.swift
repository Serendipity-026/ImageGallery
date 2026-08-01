//
//  PhotoNavigationOverlay.swift
//  ImageGallery
//
//  Compact, hover-revealed chevrons for photo-to-photo navigation.
//

import SwiftUI

/// 左右 chevron overlay
/// HStack: 左 chevron (disabled = !canPrev) + Spacer + 右 chevron (disabled = !canNext)
struct PhotoNavigationOverlay: View {
    @Bindable var viewModel: PhotoDetailViewModel
    let onPrev: () -> Void
    let onNext: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack {
            if viewModel.canPrev {
                chevronButton(
                    systemName: IconNames.chevronLeft,
                    isHovered: viewModel.isHoveringLeft,
                    accessibilityIdentifier: "viewerPreviousPhoto",
                    action: onPrev
                )
                .accessibilityLabel(Copy.a11yImmersivePrevHint)
                .accessibilityHint(Copy.a11yImmersivePrevHint)
            } else {
                navigationPlaceholder
            }

            Spacer()

            if viewModel.canNext {
                chevronButton(
                    systemName: IconNames.chevronRight,
                    isHovered: viewModel.isHoveringRight,
                    accessibilityIdentifier: "viewerNextPhoto",
                    action: onNext
                )
                .accessibilityLabel(Copy.a11yImmersiveNextHint)
                .accessibilityHint(Copy.a11yImmersiveNextHint)
            } else {
                navigationPlaceholder
            }
        }
        .padding(.horizontal, Spacing.xxl)
        .onChange(of: viewModel.canPrev) { _, canNavigate in
            if !canNavigate { viewModel.isHoveringLeft = false }
        }
        .onChange(of: viewModel.canNext) { _, canNavigate in
            if !canNavigate { viewModel.isHoveringRight = false }
        }
    }

    private var navigationPlaceholder: some View {
        Color.clear
            .frame(
                width: PhotoNavigationOverlayMetrics.controlSize,
                height: PhotoNavigationOverlayMetrics.controlSize
            )
            .accessibilityHidden(true)
    }

    /// Idle presentation is only a quiet chevron. Material and shadow appear
    /// on hover so navigation remains discoverable without covering the photo.
    @ViewBuilder
    private func chevronButton(
        systemName: String,
        isHovered: Bool,
        accessibilityIdentifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: PhotoNavigationOverlayMetrics.iconSize, weight: .semibold))
                .foregroundStyle(.white.opacity(isHovered ? 1 : 0.72))
                .frame(
                    width: PhotoNavigationOverlayMetrics.controlSize,
                    height: PhotoNavigationOverlayMetrics.controlSize
                )
                .background(
                    Circle()
                        .fill(.thinMaterial)
                        .environment(\.colorScheme, .dark)
                        .opacity(isHovered ? 1 : 0)
                )
                .contentShape(Circle())
                .shadow(
                    color: Elevation.dragging.color.opacity(isHovered ? 1 : 0),
                    radius: isHovered ? 4 : 0,
                    x: 0,
                    y: 1
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityIdentifier)
        .onHover { hovering in
            if systemName == IconNames.chevronLeft {
                viewModel.isHoveringLeft = hovering
            } else if systemName == IconNames.chevronRight {
                viewModel.isHoveringRight = hovering
            }
        }
        .animation(
            Animations.resolved(Animations.hoverFeedback, reduceMotion: reduceMotion),
            value: isHovered
        )
    }
}

nonisolated enum PhotoNavigationOverlayMetrics {
    static let controlSize: CGFloat = 36
    static let iconSize: CGFloat = 13
}
