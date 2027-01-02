//
//  LibraryRestoreCoordinator.swift
//  ImageGallery
//
//  Persists and consumes user-approved restore requests before SwiftData opens.
//

import Foundation

/// Persists a user-approved restore request and consumes it before SwiftData
/// opens. This avoids replacing a live SQLite store.
nonisolated enum LibraryRestoreCoordinator {
    struct CancellationFailure: LocalizedError {
        var errorDescription: String? {
            String(localized: "restoreCancellationFailed", defaultValue: "无法取消待执行的恢复。请勿重新启动应用，检查图库目录权限后重试。")
        }
    }
    private struct Request: Codable {
        let version: Int
        let packageBookmark: Data
        let packagePath: String
    }

    struct StartupReport: Sendable, Equatable {
        let restored: Bool
        var preferencesRestored: Bool
        let message: String
    }

    static func requestURL(for libraryRoot: URL) -> URL {
        libraryRoot.deletingLastPathComponent()
            .appendingPathComponent(".ImageGalleryRestoreRequest.json")
    }

    /// Cancels a request that was scheduled during the current settings
    /// interaction. A cancelled preflight must never be consumed as a restore
    /// on a later launch.
    static func cancelScheduledRestore(
        libraryRoot: URL,
        removeRequest: (URL) throws -> Void = { try FileManager.default.removeItem(at: $0) }
    ) throws {
        do {
            try removeRequest(requestURL(for: libraryRoot))
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
            return
        } catch {
            throw CancellationFailure()
        }
    }

    /// A cancellable preflight has no persistent side effects. Publication and
    /// termination run in one MainActor turn, serialized with the Cancel action.
    struct PreparedRestore: Sendable {
        fileprivate let data: Data

        @MainActor func publish(libraryRoot: URL) throws {
            try Task.checkCancellation()
            try data.write(to: requestURL(for: libraryRoot), options: .atomic)
        }
    }

    static func prepareRestore(
        packageURL: URL,
        isCancelled: @Sendable () -> Bool = { false },
        progress: @Sendable (LibraryBackupService.Progress) -> Void = { _ in }
    ) throws -> PreparedRestore {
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
        let request = Request(version: 2, packageBookmark: bookmark, packagePath: packageURL.path)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return PreparedRestore(data: try encoder.encode(request))
    }

    @MainActor static func consumePendingRestore(
        libraryRoot: URL,
        removeRequest: (URL) throws -> Void = { try FileManager.default.removeItem(at: $0) }
    ) -> StartupReport? {
        let url = requestURL(for: libraryRoot)
        guard let data = try? Data(contentsOf: url),
            let request = try? JSONDecoder().decode(Request.self, from: data),
            [1, 2].contains(request.version)
        else { return nil }
        // Consume once even on failure, preventing a corrupt package from
        // trapping every subsequent launch in the same restore attempt.
        do {
            try removeRequest(url)
        } catch {
            return StartupReport(restored: false, preferencesRestored: false, message: error.localizedDescription)
        }

        // V1 was persisted before the final cancellation check. Even a valid
        // bookmark may belong to a cancelled request whose deletion failed.
        guard request.version == 2 else {
            return StartupReport(
                restored: false, preferencesRestored: false,
                message: String(localized: "restoreLegacyRequest", defaultValue: "旧版恢复请求已失效，图库未更改。如需恢复，请在设置中重新选择备份。")
            )
        }

        guard let packageURL = resolvePackageURL(request.packageBookmark) else {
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
            return StartupReport(restored: true, preferencesRestored: false, message: "")
        } catch {
            return StartupReport(
                restored: false,
                preferencesRestored: false,
                message: error.localizedDescription
            )
        }
    }

    /// Resolves the stored security-scoped bookmark, rejecting stale data.
    private static func resolvePackageURL(_ bookmark: Data) -> URL? {
        var stale = false
        let resolved = try? URL(
            resolvingBookmarkData: bookmark,
            options: [.withSecurityScope],
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        )
        guard let resolved, !stale else { return nil }
        return resolved
    }

    /// Called only for a durably committed directory swap. Replay is safe if
    /// startup was interrupted between applying defaults and removing the file.
    @MainActor static func finishPreferences(root: URL, defaults: UserDefaults) throws -> Bool {
        let url = root.appendingPathComponent(LibraryBackupPreferences.fileName)
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return true
        }
        do {
            try LibraryBackupPreferences.apply(data, to: defaults)
        } catch {
            try FileManager.default.removeItem(at: url)
            return false
        }
        try FileManager.default.removeItem(at: url)
        return true
    }

    private static func removeTransientSQLiteSharedMemory(in root: URL) {
        guard
            let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: [.isRegularFileKey]
            )
        else { return }
        for case let url as URL in enumerator where url.lastPathComponent.hasSuffix(".store-shm") {
            try? FileManager.default.removeItem(at: url)
        }
    }
}
