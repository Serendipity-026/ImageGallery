//
//  AppDelegate+URLScheme.swift
//  ImageGallery
//
//  Handles imagegallery://open?photoId=UUID and the Safari web-collection link.

import AppKit
import os

extension Notification.Name {
    /// A web-import request that is waiting for explicit user confirmation.
    static let pendingWebImageImport = Notification.Name(
        "com.iridescent.ImageGallery.pendingWebImageImport"
    )
}

extension AppDelegate {
    static func handleOpenURL(_ url: URL) {
        guard url.scheme == "imagegallery" else { return }
        if url.host == "open",
           let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let photoId = components.queryItems?.first(where: { $0.name == "photoId" })?.value,
           let id = UUID(uuidString: photoId) {
            PendingPhotoOpenRequestStore.save(.photoID(id))
            ExternalCommandBridge.post(.selectPhoto(id))
            Logger.app.info("imagegallery://open?photoId=\(photoId, privacy: .public) — pending")
        } else if let request = webImageImportRequest(from: url) {
            // Any local process can open this URL scheme. Never start a
            // download or write to the library without explicit confirmation.
            NotificationCenter.default.post(name: .pendingWebImageImport, object: request)
        }
    }

    static func webImageImportRequest(from url: URL) -> WebImageImportRequest? {
        guard url.scheme == "imagegallery",
              url.host == "web-import",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems,
              !queryItems.isEmpty else { return nil }

        // Reject unknown keys, duplicate keys and oversized values.
        let allowedKeys: Set<String> = ["imageURL", "pageURL"]
        var values: [String: String] = [:]
        for item in queryItems {
            guard allowedKeys.contains(item.name),
                  values[item.name] == nil,
                  let value = item.value,
                  value.utf8.count <= RemoteImageHostPolicy.maximumURLLength else { return nil }
            values[item.name] = value
        }

        guard let imageURLString = values["imageURL"],
              let imageURL = URL(string: imageURLString) else { return nil }
        let pageURL = values["pageURL"].flatMap(URL.init(string:))
        return WebImageImportRequest(imageURL: imageURL, sourcePageURL: pageURL)
    }
}
