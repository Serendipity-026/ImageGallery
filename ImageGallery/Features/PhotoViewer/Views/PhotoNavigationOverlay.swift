//
//  PhotoNavigationOverlay.swift
//  ImageGallery
//
//  Compact, hover-revealed chevrons for photo-to-photo navigation.
//

import SwiftUI

/// 左右 chevron overlay, anchored to the viewer canvas edges.
struct PhotoNavigationOverlay: View {
    @Bindable var viewModel: PhotoDetailViewModel
    let onPrev: () -> Void
    let onNext: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            if viewModel.canPrev {
                chevronButton(
                    systemName: IconNames.chevronLeft,
                    isHovered: viewModel.isHoveringLeft,
                    accessibilityIdentifier: "viewerPreviousPhoto",
                    action: onPrev
                )
                .accessibilityLabel(Copy.a11yImmersivePrevHint)
                .accessibilityHint(Copy.a11yImmersivePrevHint)
                .position(
                    PhotoNavigationOverlayLayout.controlCenter(
                        isPrevious: true,
                        containerSize: proxy.size
                    )
                )
            }

            if viewModel.canNext {
                chevronButton(
                    systemName: IconNames.chevronRight,
                    isHovered: viewModel.isHoveringRight,
                    accessibilityIdentifier: "viewerNextPhoto",
                    action: onNext
                )
                .accessibilityLabel(Copy.a11yImmersiveNextHint)
                .accessibilityHint(Copy.a11yImmersiveNextHint)
                .position(
                    PhotoNavigationOverlayLayout.controlCenter(
                        isPrevious: false,
                        containerSize: proxy.size
                    )
                )
            }
        }
        .onChange(of: viewModel.canPrev) { _, canNavigate in
            if !canNavigate {
                viewModel.isHoveringLeft = false
            }
        }
        .onChange(of: viewModel.canNext) { _, canNavigate in
            if !canNavigate {
                viewModel.isHoveringRight = false
            }
        }
    }

    /// The resting plate keeps the chevron discoverable. Hover is its only
    /// emphasis state, so keyboard focus never adds a competing outline.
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
                .foregroundStyle(.white.opacity(
                    isHovered
                        ? PhotoNavigationOverlayMetrics.emphasizedChevronOpacity
                        : PhotoNavigationOverlayMetrics.idleChevronOpacity
                ))
                .frame(
                    width: PhotoNavigationOverlayMetrics.controlSize,
                    height: PhotoNavigationOverlayMetrics.controlSize
                )
                .background(
                    Circle()
                        .fill(.black.opacity(
                            isHovered
                                ? PhotoNavigationOverlayMetrics.emphasizedPlateOpacity
                                : PhotoNavigationOverlayMetrics.idlePlateOpacity
                        ))
                )
                .overlay {
                    Circle()
                        .strokeBorder(
                            .white,
                            lineWidth: PhotoNavigationOverlayMetrics.idleBorderWidth
                        )
                        .opacity(PhotoNavigationOverlayMetrics.idleBorderOpacity)
                }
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
    static let idleChevronOpacity = 0.82
    static let emphasizedChevronOpacity = 1.0
    static let idlePlateOpacity = 0.28
    static let emphasizedPlateOpacity = 0.5
    static let idleBorderOpacity = 0.16
    static let idleBorderWidth: CGFloat = 1
    static let canvasEdgeInset: CGFloat = 24
}

/// Geometry for stable viewer-edge navigation controls.
nonisolated enum PhotoNavigationOverlayLayout {
    static func controlCenter(
        isPrevious: Bool,
        containerSize: CGSize
    ) -> CGPoint {
        let controlHalf = PhotoNavigationOverlayMetrics.controlSize / 2
        let edgeCenterX = PhotoNavigationOverlayMetrics.canvasEdgeInset + controlHalf
        let centerX = isPrevious
            ? edgeCenterX
            : max(edgeCenterX, containerSize.width - edgeCenterX)
        let centerY = max(controlHalf, containerSize.height / 2)
        return CGPoint(x: centerX, y: centerY)
    }
}
