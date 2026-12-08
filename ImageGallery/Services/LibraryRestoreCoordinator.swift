import Foundation

/// Persists a user-approved restore request and consumes it before SwiftData
/// opens. This avoids replacing a live SQLite store.
nonisolated enum LibraryRestoreCoordinator {
    private struct Request: Codable {
        let version: Int
        let packageBookmark: Data
        let packagePath: String
    }

    struct StartupReport: Sendable, Equatable {
        let restored: Bool
        let preferencesRestored: Bool
        let message: String
    }

    static func requestURL(for libraryRoot: URL) -> URL {
        libraryRoot.deletingLastPathComponent()
            .appendingPathComponent(".ImageGalleryRestoreRequest.json")
    }

    /// Cancels a request that was scheduled during the current settings
    /// interaction. A cancelled preflight must never be consumed as a restore
    /// on a later launch.
    static func cancelScheduledRestore(libraryRoot: URL) {
        try? FileManager.default.removeItem(at: requestURL(for: libraryRoot))
    }

    static func scheduleRestore(
        packageURL: URL,
        libraryRoot: URL,
        isCancelled: @Sendable () -> Bool = { false },
        progress: @Sendable (LibraryBackupService.Progress) -> Void = { _ in }
    ) throws {
        let accessed = packageURL.startAccessingSecurityScopedResource()
        defer { if accessed { packageURL.stopAccessingSecurityScopedResource() } }
        _ = try LibraryBackupService.verifyPackage(
            at: packageURL,
            isCancelled: isCancelled,
            progress: progress
        )
        guard !isCancelled() else { throw LibraryBackupService.ServiceError.cancelled }
        let bookmark = try packageURL.bookmarkData(
            options: [.withSecurityScope],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        let request = Request(version: 1, packageBookmark: bookmark, packagePath: packageURL.path)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(request).write(to: requestURL(for: libraryRoot), options: .atomic)
    }

    @MainActor static func consumePendingRestore(
        libraryRoot: URL,
        defaults: UserDefaults,
        removeRequest: (URL) throws -> Void = { try FileManager.default.removeItem(at: $0) }
    ) -> StartupReport? {
        let url = requestURL(for: libraryRoot)
        guard let data = try? Data(contentsOf: url),
              let request = try? JSONDecoder().decode(Request.self, from: data),
              request.version == 1 else { return nil }
        // Consume once even on failure, preventing a corrupt package from
        // trapping every subsequent launch in the same restore attempt.
        do {
            try removeRequest(url)
        } catch {
            return StartupReport(restored: false, preferencesRestored: false, message: error.localizedDescription)
        }

        var stale = false
        let resolved = try? URL(
            resolvingBookmarkData: request.packageBookmark,
            options: [.withSecurityScope],
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        )
        guard let packageURL = resolved, !stale else {
            return StartupReport(
                restored: false,
                preferencesRestored: false,
                message: "The backup permission is no longer valid."
            )
        }
        let accessed = packageURL.startAccessingSecurityScopedResource()
        defer { if accessed { packageURL.stopAccessingSecurityScopedResource() } }
        do {
            _ = try LibraryBackupService.restoreBackup(
                at: packageURL, libraryRoot: libraryRoot,
                validateReplacement: { root in
                    try LibraryRestoreValidationProcess.validate(
                        root: root,
                        databaseFilename: AppRuntimeEnvironment.persistentStoreURL().lastPathComponent,
                        destinationRoot: libraryRoot
                    )
                }
            )
            removeTransientSQLiteSharedMemory(in: libraryRoot)
            let preferencesURL = libraryRoot.appendingPathComponent(LibraryBackupPreferences.fileName)
            var preferencesRestored = true
            if FileManager.default.fileExists(atPath: preferencesURL.path) {
                do {
                    let preferences = try Data(contentsOf: preferencesURL)
                    try LibraryBackupPreferences.apply(preferences, to: defaults)
                } catch {
                    // The database and files are already installed at this
                    // point. Preserve that successful outcome and surface a
                    // partial-success warning instead of reporting the whole
                    // restore as failed.
                    preferencesRestored = false
                }
                // Preferences are an import artifact, never a runtime source
                // of truth. Remove an invalid copy too, so it cannot silently
                // propagate into the next backup.
                try? FileManager.default.removeItem(at: preferencesURL)
            }
            return StartupReport(
                restored: true,
                preferencesRestored: preferencesRestored,
                message: ""
            )
        } catch {
            return StartupReport(
                restored: false,
                preferencesRestored: false,
                message: error.localizedDescription
            )
        }
    }

    private static func removeTransientSQLiteSharedMemory(in root: URL) {
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey]
        ) else { return }
        for case let url as URL in enumerator where url.lastPathComponent.hasSuffix(".store-shm") {
            try? FileManager.default.removeItem(at: url)
        }
    }
}
