//
//  AppDelegate+URLScheme.swift
//  ImageGallery
//
//  Handles imagegallery://open?photoId=UUID and the Safari web-collection link.

import AppKit
import os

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
            ExternalCommandBridge.post(.importWebImage(request))
        }
    }

    static func webImageImportRequest(from url: URL) -> WebImageImportRequest? {
        guard url.scheme == "imagegallery",
              url.host == "web-import",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let imageURLString = components.queryItems?.first(where: { $0.name == "imageURL" })?.value,
              let imageURL = URL(string: imageURLString) else {
            return nil
        }
        let pageURL = components.queryItems?
            .first(where: { $0.name == "pageURL" })?
            .value
            .flatMap(URL.init(string:))
        return WebImageImportRequest(imageURL: imageURL, sourcePageURL: pageURL)
    }
}
