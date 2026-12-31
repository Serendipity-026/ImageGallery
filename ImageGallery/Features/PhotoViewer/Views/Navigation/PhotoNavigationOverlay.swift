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

    /// The normal edge controls intentionally recede into the photograph.
    /// When macOS asks for increased contrast, retain their shape but give the
    /// resting state a dependable separation from both bright and dark images.
    private var usesIncreasedContrast: Bool { increaseContrastOverride }

    var body: some View {
        GeometryReader { proxy in
            if viewModel.canPrev {
                chevronButton(
                    systemName: IconNames.chevronLeft,
                    isHovered: viewModel.isHoveringLeft,
                    accessibilityIdentifier: "viewerPreviousPhoto",
                    action: onPrev
                )
                .help(Copy.Feedback.immersivePrevHelp)
                .accessibilityLabel(Copy.Navigation.previousPhoto)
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
                .help(Copy.Feedback.immersiveNextHelp)
                .accessibilityLabel(Copy.Navigation.nextPhoto)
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
                .foregroundStyle(.white.opacity(chevronOpacity(isHovered: isHovered)))
                .frame(
                    width: PhotoNavigationOverlayMetrics.controlSize,
                    height: PhotoNavigationOverlayMetrics.controlSize
                )
                .background(
                    Circle()
                        .fill(.black.opacity(plateOpacity(isHovered: isHovered)))
                )
                .overlay {
                    Circle()
                        .strokeBorder(
                            .white,
                            lineWidth: borderWidth
                        )
                        .opacity(borderOpacity)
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

    private func chevronOpacity(isHovered: Bool) -> Double {
        usesIncreasedContrast
            ? PhotoNavigationOverlayMetrics.emphasizedChevronOpacity
            : (isHovered
                ? PhotoNavigationOverlayMetrics.emphasizedChevronOpacity
                : PhotoNavigationOverlayMetrics.idleChevronOpacity)
    }

    private func plateOpacity(isHovered: Bool) -> Double {
        if usesIncreasedContrast {
            return isHovered
                ? PhotoNavigationOverlayMetrics.increasedContrastEmphasizedPlateOpacity
                : PhotoNavigationOverlayMetrics.increasedContrastIdlePlateOpacity
        }
        return isHovered
            ? PhotoNavigationOverlayMetrics.emphasizedPlateOpacity
            : PhotoNavigationOverlayMetrics.idlePlateOpacity
    }

    private var borderOpacity: Double {
        usesIncreasedContrast
            ? PhotoNavigationOverlayMetrics.increasedContrastBorderOpacity
            : PhotoNavigationOverlayMetrics.idleBorderOpacity
    }

    private var borderWidth: CGFloat {
        usesIncreasedContrast
            ? BorderWidth.standard
            : PhotoNavigationOverlayMetrics.idleBorderWidth
    }
}

nonisolated enum PhotoNavigationOverlayMetrics {
    static let controlSize: CGFloat = 36
    static let iconSize: CGFloat = 13
    /// The idle plate must stay legible over a white photograph: at 46% black
    /// the white chevron reaches about 3.3:1, while still reading as quiet
    /// chrome on dark images. Hover darkens the plate instead of relying on
    /// the chevron alone.
    static let idleChevronOpacity = 0.96
    static let emphasizedChevronOpacity = 1.0
    static let idlePlateOpacity = 0.46
    static let emphasizedPlateOpacity = 0.64
    static let idleBorderOpacity = 0.18
    static let idleBorderWidth: CGFloat = 1
    static let increasedContrastIdlePlateOpacity = 0.72
    static let increasedContrastEmphasizedPlateOpacity = 0.86
    static let increasedContrastBorderOpacity = 0.9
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
