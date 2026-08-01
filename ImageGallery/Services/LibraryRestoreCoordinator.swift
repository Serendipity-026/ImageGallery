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
        let message: String
    }

    static func requestURL(for libraryRoot: URL) -> URL {
        libraryRoot.deletingLastPathComponent()
            .appendingPathComponent(".ImageGalleryRestoreRequest.json")
    }

    static func scheduleRestore(packageURL: URL, libraryRoot: URL) throws {
        let accessed = packageURL.startAccessingSecurityScopedResource()
        defer { if accessed { packageURL.stopAccessingSecurityScopedResource() } }
        _ = try LibraryBackupService.verifyPackage(at: packageURL)
        let bookmark = try packageURL.bookmarkData(
            options: [.withSecurityScope],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        let request = Request(version: 1, packageBookmark: bookmark, packagePath: packageURL.path)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(request).write(to: requestURL(for: libraryRoot), options: .atomic)
    }

    static func consumePendingRestore(
        libraryRoot: URL,
        defaults: UserDefaults
    ) -> StartupReport? {
        let url = requestURL(for: libraryRoot)
        guard let data = try? Data(contentsOf: url),
              let request = try? JSONDecoder().decode(Request.self, from: data),
              request.version == 1 else { return nil }
        // Consume once even on failure, preventing a corrupt package from
        // trapping every subsequent launch in the same restore attempt.
        try? FileManager.default.removeItem(at: url)

        var stale = false
        let resolved = try? URL(
            resolvingBookmarkData: request.packageBookmark,
            options: [.withSecurityScope],
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        )
        guard let packageURL = resolved, !stale else {
            return StartupReport(restored: false, message: "The backup permission is no longer valid.")
        }
        let accessed = packageURL.startAccessingSecurityScopedResource()
        defer { if accessed { packageURL.stopAccessingSecurityScopedResource() } }
        do {
            _ = try LibraryBackupService.restoreBackup(at: packageURL, libraryRoot: libraryRoot)
            removeTransientSQLiteSharedMemory(in: libraryRoot)
            let preferencesURL = libraryRoot.appendingPathComponent(LibraryBackupPreferences.fileName)
            if FileManager.default.fileExists(atPath: preferencesURL.path) {
                let preferences = try Data(contentsOf: preferencesURL)
                try LibraryBackupPreferences.apply(preferences, to: defaults)
                try FileManager.default.removeItem(at: preferencesURL)
            }
            return StartupReport(restored: true, message: "")
        } catch {
            return StartupReport(restored: false, message: error.localizedDescription)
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
