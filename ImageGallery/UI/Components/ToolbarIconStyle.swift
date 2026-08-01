//
//  ToolbarIconStyle.swift
//  ImageGallery
//
//  Shared toolbar icon tokens.
//

import SwiftUI

/// Keeps one semantic toolbar cluster in one stable toolbar item. AppKit owns
/// the item background and Liquid Glass treatment.
struct PhotosToolbarGroupItem<Content: View>: ToolbarContent {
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
    var body: some ToolbarContent {
        ToolbarItem(id: id, placement: placement) { content }
    }
}

/// A native semantic group. `ControlGroup` lets the active macOS appearance
/// decide borders, hover treatment, contrast, and Liquid Glass composition.
struct PhotosToolbarCluster<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ControlGroup {
            HStack(spacing: 0) {
                content
            }
        }
        .controlSize(.regular)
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

    /// Uniform hit cell used inside a semantic Glass cluster. No separator is
    /// drawn between cells; relationship is expressed by the shared capsule.
    func photosToolbarClusterControl() -> some View {
        self
            .frame(
                width: ToolbarIconStyle.clusterControlSize,
                height: ToolbarIconStyle.clusterControlSize
            )
            .contentShape(Rectangle())
    }

    /// Button contract: preserve native toolbar sizing and use accent only for
    /// a meaningful on-state such as Favorite or an active filter.
    func photosToolbarButtonControl(isActive: Bool = false) -> some View {
        self
            .labelStyle(.iconOnly)
            .controlSize(.regular)
            .symbolRenderingMode(ToolbarIconStyle.renderingMode)
            .foregroundStyle(isActive ? Color.accentColor : Color.primary)
    }

    /// SwiftUI Menu adopts accent tint in a toolbar even when its label has a
    /// primary foreground style. Menus remain menus in AX while matching the
    /// icon-only Photos toolbar presentation.
    func photosToolbarMenuControl(isActive: Bool = false) -> some View {
        self
            .labelStyle(.iconOnly)
            .controlSize(.regular)
            .symbolRenderingMode(ToolbarIconStyle.renderingMode)
            .foregroundStyle(isActive ? Color.accentColor : Color.primary)
            .tint(isActive ? Color.accentColor : Color.primary)
            .menuIndicator(.hidden)
    }
}
