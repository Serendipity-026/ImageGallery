//
//  GridViewModel+Collaboration.swift
//  ImageGallery
//
//  Forwarding surface for the grid's collaborators. Each computed property
//  reads or writes the owning collaborator so call sites and observation keep
//  working unchanged while the state lives with the collaborator.
//

import Foundation

extension GridViewModel {
    /// Progress of an in-flight batch export; when non-nil the main window shows an export progress banner.
    var exportProgress: ExportProgress? {
        get { exportSession.progress }
        set { exportSession.progress = newValue }
    }

    /// The query actually used to derive the photo list. It intentionally lags behind the text in the search field.
    var presentedSearchText: String { searchPresenter.presentedText }

    // Keep the live position available to navigation immediately. Only the
    // published value invalidates SwiftUI and writes window restoration state.
    /// Live scroll position; does not invalidate SwiftUI until published.
    var pendingGridAnchor: String? { scrollAnchorTracker.pendingAnchor }
    /// Published anchor observed by window restoration and the content view.
    var publishedScrollAnchor: String? { scrollAnchorTracker.publishedAnchor }
    /// Effective anchor persisted to settings; setting it cancels pending scrolls.
    var scrollAnchorPhotoID: String? {
        get { scrollAnchorTracker.resolvedAnchor }
        set { scrollAnchorTracker.setAnchor(newValue) }
    }

    func recordGridScroll(_ id: UUID) {
        scrollAnchorTracker.recordScroll(id)
    }

    func publishGridScroll() {
        scrollAnchorTracker.publishPendingAnchor()
    }

    /// Per-photo reload tokens keep a rotation from restarting thumbnail tasks
    /// for every visible cell while still replacing the edited image promptly.
    var thumbnailRefreshTokens: [UUID: UInt] {
        get { thumbnailRefreshTracker.tokens }
        set { thumbnailRefreshTracker.tokens = newValue }
    }
    /// A compact observable revision for container update identities. The
    /// per-photo dictionary remains the leaf-cell reload key.
    var thumbnailRefreshRevision: UInt {
        get { thumbnailRefreshTracker.revision }
        set { thumbnailRefreshTracker.revision = newValue }
    }
}
