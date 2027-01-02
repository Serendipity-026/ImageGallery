//
//  ImageImporter+Types.swift
//  ImageGallery
//
//  Import types shared across the flow: the ImportProgress payload and ImportReport/ImportResult results.
//

import Foundation

// Import progress information.
// inserted: successfully imported count (excludes unsupported-format skips)
// failureCount: failure count (imports whose save returned an Error)
struct ImportProgress: Equatable, Sendable {
    enum Phase: Sendable { case preparing, downloading, checkingDuplicates, importing }
    var phase: Phase = .importing
    var current: Int = 0
    var total: Int = 0
    var inserted: Int = 0
    var failureCount: Int = 0
    var isImporting: Bool = false
    /// The user asked to stop. Keep the progress surface visible until the
    /// active task has published its final, durable cancellation result.
    var isCancelling: Bool = false
    var currentFilename: String? = nil

    var fraction: Double {
        total > 0 ? Double(current) / Double(total) : 0
    }
}

struct ImportReport: Identifiable, Equatable, Sendable {
    enum Outcome: String, Sendable {
        case imported
        case skipped
        case failed
        case cancelled
    }

    struct Entry: Identifiable, Equatable, Sendable {
        let id: UUID
        let filename: String
        let outcome: Outcome
        let reason: String?
        let retryRequest: WebImageImportRequest?

        init(filename: String, outcome: Outcome, reason: String? = nil, retryRequest: WebImageImportRequest? = nil) {
            id = UUID()
            self.filename = filename
            self.outcome = outcome
            self.reason = reason
            self.retryRequest = outcome == .failed ? retryRequest : nil
        }
    }

    let id: UUID
    let startedAt: Date
    let finishedAt: Date
    let entries: [Entry]
    let isWebImport: Bool

    init(startedAt: Date, finishedAt: Date = Date(), entries: [Entry], isWebImport: Bool = false) {
        id = UUID()
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.entries = entries
        self.isWebImport = isWebImport
        for entry in entries {
            switch entry.outcome {
            case .imported: importedCount += 1
            case .skipped: skippedCount += 1
            case .failed: failedCount += 1
            case .cancelled: cancelledCount += 1
            }
        }
    }

    private(set) var importedCount = 0
    private(set) var skippedCount = 0
    private(set) var failedCount = 0
    private(set) var cancelledCount = 0
    var offersFileReselection: Bool {
        !isWebImport && entries.contains { $0.outcome == .failed && $0.retryRequest == nil }
    }
}

/// Import result.
/// - inserted: successfully imported count (includes skipped unsupported formats — those are not failures)
/// - failures: (URL, Error) pairs — callers surface them as a toast
struct ImportResult: Sendable {
    let inserted: Int
    let failures: [(url: URL, error: Error)]
    let importedURLs: [URL]
    let skippedURLs: [URL]
    /// Sources that were not processed because the caller cancelled the run.
    let cancelledURLs: [URL]

    init(
        inserted: Int,
        failures: [(url: URL, error: Error)],
        importedURLs: [URL] = [],
        skippedURLs: [URL] = [],
        cancelledURLs: [URL] = []
    ) {
        self.inserted = inserted
        self.failures = failures
        self.importedURLs = importedURLs
        self.skippedURLs = skippedURLs
        self.cancelledURLs = cancelledURLs
    }

    var hasFailures: Bool { !failures.isEmpty }
    var failureCount: Int { failures.count }
    var wasCancelled: Bool { !cancelledURLs.isEmpty }
}
