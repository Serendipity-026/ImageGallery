//
//  ImportViewModel.swift
//  ImageGallery
//
//  Import business model for starting imports, drag-and-drop import,
//  duplicate detection, batch import, and progress tracking.
//
//  Key constraints:
//    - @MainActor + @Observable + final class (same as ContentViewModel / GridViewModel)
//    - Dependencies only exposes the context, target album, and error output needed for import
//    - Dependencies also provides error and Toast output
//
//  Not in ImportViewModel (still in ContentViewModel / GridViewModel):
//    - sidebarSelection / filterState / viewMode / window (Core)
//    - selection / visiblePhotos / batch ops / smartFolder (GridViewModel)
//    - toastQueue / undoManager / enqueueToast (Core services)
//

import Foundation
import SwiftData
import SwiftUI

/// Import business model — start, drop, duplicate detection, batch import, and progress.
@MainActor
@Observable
final class ImportViewModel {
    struct Dependencies {
        struct Context {
            let modelContext: @MainActor () -> ModelContext?
            let currentFolder: @MainActor () -> Folder?

            static let disconnected = Context(
                modelContext: { nil },
                currentFolder: { nil }
            )
        }

        struct Feedback {
            let presentError: GalleryErrorSink
            let enqueueToast: ToastSink

            static let disconnected = Feedback(
                presentError: .disconnected,
                enqueueToast: .disconnected
            )
        }

        let context: Context
        let feedback: Feedback

        static let disconnected = Dependencies(
            context: .disconnected,
            feedback: .disconnected
        )
    }

    /// Narrow collaboration boundary supplied by the owning window model.
    @ObservationIgnored var dependencies: Dependencies

    /// UserSettings reference; startImport reads defaultImportLocation and other import settings.
    @ObservationIgnored let settings: UserSettings

    /// App-managed originals storage supplied by the owning window model.
    @ObservationIgnored let photoStorage: PhotoStorage

    @ObservationIgnored var webDownload: @Sendable (WebImageImportRequest) async throws -> URL = WebImageDownloadService
        .download

    /// Window-scoped operation state. Public compatibility bridges below keep
    /// views and callers independent from this container's implementation.
    let sessionState = ImportSessionState()

    // MARK: - Import state fields

    /// Import progress.
    var importProgress: ImportProgress? {
        get { sessionState.progress }
        set {
            // A late progress callback cannot turn a cancellation back into a running job.
            guard sessionState.progress?.isCancelling != true || newValue == nil else { return }
            sessionState.progress = newValue
        }
    }
    var importDuplicateCheck: ImageImporter.DuplicateCheckResult? {
        get { sessionState.duplicateCheck }
        set { sessionState.duplicateCheck = newValue }
    }
    var pendingImportURLs: [URL] {
        get { sessionState.pendingURLs }
        set { sessionState.pendingURLs = newValue }
    }
    var lastImportReport: ImportReport? {
        get { sessionState.lastReport }
        set { sessionState.lastReport = newValue }
    }
    var importSessionSourceURLs: [URL] {
        get { sessionState.sourceURLs }
        set { sessionState.sourceURLs = newValue }
    }
    var importSessionStartedAt: Date? {
        get { sessionState.startedAt }
        set { sessionState.startedAt = newValue }
    }
    /// Current import task; cancelImport uses it to interrupt an in-flight import.
    var currentImportTask: Task<Void, Never>? {
        get { sessionState.task }
        set { sessionState.task = newValue }
    }
    /// Every progress/result callback must match this token. A cancelled older
    /// task must never clear or overwrite the state of a newer import.
    var activeImportOperationID: UUID? {
        get { sessionState.activeOperationID }
        set { sessionState.activeOperationID = newValue }
    }
    // MARK: - Init

    init(
        settings: UserSettings,
        photoStorage: PhotoStorage = .shared,
        dependencies: Dependencies = .disconnected
    ) {
        self.settings = settings
        self.photoStorage = photoStorage
        self.dependencies = dependencies
    }
    // MARK: - Starting import (in +Core.swift / Web/ImportWebCoordinator.swift)
    // MARK: - Duplicate detection (in +Operations.swift / +Duplicates.swift)
    // MARK: - Actual import (in +Execution.swift)
    // MARK: - Drop import (in +Drop.swift)
    // MARK: - Session start and teardown (in +Session.swift)
}
