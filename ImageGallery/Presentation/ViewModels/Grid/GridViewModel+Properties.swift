//
//  GridViewModel+Properties.swift
//  ImageGallery
//
//  Settings-backed computed properties and small shared helpers.
//

import SwiftUI
import AVFoundation

extension GridViewModel {
    /// Changes the query for an external command, where the caller expects the
    /// visible result to be ready as soon as the command returns.
    func setSearchTextImmediately(_ query: String) {
        searchText = query
        searchPresentationTask?.cancel()
        presentedSearchText = query
    }

    /// Keeps search input responsive while coalescing expensive result snapshots.
    func scheduleSearchPresentation() {
        searchPresentationTask?.cancel()

        let query = searchText
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            presentedSearchText = query
            return
        }

        searchPresentationTask = Task { [weak self, query] in
            do {
                try await Task.sleep(for: .milliseconds(140))
            } catch {
                return
            }
            guard !Task.isCancelled, let self, self.searchText == query else { return }
            self.presentedSearchText = query
        }
    }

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
