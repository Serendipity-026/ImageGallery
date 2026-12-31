//
//  DuplicateKeepReason.swift
//  ImageGallery
//
//  Why a duplicate group kept a particular photo.
//

import Foundation

enum DuplicateKeepReason: String, CaseIterable, Sendable {
    case availableOriginal
    case higherRating
    case richerMetadata
    case newerImport
}
