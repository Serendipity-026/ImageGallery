//
//  GridThumbnailRefreshTracker.swift
//  ImageGallery
//
//  Per-photo thumbnail reload tokens owned by the grid. A rotation replaces
//  only the edited cells' tokens while the compact revision advances container
//  update identities.
//

import Foundation
import Observation

@MainActor
@Observable
final class GridThumbnailRefreshTracker {
    var tokens: [UUID: UInt] = [:]
    var revision: UInt = 0

    func refresh(for photoIDs: [UUID]) {
        for id in photoIDs {
            tokens[id, default: 0] &+= 1
        }
        revision &+= 1
    }
}
