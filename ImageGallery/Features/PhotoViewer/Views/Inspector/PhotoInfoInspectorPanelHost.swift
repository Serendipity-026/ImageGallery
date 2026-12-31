//
//  PhotoInfoInspectorPanelHost.swift
//  ImageGallery
//
//  Narrow AppKit bridge for the viewer's non-modal information inspector.
//

import AppKit
import SwiftUI

/// Hosts an inspector in a native, non-modal utility panel.
///
/// SwiftUI remains the source of truth for visibility and the selected photo.
/// This bridge owns only the AppKit window lifecycle and its placement.
struct PhotoInfoInspectorPanelHost<Content: View>: NSViewRepresentable {
    let isPresented: Bool
    var configuration: PhotoInfoInspectorPanelConfiguration = .viewer
    let content: () -> Content
    let onDismiss: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> PanelAnchorView {
        PanelAnchorView { [weak coordinator = context.coordinator] window in
            coordinator?.hostWindowDidChange(window)
        }
    }

    func updateNSView(_ nsView: PanelAnchorView, context: Context) {
        nsView.onWindowChange = { [weak coordinator = context.coordinator] window in
            coordinator?.hostWindowDidChange(window)
        }
        context.coordinator.update(
            isPresented: isPresented,
            configuration: configuration,
            content: AnyView(content()),
            onDismiss: onDismiss,
            parentWindow: nsView.window
        )
    }

    static func dismantleNSView(_ nsView: PanelAnchorView, coordinator: Coordinator) {
        coordinator.dismiss(notify: false)
    }

    final class Coordinator: NSObject, NSWindowDelegate {
        private var panel: NSPanel?
        private weak var parentWindow: NSWindow?
        private var isPresented = false
        private var configuration: PhotoInfoInspectorPanelConfiguration = .viewer
        private var latestContent: AnyView?
        private var onDismiss: () -> Void = {}
        private var hasPlacedPanel = false

        func update(
            isPresented: Bool,
            configuration: PhotoInfoInspectorPanelConfiguration,
            content: AnyView,
            onDismiss: @escaping () -> Void,
            parentWindow: NSWindow?
        ) {
            self.isPresented = isPresented
            self.configuration = configuration
            latestContent = content
            self.onDismiss = onDismiss
            if let parentWindow {
                hostWindowDidChange(parentWindow)
            } else {
                synchronizePresentation()
            }
        }

        func hostWindowDidChange(_ window: NSWindow?) {
            guard parentWindow !== window else {
                synchronizePresentation()
                return
            }

            if let panel, let parentWindow {
                parentWindow.removeChildWindow(panel)
            }
            parentWindow = window
            hasPlacedPanel = false
            synchronizePresentation()
        }

        func windowShouldClose(_ sender: NSWindow) -> Bool {
            requestDismissal()
            // Keep the panel instance alive so it can reopen without losing
            // its hosting bridge; SwiftUI owns the actual visibility state.
            return false
        }

        func windowDidMove(_ notification: Notification) {
            persistPanelFrame()
        }

        func windowDidResize(_ notification: Notification) {
            persistPanelFrame()
        }

        func dismiss(notify: Bool) {
            persistPanelFrame()
            if let panel, let parentWindow {
                parentWindow.removeChildWindow(panel)
            }
            panel?.orderOut(nil)
            if notify {
                onDismiss()
            }
        }

        private func synchronizePresentation() {
            guard isPresented else {
                dismiss(notify: false)
                return
            }
            guard let parentWindow, let latestContent else { return }

            let panel = inspectorPanel()
            updateHostedContent(with: latestContent, in: panel)

            if panel.parent !== parentWindow {
                panel.parent?.removeChildWindow(panel)
                parentWindow.addChildWindow(panel, ordered: .above)
                hasPlacedPanel = false
            }

            if !panel.isVisible {
                place(panel, beside: parentWindow)
                panel.orderFront(nil)
            }
        }

        private func persistPanelFrame() {
            guard let panel, panel.isVisible else { return }
            PhotoInfoInspectorPanelFrameStore.save(panel.frame, key: configuration.frameKey)
        }

        private func inspectorPanel() -> NSPanel {
            if let panel { return panel }

            let panel = NSPanel(
                contentRect: NSRect(
                    x: 0,
                    y: 0,
                    width: PhotoInfoInspectorMetrics.idealWidth,
                    height: PhotoInfoInspectorMetrics.panelIdealHeight
                ),
                styleMask: PhotoInfoInspectorPanelWindowStyle.styleMask,
                backing: .buffered,
                defer: false
            )
            panel.identifier = NSUserInterfaceItemIdentifier(configuration.windowIdentifier)
            panel.setAccessibilityIdentifier(configuration.windowIdentifier)
            panel.title = configuration.title
            panel.titleVisibility = .visible
            panel.titlebarAppearsTransparent = false
            panel.toolbarStyle = .unifiedCompact
            let toolbar = NSToolbar(identifier: NSToolbar.Identifier(configuration.toolbarIdentifier))
            toolbar.displayMode = .iconOnly
            toolbar.allowsUserCustomization = false
            toolbar.autosavesConfiguration = false
            panel.toolbar = toolbar
            panel.isFloatingPanel = false
            // Opening this non-modal panel is informational; it only becomes
            // key if an interactive control needs keyboard input.
            panel.becomesKeyOnlyIfNeeded = true
            panel.hidesOnDeactivate = false
            panel.tabbingMode = .disallowed
            panel.collectionBehavior = [.fullScreenAuxiliary]
            panel.isReleasedWhenClosed = false
            panel.minSize = NSSize(
                width: PhotoInfoInspectorMetrics.minimumWidth,
                height: PhotoInfoInspectorMetrics.panelMinimumHeight
            )
            panel.maxSize = NSSize(
                width: PhotoInfoInspectorMetrics.maximumWidth,
                height: CGFloat.greatestFiniteMagnitude
            )
            panel.delegate = self
            self.panel = panel
            return panel
        }

        private func updateHostedContent(with content: AnyView, in panel: NSPanel) {
            if let hostingController = panel.contentViewController as? NSHostingController<AnyView> {
                hostingController.rootView = content
            } else {
                panel.contentViewController = NSHostingController(rootView: content)
            }
        }

        private func place(_ panel: NSPanel, beside parentWindow: NSWindow) {
            guard !hasPlacedPanel else { return }
            let visibleFrame = parentWindow.screen?.visibleFrame
                ?? NSScreen.main?.visibleFrame
                ?? parentWindow.frame
            if let savedFrame = PhotoInfoInspectorPanelFrameStore.load(key: configuration.frameKey) {
                panel.setFrame(
                    PhotoInfoInspectorPanelPlacement.clampedFrame(
                        savedFrame,
                        visibleFrame: visibleFrame,
                        minimumSize: panel.minSize,
                        maximumSize: panel.maxSize
                    ),
                    display: false
                )
            } else {
                panel.setFrameOrigin(
                    PhotoInfoInspectorPanelPlacement.origin(
                        parentFrame: parentWindow.frame,
                        panelSize: panel.frame.size,
                        visibleFrame: visibleFrame
                    )
                )
            }
            hasPlacedPanel = true
        }

        private func requestDismissal() {
            dismiss(notify: true)
        }
    }
}

/// Captures the hosting window as SwiftUI attaches this representable.
final class PanelAnchorView: NSView {
    var onWindowChange: (NSWindow?) -> Void

    init(onWindowChange: @escaping (NSWindow?) -> Void) {
        self.onWindowChange = onWindowChange
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        onWindowChange(window)
    }
}

enum PhotoInfoInspectorPanelIdentity {
    static let windowIdentifier = "ImageGallery.PhotoInspector"
    static let toolbarIdentifier = NSToolbar.Identifier("ImageGallery.PhotoInspector.Toolbar")
}

/// Keeps the single-photo and batch inspectors separate in accessibility,
/// title-bar identity and remembered geometry while sharing the same native
/// panel lifecycle.
struct PhotoInfoInspectorPanelConfiguration {
    let windowIdentifier: String
    let toolbarIdentifier: String
    let frameKey: String
    let title: String

    static let viewer = Self(
        windowIdentifier: PhotoInfoInspectorPanelIdentity.windowIdentifier,
        toolbarIdentifier: PhotoInfoInspectorPanelIdentity.toolbarIdentifier,
        frameKey: "photoInfoInspectorPanel.frame",
        title: Copy.Accessibility.toolbarInspectorLabel
    )

    static let batch = Self(
        windowIdentifier: "ImageGallery.BatchPhotoInspector",
        toolbarIdentifier: "ImageGallery.BatchPhotoInspector.Toolbar",
        frameKey: "batchPhotoInfoInspectorPanel.frame",
        title: Copy.Library.batchInfoTitle
    )
}

/// A standard title bar keeps the inspector's traffic-light controls aligned
/// with the main library window while the NSPanel supplies its utility role.
enum PhotoInfoInspectorPanelWindowStyle {
    static let styleMask: NSWindow.StyleMask = [
        .titled,
        .closable,
        .miniaturizable,
        .resizable
    ]
}

enum PhotoInfoInspectorPanelFrameStore {
    static func load(
        key: String = "photoInfoInspectorPanel.frame",
        defaults: UserDefaults = .standard
    ) -> CGRect? {
        guard let value = defaults.string(forKey: key) else { return nil }
        let frame = NSRectFromString(value)
        guard frame.width > 0, frame.height > 0 else { return nil }
        return frame
    }

    static func save(
        _ frame: CGRect,
        key: String = "photoInfoInspectorPanel.frame",
        defaults: UserDefaults = .standard
    ) {
        defaults.set(NSStringFromRect(frame), forKey: key)
    }
}

nonisolated enum PhotoInfoInspectorPanelPlacement {
    static let edgeInset: CGFloat = 16

    static func origin(
        parentFrame: CGRect,
        panelSize: CGSize,
        visibleFrame: CGRect
    ) -> CGPoint {
        let y = min(
            max(visibleFrame.minY, parentFrame.maxY - panelSize.height),
            visibleFrame.maxY - panelSize.height
        )
        let preferredRightX = parentFrame.maxX + edgeInset
        if preferredRightX + panelSize.width <= visibleFrame.maxX {
            return CGPoint(x: preferredRightX, y: y)
        }

        let preferredLeftX = parentFrame.minX - edgeInset - panelSize.width
        if preferredLeftX >= visibleFrame.minX {
            return CGPoint(x: preferredLeftX, y: y)
        }

        // When the main window already fills the display, keep the panel fully
        // on-screen and let the user move it where it best suits the photo.
        return CGPoint(x: visibleFrame.maxX - panelSize.width, y: y)
    }

    static func clampedFrame(
        _ frame: CGRect,
        visibleFrame: CGRect,
        minimumSize: CGSize,
        maximumSize: CGSize
    ) -> CGRect {
        // A saved panel may come from a display that is larger than the one
        // currently available. Fit it before clamping its origin so the full
        // title bar and resize affordance remain reachable.
        let availableWidth = min(visibleFrame.width, maximumSize.width)
        let availableHeight = min(visibleFrame.height, maximumSize.height)
        let width = min(
            max(frame.width, min(minimumSize.width, availableWidth)),
            availableWidth
        )
        let height = min(
            max(frame.height, min(minimumSize.height, availableHeight)),
            availableHeight
        )
        let x = min(max(frame.minX, visibleFrame.minX), visibleFrame.maxX - width)
        let y = min(max(frame.minY, visibleFrame.minY), visibleFrame.maxY - height)
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
