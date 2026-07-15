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
}
