//
//  ToolbarIconStyle.swift
//  ImageGallery
//
//  Shared toolbar icon tokens.
//

import SwiftUI
import AppKit

/// Geometry for the titlebar sidebar control and the adjacent title.
nonisolated enum SidebarToolbarMetrics {
    /// Duration of the native split-view transition.
    static let transitionDuration: TimeInterval = 0.17
    static let buttonSize: CGFloat = 32
    static let collapsedLeading: CGFloat = 88
    // The native navigation item occupies its own space; this additional
    // reservation leaves the button and title with breathing room in both states.
    static let titleReservation: CGFloat = 56
    static let topOffset: CGFloat = 42
}

/// SwiftUI's automatically generated sidebar item draws a system background
/// that cannot be styled. Keep state in SwiftUI and host the control in the
/// window titlebar instead, leaving the original item as a fallback.
struct SidebarToolbarReplacement: NSViewRepresentable {
    let isVisible: Bool
    let onToggle: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> SidebarToolbarObserver {
        let view = SidebarToolbarObserver()
        view.coordinator = context.coordinator
        return view
    }
    func updateNSView(_ view: SidebarToolbarObserver, context: Context) {
        context.coordinator.onToggle = onToggle
        view.isSidebarVisible = isVisible
        view.scheduleUpdate()
    }
    static func dismantleNSView(_ view: SidebarToolbarObserver, coordinator: Coordinator) {
        view.detachButton()
    }
    final class Coordinator: NSObject {
        var onToggle: () -> Void = {}
        @objc func toggleSidebar(_ sender: Any?) { onToggle() }
    }
}

final class SidebarToolbarObserver: NSView {
    private var toolbarObserver: NSObjectProtocol?
    private var resizeObserver: NSObjectProtocol?
    private var button: SidebarTitlebarButton?
    private weak var hiddenItem: NSToolbarItem?
    private var targetButtonFrame: NSRect?
    var coordinator: SidebarToolbarReplacement.Coordinator?
    var isSidebarVisible = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        detachButton()
        if let toolbarObserver { NotificationCenter.default.removeObserver(toolbarObserver) }
        if let resizeObserver { NotificationCenter.default.removeObserver(resizeObserver) }
        toolbarObserver = nil
        resizeObserver = nil
        if let window {
            if let toolbar = window.toolbar {
                toolbarObserver = NotificationCenter.default.addObserver(
                    forName: NSToolbar.willAddItemNotification, object: toolbar, queue: .main
                ) { [weak self] _ in self?.scheduleUpdate() }
            }
            resizeObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification, object: window, queue: .main
            ) { [weak self] _ in self?.scheduleUpdate() }
        }
        scheduleUpdate()
    }

    func detachButton() {
        button?.removeFromSuperview()
        button = nil
        targetButtonFrame = nil
        hiddenItem?.isHidden = false
        hiddenItem = nil
    }

    func scheduleUpdate() {
        DispatchQueue.main.async { [weak self] in self?.updateButton() }
    }

    private func updateButton() {
        guard let window, let coordinator, let container = window.contentView?.superview else { return }
        let item = window.toolbar?.items.first(where: {
                  $0.itemIdentifier.rawValue == "com.apple.SwiftUI.navigationSplitView.toggleSidebar"
              })
        if button?.superview !== container {
            detachButton()
            let button = SidebarTitlebarButton(frame: .init(x: 0, y: 0, width: 32, height: 32))
            button.target = coordinator
            button.action = #selector(SidebarToolbarReplacement.Coordinator.toggleSidebar(_:))
            container.addSubview(button, positioned: .above, relativeTo: nil)
            self.button = button
        }
        guard let button else { return }
        let title = isSidebarVisible ? String(localized: "hideSidebar", defaultValue: "隐藏侧边栏") : Copy.showSidebar
        button.toolTip = title
        button.setAccessibilityLabel(title)
        let frame = NSRect(x: SidebarToolbarMetrics.collapsedLeading, y: container.bounds.maxY - SidebarToolbarMetrics.topOffset,
                           width: SidebarToolbarMetrics.buttonSize, height: SidebarToolbarMetrics.buttonSize)
        if frame != targetButtonFrame {
            button.frame = frame
            targetButtonFrame = frame
        }
        button.refreshHover()
        if let item {
            hiddenItem = item
            item.isHidden = true
        }
    }

    deinit {
        if let toolbarObserver { NotificationCenter.default.removeObserver(toolbarObserver) }
        if let resizeObserver { NotificationCenter.default.removeObserver(resizeObserver) }
    }
}

private final class SidebarTitlebarButton: NSButton {
    private var windowFocusObservers: [NSObjectProtocol] = []

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        isBordered = false
        image = NSImage(systemSymbolName: "sidebar.left", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 14, weight: .regular))
        imagePosition = .imageOnly
        setAccessibilityIdentifier("toolbarSidebarToggle")
        wantsLayer = true
        layer?.cornerRadius = 7
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        windowFocusObservers.forEach { NotificationCenter.default.removeObserver($0) }
        windowFocusObservers.removeAll()
        if let window {
            for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
                windowFocusObservers.append(NotificationCenter.default.addObserver(
                    forName: name, object: window, queue: .main
                ) { [weak self] _ in self?.refreshHover() })
            }
        }
        refreshHover()
    }

    deinit {
        windowFocusObservers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    override func updateTrackingAreas() {
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self))
        super.updateTrackingAreas()
        refreshHover()
    }

    func refreshHover() {
        guard let window, window.isKeyWindow else {
            layer?.backgroundColor = NSColor.clear.cgColor
            return
        }
        let location = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        layer?.backgroundColor = bounds.contains(location)
            ? NSColor.labelColor.withAlphaComponent(0.10).cgColor
            : NSColor.clear.cgColor
    }

    override func mouseEntered(with event: NSEvent) {
        refreshHover()
    }

    override func mouseExited(with event: NSEvent) {
        layer?.backgroundColor = NSColor.clear.cgColor
    }
}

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

    /// Uniform hit cell with a background only while the pointer is over it.
    func photosToolbarClusterControl() -> some View {
        self
            .frame(
                width: ToolbarIconStyle.clusterControlSize,
                height: ToolbarIconStyle.clusterControlSize
            )
            .contentShape(Rectangle())
            .modifier(PhotosToolbarHoverBackground())
    }

    /// Button contract: preserve native toolbar sizing and use accent only for
    /// a meaningful on-state such as an active filter.
    func photosToolbarButtonControl(isActive: Bool = false) -> some View {
        self
            .labelStyle(.iconOnly)
            .controlSize(.regular)
            .buttonStyle(.plain)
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
            .menuStyle(.borderlessButton)
            .symbolRenderingMode(ToolbarIconStyle.renderingMode)
            .foregroundStyle(isActive ? Color.accentColor : Color.primary)
            .tint(isActive ? Color.accentColor : Color.primary)
            .menuIndicator(.hidden)
    }
}

private struct PhotosToolbarHoverBackground: ViewModifier {
    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .background {
                if isHovered && isEnabled {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.primary.opacity(0.10))
                }
            }
            .onHover { isHovered = $0 }
    }
}
