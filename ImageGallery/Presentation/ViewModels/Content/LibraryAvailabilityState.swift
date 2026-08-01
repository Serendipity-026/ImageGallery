//
//  LibraryAvailabilityState.swift
//  ImageGallery
//

import Foundation
import Observation

/// Window-scoped health snapshot for original photo files.
@MainActor
@Observable
final class LibraryAvailabilityState {
    var unavailablePhotoIDs: Set<UUID> = []
}
