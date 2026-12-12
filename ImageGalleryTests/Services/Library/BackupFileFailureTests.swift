import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct BackupFileFailureTests {
    private let fm = FileManager.default

    private func makeLibrary(in base: URL) throws -> URL {
        let root = base.appendingPathComponent("Source", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let container = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: ModelConfiguration(url: root.appendingPathComponent("ImageGallery.store"))
        )
        try container.mainContext.save()
        return root
    }

    @Test func inaccessibleSubdirectoryMustNotProduceIncompleteBackup() throws {
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: base) }
        let root = try makeLibrary(in: base)
        let photos = root.appendingPathComponent("Photos", isDirectory: true)
        try fm.createDirectory(at: photos, withIntermediateDirectories: true)
        let original = photos.appendingPathComponent("sample.jpg")
        try Data("source".utf8).write(to: original)
        let backup = base.appendingPathComponent("Backup")
        try fm.setAttributes([.posixPermissions: 0], ofItemAtPath: photos.path)
        defer { try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: photos.path) }
        #expect(throws: (any Error).self) {
            _ = try LibraryBackupService.createBackup(libraryRoot: root, destination: backup)
        }
        #expect(!fm.fileExists(atPath: backup.path))
        try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: photos.path)
        #expect(try Data(contentsOf: original) == Data("source".utf8))
        _ = try LibraryBackupService.createBackup(libraryRoot: root, destination: backup)
        #expect(try Data(contentsOf: backup.appendingPathComponent("Library/Photos/sample.jpg")) == Data("source".utf8))
    }

    @Test(arguments: [true, false])
    func changedPayloadAfterVerificationNeverReplacesLiveLibrary(missing: Bool) throws {
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: base) }
        let root = try makeLibrary(in: base)
        let original = root.appendingPathComponent("asset.jpg")
        try Data("source".utf8).write(to: original)
        let backup = base.appendingPathComponent("Backup")
        _ = try LibraryBackupService.createBackup(libraryRoot: root, destination: backup)
        let file = backup.appendingPathComponent("Library/asset.jpg")
        try Data("live".utf8).write(to: original)
        #expect(throws: LibraryBackupService.ServiceError.self) {
            _ = try LibraryBackupService.restoreBackup(
                at: backup, libraryRoot: root,
                availableCapacity: { _ in
                    // The external volume changes after verification, before copying.
                    if missing { try FileManager.default.removeItem(at: file) }
                    else { try Data("edited".utf8).write(to: file) }
                    return Int64.max
                },
                validateReplacement: { _ in Issue.record("Invalid staging tree reached store validation") }
            )
        }
        #expect(try Data(contentsOf: original) == Data("live".utf8))
        #expect(!fm.fileExists(atPath: LibraryRestoreTransaction.journalURL(for: root).path))
    }
}
