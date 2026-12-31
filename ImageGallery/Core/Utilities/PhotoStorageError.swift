//
//  PhotoStorageError.swift
//  ImageGallery
//
//  File-safety errors raised by managed-photo storage mutations and by the
//  LibraryBackupActivity gate. Kept in Core so Domain rotation can share the
//  gate without depending on Services.
//

import Foundation

enum PhotoStorageError: LocalizedError {
    case backupInProgress
    case initializationFailed(String)
    case copyFailed(URL, Error)
    case deleteFailed(URL, Error)
    case invalidManagedPhotoFile(URL)
    case invalidManagedPhotoDestination(URL)
    case invalidDeletionStagingFile(URL)
    case invalidDeletionStagingDestination(URL)

    var errorDescription: String? {
        switch self {
        case .backupInProgress:
            return "The library is being backed up. Please try again when it finishes."
        default:
            return nil
        }
    }
}
