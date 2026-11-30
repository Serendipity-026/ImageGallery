import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct FileOperationRecoveryJournalTests {
    private func makeStorage() -> (PhotoStorage, URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("FileOperationRecoveryJournalTests/\(UUID().uuidString)", isDirectory: true)
        return (PhotoStorage(rootDirectory: root), root)
    }

    private func makeContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: configuration
        )
    }

    @Test func renameRecoveryRestoresDiskWhenMetadataWasNotSaved() throws {
        let (storage, root) = makeStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = storage.photosDirectory.appendingPathComponent("before.jpg")
        let destination = storage.photosDirectory.appendingPathComponent("after.jpg")
        try Data("image".utf8).write(to: source)
        let container = try makeContainer()
        let context = container.mainContext
        let photo = Photo(filename: "before.jpg", fileURL: source, fileSize: 5, width: 1, height: 1)
        context.insert(photo)
        try context.save()
        _ = try FileOperationRecoveryJournal.rename(storage: storage, entries: [
            .init(photoID: photo.id, sourceURL: source, destinationURL: destination)
        ])
        try FileManager.default.moveItem(at: source, to: destination)

        let result = withExtendedLifetime(container) {
            FileOperationRecoveryJournal.recoverIncompleteOperations(storage: storage, modelContext: context)
        }

        #expect(FileManager.default.fileExists(atPath: source.path))
        #expect(!FileManager.default.fileExists(atPath: destination.path))
        #expect(result.recoveredOperations == 1)
        #expect(result.retainedOperations == 0)
    }

    @Test func renameRecoveryKeepsCommittedRename() throws {
        let (storage, root) = makeStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let source = storage.photosDirectory.appendingPathComponent("before.jpg")
        let destination = storage.photosDirectory.appendingPathComponent("after.jpg")
        try Data("image".utf8).write(to: source)
        let container = try makeContainer()
        let context = container.mainContext
        let photo = Photo(filename: "before.jpg", fileURL: source, fileSize: 5, width: 1, height: 1)
        context.insert(photo)
        try context.save()
        _ = try FileOperationRecoveryJournal.rename(storage: storage, entries: [
            .init(photoID: photo.id, sourceURL: source, destinationURL: destination)
        ])
        try FileManager.default.moveItem(at: source, to: destination)
        photo.filename = "after.jpg"
        photo.fileURL = destination
        try context.save()

        let result = withExtendedLifetime(container) {
            FileOperationRecoveryJournal.recoverIncompleteOperations(storage: storage, modelContext: context)
        }

        #expect(FileManager.default.fileExists(atPath: destination.path))
        #expect(result.recoveredOperations == 1)
    }

    @Test func permanentDeletionRecoveryRemovesStagedFileAfterMetadataCommit() throws {
        let (storage, root) = makeStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let original = storage.photosDirectory.appendingPathComponent("delete.jpg")
        try Data("image".utf8).write(to: original)
        let staged = try storage.makeDeletionStagingDestination(for: original)
        let container = try makeContainer()
        let context = container.mainContext
        let photo = Photo(filename: "delete.jpg", fileURL: original, fileSize: 5, width: 1, height: 1)
        context.insert(photo)
        try context.save()
        _ = try FileOperationRecoveryJournal.permanentDeletion(storage: storage, entries: [
            .init(photoID: photo.id, originalURL: original, stagedURL: staged)
        ])
        _ = try storage.stageForDeletion(photoURL: original, to: staged)
        context.delete(photo)
        try context.save()

        let result = withExtendedLifetime(container) {
            FileOperationRecoveryJournal.recoverIncompleteOperations(storage: storage, modelContext: context)
        }

        #expect(!FileManager.default.fileExists(atPath: staged.path))
        #expect(result.recoveredOperations == 1)
    }

    @Test func permanentDeletionRecoveryRestoresStagedFileWhenMetadataRemains() throws {
        let (storage, root) = makeStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let original = storage.photosDirectory.appendingPathComponent("restore.jpg")
        try Data("image".utf8).write(to: original)
        let staged = try storage.makeDeletionStagingDestination(for: original)
        let container = try makeContainer()
        let context = container.mainContext
        let photo = Photo(filename: "restore.jpg", fileURL: original, fileSize: 5, width: 1, height: 1)
        context.insert(photo)
        try context.save()
        _ = try FileOperationRecoveryJournal.permanentDeletion(storage: storage, entries: [
            .init(photoID: photo.id, originalURL: original, stagedURL: staged)
        ])
        _ = try storage.stageForDeletion(photoURL: original, to: staged)

        let result = withExtendedLifetime(container) {
            FileOperationRecoveryJournal.recoverIncompleteOperations(storage: storage, modelContext: context)
        }

        #expect(FileManager.default.fileExists(atPath: original.path))
        #expect(!FileManager.default.fileExists(atPath: staged.path))
        #expect(result.recoveredOperations == 1)
    }

    @Test func permanentDeletionJournalRejectsExternalOriginalBeforeAnyMove() throws {
        let (storage, root) = makeStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let external = root.deletingLastPathComponent().appendingPathComponent("external-\(UUID().uuidString).jpg")
        try Data("keep me".utf8).write(to: external)
        defer { try? FileManager.default.removeItem(at: external) }
        let staged = storage.deletionStagingDirectory.appendingPathComponent("staged.jpg")

        #expect(throws: FileOperationRecoveryJournalError.self) {
            _ = try FileOperationRecoveryJournal.permanentDeletion(storage: storage, entries: [
                .init(photoID: UUID(), originalURL: external, stagedURL: staged)
            ])
        }
        #expect(FileManager.default.fileExists(atPath: external.path))
    }

    @Test func restoredJournalWithExternalOriginalIsRetainedWithoutMovingItsStagedFile() throws {
        let (storage, root) = makeStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let external = root.deletingLastPathComponent().appendingPathComponent("external-\(UUID().uuidString).jpg")
        let staged = storage.deletionStagingDirectory.appendingPathComponent("staged.jpg")
        try Data("staged".utf8).write(to: staged)
        let container = try makeContainer()
        let context = container.mainContext
        let photo = Photo(filename: "external.jpg", fileURL: external, fileSize: 5, width: 1, height: 1)
        context.insert(photo)
        try context.save()
        try writeRestoredPermanentDeletionJournal(
            storage: storage,
            photoID: photo.id,
            original: external,
            staged: staged
        )

        let result = withExtendedLifetime(container) {
            FileOperationRecoveryJournal.recoverIncompleteOperations(storage: storage, modelContext: context)
        }

        #expect(!FileManager.default.fileExists(atPath: external.path))
        #expect(FileManager.default.fileExists(atPath: staged.path))
        #expect(result.recoveredOperations == 0)
        #expect(result.retainedOperations == 1)
    }

    private func writeRestoredPermanentDeletionJournal(
        storage: PhotoStorage,
        photoID: UUID,
        original: URL,
        staged: URL
    ) throws {
        let directory = storage.photosDirectory.deletingLastPathComponent()
            .appendingPathComponent("FileOperations", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let record: [String: Any] = [
            "version": 1,
            "operationID": UUID().uuidString,
            "operation": "permanentDeletion",
            "createdAt": Date().timeIntervalSinceReferenceDate,
            "entries": [[
                "photoID": photoID.uuidString,
                "sourcePath": original.path,
                "destinationPath": staged.path,
            ]],
        ]
        let url = directory.appendingPathComponent("restored-malicious.json")
        try JSONSerialization.data(withJSONObject: record).write(to: url)
    }

    @Test func unreadableJournalDirectoryIsReportedInsteadOfSilentlySkipped() throws {
        let (storage, root) = makeStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        // A regular file where the journal directory belongs makes
        // contentsOfDirectory fail. That must not look like "nothing pending".
        let journalDirectory = storage.photosDirectory.deletingLastPathComponent()
            .appendingPathComponent("FileOperations", isDirectory: true)
        try Data("blocked".utf8).write(to: journalDirectory)
        let container = try makeContainer()
        let context = container.mainContext

        let result = withExtendedLifetime(container) {
            FileOperationRecoveryJournal.recoverIncompleteOperations(storage: storage, modelContext: context)
        }

        #expect(result.journalDirectoryUnreadable)
        #expect(result.recoveredOperations == 0)
        #expect(result.retainedOperations == 0)
    }
}
