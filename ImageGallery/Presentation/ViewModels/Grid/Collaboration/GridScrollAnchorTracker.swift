//
//  GridScrollAnchorTracker.swift
//  ImageGallery
//
//  Coalesces live grid scrolling into the persisted scroll anchor. The
//  in-flight anchor stays private to the tracker until the debounce publishes
//  it, so window restoration and settings only see settled positions.
//

import Foundation
import Observation

@MainActor
@Observable
final class GridScrollAnchorTracker {
    /// Published anchor observed by window restoration and the content view.
    private(set) var publishedAnchor: String?
    /// Latest anchor reported by live scrolling; never invalidates SwiftUI.
    @ObservationIgnored private(set) var pendingAnchor: String?
    @ObservationIgnored private var publicationTask: Task<Void, Never>?
    @ObservationIgnored private let persist: @MainActor (String?) -> Void

    /// Quiet period after the last scroll event before the anchor publishes.
    nonisolated static let publicationDelay: Duration = .milliseconds(150)

    init(persist: @escaping @MainActor (String?) -> Void) {
        self.persist = persist
    }

    /// Effective anchor: an in-flight scroll wins over the published value.
    var resolvedAnchor: String? {
        pendingAnchor ?? publishedAnchor
    }

    /// Explicit anchor change (selection, navigation, restoration). Cancels a
    /// pending publication and persists immediately.
    func setAnchor(_ value: String?) {
        publicationTask?.cancel()
        publicationTask = nil
        pendingAnchor = nil
        publishedAnchor = value
        persist(value)
    }

    /// Records a live scroll position and schedules publication once scrolling settles.
    func recordScroll(_ photoID: UUID) {
        pendingAnchor = photoID.uuidString
        guard publicationTask == nil else { return }
        publicationTask = Task { [weak self] in
            try? await Task.sleep(for: Self.publicationDelay)
            guard !Task.isCancelled else { return }
            self?.publishPendingAnchor()
        }
    }

    /// Promotes the pending anchor. Explicit changes made in the meantime win
    /// because they clear `pendingAnchor`.
    func publishPendingAnchor() {
        guard let pendingAnchor else { return }
        setAnchor(pendingAnchor)
    }
}
