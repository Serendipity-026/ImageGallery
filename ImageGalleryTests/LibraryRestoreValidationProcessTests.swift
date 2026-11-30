import Foundation
import Testing
@testable import ImageGallery

@MainActor
@Suite("Library restore preflight process", .serialized)
struct LibraryRestoreValidationProcessTests {
    private func temporaryBase() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("RestorePreflight_" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func validateRejectsAMissingExecutable() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        #expect(throws: LibraryBackupService.ServiceError.invalidPackage) {
            try LibraryRestoreValidationProcess.validate(
                root: base.appendingPathComponent("staging", isDirectory: true),
                databaseFilename: "ImageGallery.store",
                destinationRoot: root,
                executableURL: nil
            )
        }
    }

    @Test func validateRejectsAStagingDirectoryTheJournalDoesNotOwn() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try LibraryRestoreTransaction.begin(root: root, id: UUID())
        let staging = base.appendingPathComponent(".other.restore-staging", isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        #expect(throws: LibraryBackupService.ServiceError.invalidPackage) {
            try LibraryRestoreValidationProcess.validate(
                root: staging,
                databaseFilename: "ImageGallery.store",
                destinationRoot: root,
                executableURL: URL(fileURLWithPath: "/usr/bin/true")
            )
        }
    }

    @Test func validateRunsThePreflightProcessForAnOwnedStagingDirectory() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let id = UUID()
        try LibraryRestoreTransaction.begin(root: root, id: id)
        let staging = base.appendingPathComponent("." + id.uuidString + ".restore-staging", isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        try LibraryRestoreValidationProcess.validate(
            root: staging,
            databaseFilename: "ImageGallery.store",
            destinationRoot: root,
            executableURL: URL(fileURLWithPath: "/usr/bin/true")
        )
    }
}
