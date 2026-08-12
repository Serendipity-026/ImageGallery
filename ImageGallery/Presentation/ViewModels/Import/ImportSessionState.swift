//
//  ImportSessionState.swift
//  ImageGallery
//

import Foundation
import Observation

/// Owns one window's active import operation and its user-visible result.
///
/// `activeOperationID` remains the authority for progress and completion
/// callbacks, so a cancelled or replaced task cannot publish stale state.
@MainActor
@Observable
final class ImportSessionState {
    var progress: ImportProgress?
    var duplicateCheck: ImageImporter.DuplicateCheckResult?
    var pendingURLs: [URL] = []
    var lastReport: ImportReport?

    @ObservationIgnored var sourceURLs: [URL] = []
    @ObservationIgnored var startedAt: Date?

    @ObservationIgnored var task: Task<Void, Never>?
    @ObservationIgnored var activeOperationID: UUID?
}
