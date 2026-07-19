//
//  ViewMode.swift
//  ImageGallery
//
//  Shared view-mode model used by settings, app menus, and the Photos-style main-window toolbar.
//

import Foundation
import SwiftUI

/// The sole persisted library content mode. This selects the renderer
/// (Grid/List/Timeline); thumbnail fitting/cropping is a cell-presentation
/// concern and must not be encoded as another view-mode preference.
enum ViewMode: String, CaseIterable, Identifiable {
    case grid
    case list
    case timeline

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .grid: return IconNames.squareGrid2x2
        case .list: return IconNames.listBullet
        case .timeline: return "chart.bar.doc.horizontal"
        @unknown default: return IconNames.squareGrid2x2
        }
    }

    var label: String {
        switch self {
        case .grid: return Copy.layoutModeSquareFit
        case .list: return Copy.layoutModeList
        case .timeline: return Copy.viewModeTimeline
        @unknown default: return Copy.layoutModeSquareFit
        }
    }
}
