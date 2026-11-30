import Foundation
import Testing
@testable import ImageGallery

@Suite("Library restore transaction journal", .serialized)
struct LibraryRestoreTransactionTests {
    private func temporaryBase() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("RestoreTx_" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func journalAndPreviousPathsLiveBesideLibraryRoot() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        let id = UUID()
        #expect(try LibraryRestoreTransaction.journalURL(for: root).path
            == base.appendingPathComponent(".Lib.ImageGalleryRestoreTransaction.json").path)
        #expect(try LibraryRestoreTransaction.previousURL(for: root, id: id).path
            == base.appendingPathComponent("." + id.uuidString + ".restore-previous").path)
    }

    @Test func beginRefusesASecondUnresolvedTransaction() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try LibraryRestoreTransaction.begin(root: root, id: UUID())
        #expect(throws: LibraryRestoreTransaction.RecoveryError.self) {
            try LibraryRestoreTransaction.begin(root: root, id: UUID())
        }
    }

    @Test func permitsValidationOnlyForThePreparedStagingDirectory() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let id = UUID()
        let staging = base.appendingPathComponent("." + id.uuidString + ".restore-staging", isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)

        #expect(try LibraryRestoreTransaction.permitsValidation(staging: staging, root: root) == false)
        try LibraryRestoreTransaction.begin(root: root, id: id)
        #expect(try LibraryRestoreTransaction.permitsValidation(staging: staging, root: root) == true)

        let other = base.appendingPathComponent(".other.restore-staging", isDirectory: true)
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        #expect(try LibraryRestoreTransaction.permitsValidation(staging: other, root: root) == false)

        try LibraryRestoreTransaction.markInstalled(root: root)
        #expect(try LibraryRestoreTransaction.permitsValidation(staging: staging, root: root) == false)
    }

    @Test func commitRemovesJournalAndPreviousCopy() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let id = UUID()
        let previous = LibraryRestoreTransaction.previousURL(for: root, id: id)
        try FileManager.default.createDirectory(at: previous, withIntermediateDirectories: true)
        try LibraryRestoreTransaction.begin(root: root, id: id)
        try LibraryRestoreTransaction.markInstalled(root: root)
        try LibraryRestoreTransaction.commit(root: root)
        #expect(FileManager.default.fileExists(atPath: root.path))
        #expect(FileManager.default.fileExists(atPath: previous.path) == false)
        #expect(FileManager.default.fileExists(atPath: LibraryRestoreTransaction.journalURL(for: root).path) == false)
    }

    @Test func commitWithoutJournalIsNoOpAndMissingRootFailsClosed() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try LibraryRestoreTransaction.commit(root: root)

        let id = UUID()
        try LibraryRestoreTransaction.begin(root: root, id: id)
        try LibraryRestoreTransaction.markInstalled(root: root)
        try FileManager.default.removeItem(at: root)
        #expect(throws: LibraryRestoreTransaction.RecoveryError.self) {
            try LibraryRestoreTransaction.commit(root: root)
        }
    }

    @Test func recoverRollsBackAnUnconfirmedInstall() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("old".utf8).write(to: root.appendingPathComponent("old.txt"))
        let id = UUID()
        try LibraryRestoreTransaction.begin(root: root, id: id)
        let previous = LibraryRestoreTransaction.previousURL(for: root, id: id)
        try FileManager.default.moveItem(at: root, to: previous)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("new".utf8).write(to: root.appendingPathComponent("new.txt"))
        try LibraryRestoreTransaction.markInstalled(root: root)

        try LibraryRestoreTransaction.recover(root: root)

        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("old.txt").path))
        #expect(FileManager.default.fileExists(atPath: previous.path) == false)
        #expect(FileManager.default.fileExists(atPath: LibraryRestoreTransaction.journalURL(for: root).path) == false)
        let quarantined = try FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasSuffix(".restore-unconfirmed") }
        #expect(quarantined.count == 1)
        #expect(FileManager.default.fileExists(atPath: quarantined[0].appendingPathComponent("new.txt").path))
    }

    @Test func recoverKeepsAValidatedFirstInstallWithNoPreviousLibrary() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        let id = UUID()
        try LibraryRestoreTransaction.begin(root: root, id: id)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("new".utf8).write(to: root.appendingPathComponent("new.txt"))
        try LibraryRestoreTransaction.markInstalled(root: root)

        try LibraryRestoreTransaction.recover(root: root)

        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("new.txt").path))
        #expect(FileManager.default.fileExists(atPath: LibraryRestoreTransaction.journalURL(for: root).path))
    }

    @Test func recoverCommittedRecordCleansPreviousCopyWithoutTouchingRoot() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let id = UUID()
        let previous = LibraryRestoreTransaction.previousURL(for: root, id: id)
        try FileManager.default.createDirectory(at: previous, withIntermediateDirectories: true)
        let record: [String: Any] = [
            "version": 1, "id": id.uuidString, "hadPrevious": true, "phase": "committed"
        ]
        let data = try JSONSerialization.data(withJSONObject: record)
        try data.write(to: LibraryRestoreTransaction.journalURL(for: root))

        try LibraryRestoreTransaction.recover(root: root)

        #expect(FileManager.default.fileExists(atPath: root.path))
        #expect(FileManager.default.fileExists(atPath: previous.path) == false)
        #expect(FileManager.default.fileExists(atPath: LibraryRestoreTransaction.journalURL(for: root).path) == false)
    }

    @Test func malformedJournalFailsClosed() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: LibraryRestoreTransaction.journalURL(for: root))
        #expect(throws: LibraryRestoreTransaction.RecoveryError.self) {
            try LibraryRestoreTransaction.recover(root: root)
        }
        #expect(throws: LibraryRestoreTransaction.RecoveryError.self) {
            try LibraryRestoreTransaction.begin(root: root, id: UUID())
        }
    }
}
