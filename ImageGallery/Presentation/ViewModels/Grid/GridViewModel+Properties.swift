//
//  GridViewModel+Properties.swift
//  ImageGallery
//
//  Settings-backed computed properties and small shared helpers.
//

import SwiftUI
import AVFoundation

extension GridViewModel {
    /// Thumbnail size persisted in shared settings.
    var thumbnailSize: CGFloat {
        get { ThumbnailSizingPolicy.clamp(CGFloat(settings.thumbnailSize)) }
        set {
            nativeGridLayoutState.discardPendingZoom()
            settings.thumbnailSize = Double(ThumbnailSizingPolicy.clamp(newValue))
        }
    }
    /// Sort option persisted in shared settings.
    var sortOption: SortOption {
        get { SortOption(rawValue: settings.sortOption) ?? .filenameAsc }
        set { settings.sortOption = newValue.rawValue }
    }

    /// Search text normalized for filtering.
    var trimmedSearch: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // Ignore repeated share shortcuts fired within the debounce window.
    func shouldThrottleShareRequest() -> Bool {
        let now = Date()
        if let last = lastShareRequestTime, now.timeIntervalSince(last) < 0.3 {
            return true  // throttle
        }
        lastShareRequestTime = now
        return false
    }
}
