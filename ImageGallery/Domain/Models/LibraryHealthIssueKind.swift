//
//  LibraryHealthIssueKind.swift
//  ImageGallery
//
//  Vocabulary shared by the library health service and its UI presentation.
//

import Foundation

enum LibraryHealthIssueKind: String, CaseIterable, Sendable {
    case missingOriginal
    case filenameMismatch
    case orphanMetadata
    case orphanAlbumMembership
    case invalidCaptureDateSource
    case invalidRating

    var isRepairable: Bool {
        self != .missingOriginal
    }
}
