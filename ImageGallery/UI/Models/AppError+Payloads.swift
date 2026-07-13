//
//  AppError+Payloads.swift
//  ImageGallery
//
//  Notification payloads for routing metadata-save failures to GalleryError.
//

import Foundation

// MARK: - Photo Metadata

struct PhotoMetadataUpdateError: Sendable {
    let operation: PhotoMetadataOperation
    let underlying: Error
}

// MARK: - Photo Folder Move

struct PhotoFolderMoveError: Sendable {
    let operation: PhotoFolderMoveOperation
    let folderName: String?  // assign 时有, remove 时 nil
    let underlying: Error
}
