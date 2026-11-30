import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct ImportOperationJournalTests {
    private func makeStorage() -> (PhotoStorage, URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ImportOperationJournalTests/\(UUID().uuidString)", isDirectory: true)
        return (PhotoStorage(rootDirectory: root), root)
    }

    private func makeContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: configuration
        )
    }

    @Test func recoveryDeletesJournaledFileWithoutPhotoRecord() async throws {
        let (storage, root) = makeStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source.jpg")
        try Data("image".utf8).write(to: source)
        let destination = try storage.makeImportDestination(for: source)
        let journal = try ImportOperationJournal(storage: storage)
        try await journal.recordPlannedDestination(destination)
        try storage.copyImportFile(from: source, to: destination)

        let container = try makeContainer()
        let result = withExtendedLifetime(container) {
            ImportOperationJournal.recoverIncompleteOperations(
                storage: storage,
                modelContext: container.mainContext
            )
        }

        #expect(!FileManager.default.fileExists(atPath: destination.path))
        #expect(result.deletedOrphanFiles == 1)
        #expect(result.recoveredOperations == 1)
    }

    @Test func recoveryRetainsJournaledFileWithPhotoRecord() async throws {
        let (storage, root) = makeStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source.jpg")
        try Data("image".utf8).write(to: source)
        let destination = try storage.makeImportDestination(for: source)
        let journal = try ImportOperationJournal(storage: storage)
        try await journal.recordPlannedDestination(destination)
        try storage.copyImportFile(from: source, to: destination)

        let container = try makeContainer()
        let result = try withExtendedLifetime(container) {
            let context = container.mainContext
            context.insert(Photo(filename: "source.jpg", fileURL: destination, fileSize: 5, width: 1, height: 1))
            try context.save()
            return ImportOperationJournal.recoverIncompleteOperations(storage: storage, modelContext: context)
        }

        #expect(FileManager.default.fileExists(atPath: destination.path))
        #expect(result.deletedOrphanFiles == 0)
        #expect(result.recoveredOperations == 1)
    }

    @Test func unreadableJournalDirectoryIsReportedInsteadOfSilentlySkipped() throws {
        let (storage, root) = makeStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        // A regular file where the journal directory belongs makes
        // contentsOfDirectory fail. That must not look like "nothing pending".
        let journalDirectory = storage.photosDirectory.deletingLastPathComponent()
            .appendingPathComponent("ImportOperations", isDirectory: true)
        try Data("blocked".utf8).write(to: journalDirectory)
        let container = try makeContainer()

        let result = withExtendedLifetime(container) {
            ImportOperationJournal.recoverIncompleteOperations(
                storage: storage,
                modelContext: container.mainContext
            )
        }

        #expect(result.journalDirectoryUnreadable)
        #expect(result.recoveredOperations == 0)
        #expect(result.deletedOrphanFiles == 0)
    }
}
