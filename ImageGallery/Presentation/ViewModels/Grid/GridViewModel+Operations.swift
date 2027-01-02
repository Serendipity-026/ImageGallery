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

    /// 进入沉浸式查看；`immersivePhotoID` 是单一真相源。
    @discardableResult
    func enterImmersive(_ photo: Photo) -> Bool { navigator.enterImmersive(photo) }

    /// 退出沉浸式查看。
    func exitImmersive() { navigator.exitImmersive() }

    func enterImmersiveFromSelection() { navigator.enterImmersiveFromSelection() }

    @discardableResult
    func openRecentPhoto(at url: URL) -> Bool { navigator.openRecentPhoto(at: url) }

    /// 清除所有筛选。
    func resetFilters() { navigator.resetFilters() }

    /// Delete 键处理
    func handleDelete() { navigator.handleDelete() }

    /// 3 视图共用 tap 处理。
    func handleTap(_ photo: Photo) { navigator.handleTap(photo) }

    /// 上一张
    func goPrev() { navigator.goPrev() }

    /// 下一张
    func goNext() { navigator.goNext() }

    /// Direction-aware movement for the window-level keyboard fallback. Passes
    /// the resolved column count so row stepping matches the native grid.
    func moveSelection(_ direction: GridSelectionMove) {
        navigator.moveSelection(direction, columns: gridColumnCount)
    }

    /// ⌘+ 放大
    func zoomIn() { navigator.zoomIn() }

    /// ⌘- 缩小
    func zoomOut() { navigator.zoomOut() }

    /// ⌘0 reset zoom — 设回默认缩略图密度。
    func resetThumbnailSize() { navigator.resetThumbnailSize() }
}
