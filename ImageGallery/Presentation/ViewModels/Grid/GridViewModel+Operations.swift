//
//  GridViewModel+Operations.swift
//  ImageGallery
//
//  Compatibility surface for grid interactions. The implementation lives in
//  `GridNavigationCoordinator`; these forwarders keep the established call
//  sites and tests working unchanged.
//

import Foundation
import SwiftUI

/// Directional selection movement shared by the window-level keyboard
/// fallback and the AppKit grid's own directional navigation.
nonisolated enum GridSelectionMove: Sendable {
    case left
    case right
    case up
    case down
}

extension GridViewModel {
    /// Grid navigation bound to this model.
    var navigator: GridNavigationCoordinator { GridNavigationCoordinator(grid: self) }

    /// Enters immersive viewing; `immersivePhotoID` is the single source of truth.
    @discardableResult
    func enterImmersive(_ photo: Photo) -> Bool { navigator.enterImmersive(photo) }

    /// Exits immersive viewing.
    func exitImmersive() { navigator.exitImmersive() }

    func enterImmersiveFromSelection() { navigator.enterImmersiveFromSelection() }

    @discardableResult
    func openRecentPhoto(at url: URL) -> Bool { navigator.openRecentPhoto(at: url) }

    /// Clears all filters.
    func resetFilters() { navigator.resetFilters() }

    /// Handles the Delete key
    func handleDelete() { navigator.handleDelete() }

    /// Shared tap handling for the three views.
    func handleTap(_ photo: Photo) { navigator.handleTap(photo) }

    /// Previous item
    func goPrev() { navigator.goPrev() }

    /// Next item
    func goNext() { navigator.goNext() }

    /// Direction-aware movement for the window-level keyboard fallback. Passes
    /// the resolved column count so row stepping matches the native grid.
    func moveSelection(_ direction: GridSelectionMove) {
        navigator.moveSelection(direction, columns: gridColumnCount)
    }

    /// ⌘+ zoom in
    func zoomIn() { navigator.zoomIn() }

    /// ⌘- zoom out
    func zoomOut() { navigator.zoomOut() }

    /// ⌘0 reset zoom — restores the default thumbnail density.
    func resetThumbnailSize() { navigator.resetThumbnailSize() }
}
