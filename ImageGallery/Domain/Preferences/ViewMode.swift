//
//  ViewMode.swift
//  ImageGallery
//
//  Shared view-mode model used by settings, app menus, and the Photos-style main-window toolbar.
//

import Foundation

/// The sole persisted library content mode. This selects the renderer
/// (Grid/List); thumbnail fitting/cropping is a cell-presentation
/// concern and must not be encoded as another view-mode preference.
enum ViewMode: String, CaseIterable, Identifiable {
    case grid
    case list

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .grid: return IconNames.squareGrid2x2
        case .list: return IconNames.listBullet
        @unknown default: return IconNames.squareGrid2x2
        }
    }

    var label: String {
        switch self {
        case .grid: return Copy.Models.layoutModeSquareFit
        case .list: return Copy.Models.layoutModeList
        @unknown default: return Copy.Models.layoutModeSquareFit
        }
    }
}
