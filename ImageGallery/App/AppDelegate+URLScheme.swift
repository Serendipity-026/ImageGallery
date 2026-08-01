//
//  AppDelegate+URLScheme.swift
//  ImageGallery
//
//  Handles imagegallery://open?photoId=UUID deep links.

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
        }
    }

}
