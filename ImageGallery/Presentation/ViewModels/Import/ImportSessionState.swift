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
    var reports: [ImportReport] = []
    var unreadReportIDs: Set<UUID> = []
    var lastReport: ImportReport? {
        didSet {
            guard let report = lastReport, oldValue?.id != report.id else { return }
            reports.insert(report, at: 0)
            if reports.count > 50 { reports.removeLast(reports.count - 50) }
            unreadReportIDs.insert(report.id)
            unreadReportIDs.formIntersection(Set(reports.map(\.id)))
        }
    }

    @ObservationIgnored var sourceURLs: [URL] = []
    @ObservationIgnored var startedAt: Date?
    @ObservationIgnored var destinationFolder: Folder?
    @ObservationIgnored var downloadFailures: [ImportReport.Entry] = []
    @ObservationIgnored var webSources: [URL: WebImageImportRequest] = [:]
    @ObservationIgnored var webSessionID: UUID?
    var isWebImport: Bool { webSessionID != nil }

    @ObservationIgnored var task: Task<Void, Never>?
    @ObservationIgnored var activeOperationID: UUID?
}
