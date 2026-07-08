//
//  ImageGalleryApp+Notifications.swift
//  ImageGallery
//
//  App-level notification names for lower-level operations that cannot use
//  direct focused command actions.
//

import Foundation

extension Notification.Name {
    static let photoMetadataUpdateFailed = Notification.Name("com.iridescent.ImageGallery.photoMetadataUpdateFailed")
    static let photoFolderMoveFailed = Notification.Name("com.iridescent.ImageGallery.photoFolderMoveFailed")
}
