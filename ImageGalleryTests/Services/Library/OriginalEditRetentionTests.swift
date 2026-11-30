import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite("Original edit retention", .serialized)
struct OriginalEditRetentionTests {
    private func temporaryBase() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("OriginalEdits_" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Photo.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func writeJournal(
        id: UUID, filenames: [String], photoID: UUID?, directory: URL
    ) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var record: [String: Any] = ["version": 1, "id": id.uuidString, "filenames": filenames]
        if let photoID { record["photoID"] = photoID.uuidString }
        let data = try JSONSerialization.data(withJSONObject: record)
        try data.write(to: directory.appendingPathComponent(id.uuidString + ".json"))
    }

    @Test func holdCreatesJournalAndDiscardDeletesUnreferencedPair() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let storage = PhotoStorage(rootDirectory: base)
        let container = try makeContainer()
        let original = storage.photosDirectory.appendingPathComponent("original.jpg")
        let replacement = storage.photosDirectory.appendingPathComponent("replacement.jpg")
        try Data("orig".utf8).write(to: original)
        try Data("repl".utf8).write(to: replacement)

        let lease = try OriginalEditRetention.hold(
            original: original, replacement: replacement, storage: storage, container: container
        )
        let directory = storage.photosDirectory.deletingLastPathComponent().appendingPathComponent("OriginalEdits", isDirectory: true)
        let journals = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        #expect(journals.count == 1)

        let pinned = OriginalEditRetention.recover(storage: storage, container: container)
        #expect(pinned.recovered == 0)
        #expect(FileManager.default.fileExists(atPath: original.path))
        #expect(FileManager.default.fileExists(atPath: replacement.path))

        lease.discard()
        #expect(FileManager.default.fileExists(atPath: original.path) == false)
        #expect(FileManager.default.fileExists(atPath: replacement.path) == false)
        #expect(try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).isEmpty)
    }

    @Test func holdRejectsEqualOrUnmanagedPaths() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let storage = PhotoStorage(rootDirectory: base)
        let container = try makeContainer()
        let original = storage.photosDirectory.appendingPathComponent("same.jpg")
        try Data("x".utf8).write(to: original)
        #expect(throws: CocoaError.self) {
            _ = try OriginalEditRetention.hold(original: original, replacement: original, storage: storage, container: container)
        }
        let outside = base.appendingPathComponent("outside.jpg")
        try Data("x".utf8).write(to: outside)
        #expect(throws: CocoaError.self) {
            _ = try OriginalEditRetention.hold(original: original, replacement: outside, storage: storage, container: container)
        }
    }

    @Test func recoverKeepsFilesReferencedByTheDatabase() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let storage = PhotoStorage(rootDirectory: base)
        let container = try makeContainer()
        let context = container.mainContext
        let original = storage.photosDirectory.appendingPathComponent("original.jpg")
        let replacement = storage.photosDirectory.appendingPathComponent("replacement.jpg")
        try Data("orig".utf8).write(to: original)
        try Data("repl".utf8).write(to: replacement)
        let photo = Photo(filename: "original.jpg", fileURL: original, fileSize: 4, width: 1, height: 1)
        context.insert(photo)
        try context.save()
        let directory = storage.photosDirectory.deletingLastPathComponent().appendingPathComponent("OriginalEdits", isDirectory: true)
        try writeJournal(id: UUID(), filenames: ["original.jpg", "replacement.jpg"], photoID: nil, directory: directory)

        let result = OriginalEditRetention.recover(storage: storage, container: container)
        #expect(result.recovered == 1)
        #expect(FileManager.default.fileExists(atPath: original.path))
        #expect(FileManager.default.fileExists(atPath: replacement.path) == false)
        #expect(try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).isEmpty)
    }

    @Test func recoverDeletesAnUnreferencedPairAndRetainsMalformedJournals() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let storage = PhotoStorage(rootDirectory: base)
        let container = try makeContainer()
        let original = storage.photosDirectory.appendingPathComponent("original.jpg")
        let replacement = storage.photosDirectory.appendingPathComponent("replacement.jpg")
        try Data("orig".utf8).write(to: original)
        try Data("repl".utf8).write(to: replacement)
        let directory = storage.photosDirectory.deletingLastPathComponent().appendingPathComponent("OriginalEdits", isDirectory: true)
        try writeJournal(id: UUID(), filenames: ["original.jpg", "replacement.jpg"], photoID: nil, directory: directory)
        try Data("not a journal".utf8).write(to: directory.appendingPathComponent("broken.json"))

        let result = OriginalEditRetention.recover(storage: storage, container: container)
        #expect(result.recovered == 1)
        #expect(result.retained == 1)
        #expect(FileManager.default.fileExists(atPath: original.path) == false)
        #expect(FileManager.default.fileExists(atPath: replacement.path) == false)
        #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent("broken.json").path))
    }

    @Test func recoverTreatsASymlinkedJournalDirectoryAsRetained() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let storage = PhotoStorage(rootDirectory: base)
        let container = try makeContainer()
        let elsewhere = base.appendingPathComponent("elsewhere", isDirectory: true)
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        let directory = storage.photosDirectory.deletingLastPathComponent().appendingPathComponent("OriginalEdits", isDirectory: true)
        try FileManager.default.createSymbolicLink(at: directory, withDestinationURL: elsewhere)

        let result = OriginalEditRetention.recover(storage: storage, container: container)
        #expect(result.recovered == 0)
        #expect(result.retained == 1)
    }

    @Test func releaseAfterPurgeDeletesTheDeletedPhotosWholeChain() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let storage = PhotoStorage(rootDirectory: base)
        let container = try makeContainer()
        let context = container.mainContext
        let original = storage.photosDirectory.appendingPathComponent("original.jpg")
        let replacement = storage.photosDirectory.appendingPathComponent("replacement.jpg")
        try Data("orig".utf8).write(to: original)
        try Data("repl".utf8).write(to: replacement)
        let photo = Photo(filename: "original.jpg", fileURL: original, fileSize: 4, width: 1, height: 1)
        context.insert(photo)
        try context.save()
        let photoID = photo.id
        let lease = try OriginalEditRetention.hold(
            original: original, replacement: replacement, storage: storage, container: container, photoID: photoID
        )

        context.delete(photo)
        try context.save()
        let errors = OriginalEditRetention.releaseAfterPurge(
            photoIDs: [photoID], storage: storage, container: container
        )
        #expect(errors.isEmpty)
        #expect(FileManager.default.fileExists(atPath: original.path) == false)
        #expect(FileManager.default.fileExists(atPath: replacement.path) == false)
        withExtendedLifetime(lease) {}
    }
}
