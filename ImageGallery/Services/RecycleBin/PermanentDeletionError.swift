//
//  PermanentDeletionError.swift
//  ImageGallery
//

import Foundation

/// The presentation layer creates the localized message on the main actor;
/// this error is then safe to carry through nonisolated transaction code.
nonisolated struct PermanentDeletionError: LocalizedError, Sendable {
    let message: String

    nonisolated var errorDescription: String? { message }
}
