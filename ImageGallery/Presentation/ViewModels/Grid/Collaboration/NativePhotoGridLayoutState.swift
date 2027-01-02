//
//  NativePhotoGridLayoutState.swift
//  ImageGallery
//
//  Window-scoped grid layout state owned by GridViewModel and shared with the
//  AppKit grid. The state stays in Presentation; scene-specific panel-anchor
//  and settle work goes through NativePhotoGridViewportHost, implemented by the
//  collection view in Scenes.
//

import AppKit
import Foundation

/// Scene-side viewport operations requested by the layout state while a
/// sidebar transition settles. Implemented by the AppKit grid host.
@MainActor
protocol NativePhotoGridViewportHost: AnyObject {
    var window: NSWindow? { get }
    /// Starts tracking the panel anchor before the sidebar animates.
    func captureGridPanelAnchor()
    /// Stops panel-anchor tracking once the transition settles.
    func finishGridPanelTransition()
    /// Re-applies column sizing for the settled viewport width.
    func settleGridLayout()
}

@MainActor
final class NativePhotoGridLayoutState {
    // Reuse a viewport only for the very next mount in this window.
    var previousViewport: (id: UUID, bounds: CGRect)?
    var columnCount: Int?
    var preferredCellWidth: CGFloat?
    private(set) var sidebarTransitionActive = false
    // AppKit can resize the split view before SwiftUI reports its visibility.
    // Preserve columns for an unchanged host window even on those early frames.
    var columnWindowWidth: CGFloat?
    var resolvedViewportWidth: CGFloat?
    var sidebarViewportWidth: CGFloat?
    private var sidebarSettleTask: Task<Void, Never>?

    private(set) var viewerPresented = false

    func setViewerPresented(_ presented: Bool) {
        guard viewerPresented != presented else { return }
        viewerPresented = presented
        // Restore the library sidebar before applying the emergency size limits.
        // A real window resize while viewing is handled by the settle pass.
        if !presented { beginSidebarTransition(preserveScroll: false) }
    }

    func beginSidebarTransition(preserveScroll: Bool = true) {
        if preserveScroll && !viewerPresented {
            gridView?.captureGridPanelAnchor()
        }
        sidebarTransitionActive = true
        noteSidebarLayoutChange()
    }

    func noteSidebarLayoutChange() {
        guard sidebarTransitionActive else { return }
        sidebarSettleTask?.cancel()
        sidebarSettleTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            self?.sidebarTransitionActive = false
            guard let host = self?.gridView else { return }
            host.finishGridPanelTransition()
            // The last resize can arrive while the column lock is still
            // active. Re-evaluate once after it settles, so a very narrow
            // inspector canvas does not retain unusably small cells until the
            // next unrelated window resize.
            host.settleGridLayout()
        }
    }
    /// The grid view itself. When the viewer opens it asks for a thumbnail's screen rect as the transition source frame.
    /// weak: SwiftUI owns layoutState, AppKit owns the grid.
    weak var gridView: (any NativePhotoGridViewportHost)?
}
