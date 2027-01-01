//
//  PhotoBrowsingAnchors.swift
//  ImageGallery
//
//  Scene-scoped per-context scroll anchors shared by the library content view.
//

import Foundation

enum PhotoBrowsingAnchors {
    static func restore(for selection: SidebarSelection?, stored: String, model: ContentViewModel) {
        let key = (selection ?? .all).browsingRestorationKey
        let anchors = decoded(stored)
        if let anchor = BrowsingAnchorRestorationPolicy.restoredAnchor(
            storedAnchor: anchors[key],
            legacyAnchor: model.grid.scrollAnchorPhotoID,
            hasStoredContexts: !anchors.isEmpty,
            isVisible: { id in model.grid.visiblePhotos.contains { $0.id == id } }
        ) {
            model.grid.scrollAnchorPhotoID = anchor
        } else {
            // A new scope starts predictably at its beginning. This also
            // replaces a stale anchor for a deleted or filtered-out photo.
            model.grid.scrollAnchorPhotoID = model.grid.visiblePhotos.first?.id.uuidString
        }
    }

    static func storing(_ photoID: String, for selection: SidebarSelection?, in stored: String) -> String {
        var anchors = decoded(stored)
        anchors[(selection ?? .all).browsingRestorationKey] = photoID
        // Bound this small scene-restoration payload: deleted albums and tags
        // must not accumulate an unbounded set of stale anchors.
        if anchors.count > 48 {
            anchors = Dictionary(anchors.sorted { $0.key < $1.key }.suffix(48), uniquingKeysWith: { _, latest in latest })
        }
        guard let data = try? JSONEncoder().encode(anchors),
              let encoded = String(data: data, encoding: .utf8) else { return stored }
        return encoded
    }

    private static func decoded(_ stored: String) -> [String: String] {
        guard let data = stored.data(using: .utf8),
              let anchors = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return anchors
    }
}
