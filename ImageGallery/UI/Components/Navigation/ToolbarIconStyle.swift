//
//  ToolbarIconStyle.swift
//  ImageGallery
//
//  Shared toolbar icon tokens.
//

import SwiftUI
import AppKit

/// Keeps one semantic toolbar cluster in one stable toolbar item.
struct PhotosToolbarGroupItem<Content: View>: CustomizableToolbarContent {
    let id: String
    let placement: ToolbarItemPlacement
    private let content: Content

    init(
        id: String,
        placement: ToolbarItemPlacement = .primaryAction,
        @ViewBuilder content: () -> Content
    ) {
        self.id = id
        self.placement = placement
        self.content = content()
    }

    @ToolbarContentBuilder
    var body: some CustomizableToolbarContent {
        if #available(macOS 26.0, *) {
            ToolbarItem(id: id, placement: placement) { content }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(id: id, placement: placement) { content }
        }
    }
}

/// Related controls share spacing while each control owns its hover state.
struct PhotosToolbarCluster<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        HStack(spacing: 0) {
            content
        }
        .controlSize(.regular)
        .accessibilityElement(children: .contain)
    }
}

/// Centralizes toolbar symbol rendering and state color while leaving optical
/// sizing to AppKit's native toolbar controls.
enum ToolbarIconStyle {
    /// Photos keeps every toolbar image on one native metric. Optical scale
    /// compensates only for differences in individual SF Symbol bounds.
    static let symbolSize: CGFloat = 14
    static let canvasSize: CGFloat = 16
    static let clusterControlSize: CGFloat = 32
    /// Both toolbar zoom sliders share this track width.
    static let zoomSliderWidth: CGFloat = 80
    nonisolated static let magneticTravel: CGFloat = 1.5

    enum CountBadge {
        static let minimumSize: CGFloat = 14
        // Leave 1 pt inside the trailing edge of the 32 pt control.
        static let trailing = (clusterControlSize - canvasSize) / 2 - 1
        static let top = -(clusterControlSize - canvasSize) / 2
        // The monospaced 1 has a heavier leading flag than trailing stem.
        static let oneAdjustment: CGFloat = 0.5
    }

    enum OpticalScale {
        static let standard: CGFloat = 1
        static let dense: CGFloat = 0.90
        static let magnifyingGlass: CGFloat = 1.07
        static let share: CGFloat = 1.04
        static let rotate: CGFloat = 0.95
    }

    /// Monochrome rendering keeps toolbar tint behavior consistent.
    static let renderingMode: SymbolRenderingMode = .monochrome
}

nonisolated enum ToolbarMagnetism {
    static func offset(location: CGPoint?, size: CGSize, isEnabled: Bool, reduceMotion: Bool) -> CGSize {
        guard let location, isEnabled, !reduceMotion, size.width > 0, size.height > 0 else { return .zero }
        let halfWidth = max(size.width / 2, 1)
        let halfHeight = max(size.height / 2, 1)
        return CGSize(
            width: max(-1, min(1, (location.x - halfWidth) / halfWidth)) * ToolbarIconStyle.magneticTravel,
            height: max(-1, min(1, (location.y - halfHeight) / halfHeight)) * ToolbarIconStyle.magneticTravel
        )
    }
}

extension View {
    /// Keep every symbol in the same layout canvas. `scaleEffect` changes only
    /// the drawing, never the native control's intrinsic size or hit area.
    func photosToolbarSymbol(
        opticalScale: CGFloat = ToolbarIconStyle.OpticalScale.standard
    ) -> some View {
        font(.system(size: ToolbarIconStyle.symbolSize, weight: .regular))
            .frame(
                width: ToolbarIconStyle.canvasSize,
                height: ToolbarIconStyle.canvasSize
            )
            .scaleEffect(opticalScale)
    }

    /// Uniform hit cell with a background only while the pointer is over it.
    func photosToolbarClusterControl() -> some View {
        self
            .frame(
                width: ToolbarIconStyle.clusterControlSize,
                height: ToolbarIconStyle.clusterControlSize
            )
            .contentShape(Rectangle())
            .modifier(PhotosToolbarInteraction())
    }

    /// Keep labeled actions aligned with the toolbar cluster.
    func photosToolbarTextControl() -> some View {
        self
            .sheetSecondaryActionStyle()
            .frame(minHeight: ToolbarIconStyle.clusterControlSize)
            .contentShape(Rectangle())
            .modifier(PhotosToolbarInteraction(drawsHoverBackground: false))
    }

    /// Button contract: preserve native toolbar sizing and use accent only for
    /// a meaningful on-state such as an active filter.
    func photosToolbarButtonControl(isActive: Bool = false) -> some View {
        self
            .labelStyle(.iconOnly)
            .controlSize(.regular)
            .buttonStyle(.plain)
            .symbolRenderingMode(ToolbarIconStyle.renderingMode)
            .foregroundStyle(isActive ? Surface.activeControl : InkPalette.primary)
    }

    /// SwiftUI Menu adopts accent tint in a toolbar even when its label has a
    /// primary foreground style. Menus remain menus in AX while matching the
    /// icon-only Photos toolbar presentation.
    func photosToolbarMenuControl(isActive: Bool = false) -> some View {
        self
            .labelStyle(.iconOnly)
            .controlSize(.regular)
            .menuStyle(.borderlessButton)
            .symbolRenderingMode(ToolbarIconStyle.renderingMode)
            .foregroundStyle(isActive ? Surface.activeControl : InkPalette.primary)
            .tint(isActive ? Surface.activeControl : InkPalette.primary)
            .menuIndicator(.hidden)
    }
}

private struct PhotosToolbarInteraction: ViewModifier {
    var drawsHoverBackground = true
    @State private var isHovered = false
    @State private var pointerLocation: CGPoint?
    @State private var controlSize = CGSize(width: ToolbarIconStyle.clusterControlSize, height: ToolbarIconStyle.clusterControlSize)
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var effectiveOffset: CGSize {
        ToolbarMagnetism.offset(
            location: isHovered ? pointerLocation : nil,
            size: controlSize,
            isEnabled: isEnabled,
            reduceMotion: AccessibilityDisplayPreferencePolicy.shouldReduceMotion(
                environmentValue: reduceMotion, sharedValue: reduceMotionOverride
            )
        )
    }

    func body(content: Content) -> some View {
        let offset = effectiveOffset
        content
            // Visual effects do not move the control's layout or hit target.
            .visualEffect { content, _ in
                content.offset(x: offset.width, y: offset.height)
            }
            .animation(Animations.resolved(Animations.hoverFeedback, reduceMotion: reduceMotion), value: offset)
            .background {
                if drawsHoverBackground && isHovered && isEnabled {
                    RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                        .fill(Surface.hover)
                }
            }
            .controlMotion(hovered: isHovered)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { controlSize = $0 }
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    isHovered = true
                    pointerLocation = location
                case .ended:
                    isHovered = false
                    pointerLocation = nil
                }
            }
    }
}

extension View {
    func toolbarCountBadge(_ count: Int) -> some View {
        overlay(alignment: .topTrailing) {
            if count > 0 {
                Text(verbatim: count > 99 ? "99+" : String(count))
                    .font(Typography.toolbarCountBadge)
                    .foregroundStyle(Surface.countBadgeForeground)
                    .padding(.horizontal, Spacing.xs)
                    .frame(minWidth: ToolbarIconStyle.CountBadge.minimumSize, minHeight: ToolbarIconStyle.CountBadge.minimumSize)
                    .offset(x: count == 1 ? ToolbarIconStyle.CountBadge.oneAdjustment : 0)
                    .fixedSize()
                    .background(Surface.countBadgeBackground, in: Capsule())
                    .offset(x: ToolbarIconStyle.CountBadge.trailing, y: ToolbarIconStyle.CountBadge.top)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}
