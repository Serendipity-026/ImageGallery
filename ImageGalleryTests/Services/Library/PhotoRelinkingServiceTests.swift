import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite("Photo relinking service", .serialized)
struct PhotoRelinkingServiceTests {
    private static let pngData = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC")!

    private func temporaryBase() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Relink_" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Photo.self, PhotoMetadata.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func writePNG(_ url: URL) throws {
        try Self.pngData.write(to: url)
    }

    private func journalDirectory(for storage: PhotoStorage) -> URL {
        storage.photosDirectory.deletingLastPathComponent().appendingPathComponent("ImportOperations", isDirectory: true)
    }

    @Test func stalePhotoFailsWithoutLeavingTheCopiedReplacement() async throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let storage = PhotoStorage(rootDirectory: base)
        let container = try makeContainer()
        let source = base.appendingPathComponent("source.png")
        try writePNG(source)

        do {
            _ = try await PhotoRelinkingService.replace(
                photoID: UUID(),
                expectedURL: storage.photosDirectory.appendingPathComponent("missing.png"),
                sourceURL: source,
                validate: { url in
                    try ImageContentValidator.validate(at: url, supportedExtensions: ["png"]).preferredExtension
                },
                storage: storage,
                container: container,
                preferredTimeSource: .importedAt,
                readsEXIF: false
            )
            Issue.record("A relink without a matching photo must fail")
        } catch PhotoRelinkingService.ChangeError.stalePhoto {
            // expected
        } catch {
            Issue.record("Unexpected relink error: \(String(describing: error))")
        }

        let photos = try FileManager.default.contentsOfDirectory(at: storage.photosDirectory, includingPropertiesForKeys: nil)
        #expect(photos.isEmpty)
        let journals = try FileManager.default.contentsOfDirectory(at: journalDirectory(for: storage), includingPropertiesForKeys: nil)
        #expect(journals.isEmpty)
    }

    @Test func readableOriginalFailsClosedInsteadOfOverwritingIt() async throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let storage = PhotoStorage(rootDirectory: base)
        let container = try makeContainer()
        let original = storage.photosDirectory.appendingPathComponent("original.png")
        try writePNG(original)
        let photo = Photo(filename: "original.png", fileURL: original, fileSize: 4, width: 1, height: 1)
        container.mainContext.insert(photo)
        try container.mainContext.save()
        let source = base.appendingPathComponent("source.png")
        try writePNG(source)

        do {
            _ = try await PhotoRelinkingService.replace(
                photoID: photo.id,
                expectedURL: original,
                sourceURL: source,
                validate: { url in
                    try ImageContentValidator.validate(at: url, supportedExtensions: ["png"]).preferredExtension
                },
                storage: storage,
                container: container,
                preferredTimeSource: .importedAt,
                readsEXIF: false
            )
            Issue.record("Relinking must fail while the original is still readable")
        } catch PhotoRelinkingService.ChangeError.stalePhoto {
            // expected
        } catch {
            Issue.record("Unexpected relink error: \(String(describing: error))")
        }

        let photos = try FileManager.default.contentsOfDirectory(at: storage.photosDirectory, includingPropertiesForKeys: nil)
        #expect(photos.map { $0.lastPathComponent } == ["original.png"])
    }

    @Test func aFileChangedDuringCommitAbortsAndRemovesTheReplacement() async throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let storage = PhotoStorage(rootDirectory: base)
        let container = try makeContainer()
        let missing = storage.photosDirectory.appendingPathComponent("missing.png")
        let photo = Photo(filename: "missing.png", fileURL: missing, fileSize: 1, width: 1, height: 1)
        container.mainContext.insert(photo)
        try container.mainContext.save()
        let source = base.appendingPathComponent("source.png")
        try writePNG(source)

        do {
            _ = try await PhotoRelinkingService.replace(
                photoID: photo.id,
                expectedURL: missing,
                sourceURL: source,
                validate: { url in
                    try ImageContentValidator.validate(at: url, supportedExtensions: ["png"]).preferredExtension
                },
                storage: storage,
                container: container,
                preferredTimeSource: .importedAt,
                readsEXIF: false,
                beforeSave: {
                    let contents = try FileManager.default.contentsOfDirectory(
                        at: storage.photosDirectory, includingPropertiesForKeys: nil
                    )
                    for url in contents {
                        let handle = try FileHandle(forWritingTo: url)
                        defer { try? handle.close() }
                        try handle.seekToEnd()
                        try handle.write(contentsOf: Data("mutated".utf8))
                    }
                }
            )
            Issue.record("A replacement mutated before commit must fail")
        } catch PhotoRelinkingService.ChangeError.changedFile {
            // expected
        } catch {
            Issue.record("Unexpected relink error: \(String(describing: error))")
        }

        let photos = try FileManager.default.contentsOfDirectory(at: storage.photosDirectory, includingPropertiesForKeys: nil)
        #expect(photos.isEmpty)
    }

    @Test func successfulRelinkRepublishesFileFieldsAndMetadata() async throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let storage = PhotoStorage(rootDirectory: base)
        let container = try makeContainer()
        let missing = storage.photosDirectory.appendingPathComponent("missing.png")
        let photo = Photo(filename: "missing.png", fileURL: missing, fileSize: 1, width: 1, height: 1)
        container.mainContext.insert(photo)
        try container.mainContext.save()
        let photoID = photo.id
        let source = base.appendingPathComponent("source.png")
        try writePNG(source)

        var committed: PhotoRelinkingService.Result?
        let result = try await PhotoRelinkingService.replace(
            photoID: photoID,
            expectedURL: missing,
            sourceURL: source,
            validate: { url in
                try ImageContentValidator.validate(at: url, supportedExtensions: ["png"]).preferredExtension
            },
            storage: storage,
            container: container,
            preferredTimeSource: .importedAt,
            readsEXIF: false,
            didCommit: { committed = $0 }
        )

        #expect(committed?.photoID == photoID)
        #expect(result.filename == "source.png")
        let reader = ModelContext(container)
        let reloaded = try #require(try reader.fetch(FetchDescriptor<Photo>(predicate: #Predicate { $0.id == photoID })).first)
        #expect(reloaded.fileURL == result.identity.url)
        #expect(reloaded.filename == "source.png")
        #expect(reloaded.fileHash == result.identity.sha256)
        #expect(reloaded.fileSize == result.identity.byteCount)
        #expect(reloaded.width == 1 && reloaded.height == 1)
        #expect(storage.isManagedPhotoFile(reloaded.fileURL))

        let metadata = try #require(try reader.fetch(FetchDescriptor<PhotoMetadata>(predicate: #Predicate { $0.photoID == photoID })).first)
        #expect(metadata.captureDateSourceRawValue == PhotoCaptureDateSource.importTime.rawValue)

        let journals = try FileManager.default.contentsOfDirectory(at: journalDirectory(for: storage), includingPropertiesForKeys: nil)
        #expect(journals.isEmpty)
        let photos = try FileManager.default.contentsOfDirectory(at: storage.photosDirectory, includingPropertiesForKeys: nil)
        #expect(photos.count == 1)
    }

    @Test func nonImageBytesKeepIdentityWithoutPixelSizeOrEXIF() throws {
        // A relinked video must not be rejected by ImageIO: identity hashes the
        // bytes and leaves pixel fields at zero.
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let url = base.appendingPathComponent("clip.mp4")
        let data = Data("placeholder video bytes".utf8)
        try data.write(to: url)

        let identity = try PhotoFileIdentity.read(at: url, readsEXIF: true)
        #expect(identity.width == 0 && identity.height == 0)
        #expect(identity.byteCount == Int64(data.count))
        #expect(identity.sha256.count == 64)
    }
}
