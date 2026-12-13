//
//  WindowToolbarSidebarToggleStyler.swift
//  ImageGallery
//

import AppKit
import SwiftUI

/// Replaces the system sidebar toggle's AppKit view with the app's own
/// toolbar button so the leading slot, icon, action, and ⌃⌘S command all stay
/// native while the hover feedback matches every other toolbar control.
///
/// `NavigationSplitView` injects the item under a private SwiftUI-owned
/// identifier instead of `NSToolbarItem.Identifier.toggleSidebar`, and there
/// is no public API for its appearance. The toolbar identifier in
/// `PhotosMainWindowView` is versioned so an old customization cannot replay
/// this item against a different default item list.
///
/// macOS 26 additionally wraps the item in `NSToolbarPlatterView` >
/// `NSGlassEffectView`, whose capsule remains visible at rest even after the
/// item view is replaced and the item is made borderless. The coordinator moves
/// the item's content holder out of the glass and hides the glass, keeping the
/// native slot, action, and accessibility while leaving only our hover cell.
struct WindowToolbarSidebarToggleStyler: NSViewRepresentable {
    let onToggle: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        scheduleStyle(for: view, coordinator: context.coordinator)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.update(action: onToggle)
        scheduleStyle(for: nsView, coordinator: context.coordinator)
    }

    private func scheduleStyle(for view: NSView, coordinator: Coordinator) {
        // The split view installs its toolbar item after the first layout pass.
        DispatchQueue.main.async { [weak view] in
            guard let view else { return }
            style(in: view.window, coordinator: coordinator)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak view] in
            guard let view else { return }
            style(in: view.window, coordinator: coordinator)
        }
    }

    private func style(in window: NSWindow?, coordinator: Coordinator) {
        guard let toolbar = window?.toolbar,
              let item = Self.systemSidebarToggle(in: toolbar) else { return }
        coordinator.install(in: item)
    }

    private static func systemSidebarToggle(in toolbar: NSToolbar) -> NSToolbarItem? {
        toolbar.items.first { item in
            if item.itemIdentifier == .toggleSidebar { return true }
            return item.itemIdentifier.rawValue.hasPrefix(
                "com.apple.SwiftUI.navigationSplitView.toggleSidebar"
            )
        }
    }

    @MainActor
    final class Coordinator {
        private var hostingView: NSHostingView<SidebarToolbarToggleButton>?
        private var action: () -> Void = {}

        func update(action: @escaping () -> Void) {
            self.action = action
            hostingView?.rootView = SidebarToolbarToggleButton(action: action)
        }

        func install(in item: NSToolbarItem) {
            let rootView = SidebarToolbarToggleButton(action: action)
            let hostingView: NSHostingView<SidebarToolbarToggleButton>
            if let existing = self.hostingView {
                existing.rootView = rootView
                hostingView = existing
            } else {
                let created = NSHostingView(rootView: rootView)
                created.frame = NSRect(x: 0, y: 0, width: 36, height: 52)
                created.autoresizingMask = [.width, .height]
                created.wantsLayer = true
                created.layer?.backgroundColor = NSColor.clear.cgColor
                self.hostingView = created
                hostingView = created
            }
            if item.view !== hostingView {
                item.view = hostingView
            }
            item.isBordered = false
            item.isNavigational = false
            if #available(macOS 26.0, *) {
                // The system sidebar toggle otherwise keeps its prominent
                // capsule chrome even after its view is replaced.
                item.style = .plain
                item.backgroundTintColor = nil
            }
            item.label = Copy.toolbarToggleSidebar
            item.paletteLabel = Copy.toolbarToggleSidebar
            item.toolTip = Copy.toolbarToggleSidebar
            item.minSize = NSSize(width: 36, height: 52)
            item.maxSize = NSSize(width: 36, height: 52)
            removeGlassPlatterChrome(around: hostingView)
        }

        /// Moves the item's content out of the platter's glass and hides the
        /// glass. The platter still owns the toolbar slot and keeps the item
        /// interactive; only its persistent capsule background is removed.
        private func removeGlassPlatterChrome(around view: NSView) {
            var ancestor = view.superview
            while let current = ancestor {
                guard String(describing: type(of: current)).contains("PlatterView") else {
                    ancestor = current.superview
                    continue
                }
                strip(platter: current, containing: view)
                return
            }
        }

        private func strip(platter: NSView, containing view: NSView) {
            for glass in platter.subviews
            where String(describing: type(of: glass)).contains("GlassEffectView") {
                guard let content = glass.subviews.first(where: {
                    contains(view, in: $0)
                }) else { continue }

                if content.superview === platter {
                    glass.isHidden = true
                    return
                }
                if content.superview === glass {
                    let frame = platter.convert(content.frame, from: glass)
                    content.removeFromSuperview()
                    platter.addSubview(content)
                    // The content holder is laid out by AppKit's internal auto
                    // layout while it lives in the glass. Once moved, that
                    // layout resets its frame to zero unless autoresizing takes
                    // over, which would make the platter swallow every click.
                    content.translatesAutoresizingMaskIntoConstraints = true
                    content.frame = NSRect(
                        origin: frame.origin,
                        size: frame.size == .zero ? platter.bounds.size : frame.size
                    )
                    content.autoresizingMask = [.width, .height]
                }
                glass.isHidden = true
                return
            }
        }

        private func contains(_ view: NSView, in ancestor: NSView) -> Bool {
            var current: NSView? = view
            while let candidate = current {
                if candidate === ancestor { return true }
                current = candidate.superview
            }
            return false
        }
    }
}
