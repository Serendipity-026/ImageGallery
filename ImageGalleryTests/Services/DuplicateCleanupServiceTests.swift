import AppKit
import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct DuplicateCleanupServiceTests {
    private enum InjectedFailure: Error {
        case beforeSave
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func makePhoto(_ name: String, hash: String, rating: Int = 0) -> Photo {
        let photo = Photo(
            filename: name,
            fileURL: URL(fileURLWithPath: "/tmp/\(name)"),
            fileSize: 100,
            width: 10,
            height: 10
        )
        photo.fileHash = hash
        photo.rating = rating
        return photo
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("np905-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Smallest payload that still passes the import content boundary.
    private func makeStubJPEG() throws -> Data {
        let bitmap = try #require(
            NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: 8,
                pixelsHigh: 8,
                bitsPerSample: 8,
                samplesPerPixel: 3,
                hasAlpha: false,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )
        )
        return try #require(
            bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.8])
        )
    }

    /// Materializes one real image file per photo and returns the content hash
    /// that cleanup recomputes. The service verifies provenance against the
    /// bytes on disk before recycling anything: `PhotoFileIdentity.read` runs
    /// `ImageContentValidator`, which rejects a blob no decoder can read, so a
    /// placeholder payload never reaches the recycle step at all.
    private func makeDuplicatePair(
        in root: URL,
        keeperName: String,
        donorName: String,
        keeperRating: Int = 0,
        donorRating: Int = 0
    ) throws -> (keeper: Photo, donor: Photo, hash: String) {
        let content = try makeStubJPEG()
        let keeperURL = root.appendingPathComponent(keeperName)
        let donorURL = root.appendingPathComponent(donorName)
        try content.write(to: keeperURL)
        try content.write(to: donorURL)
        let hash = try PhotoFileIdentity.read(at: keeperURL, readsEXIF: false).sha256
        let keeper = Photo(
            filename: keeperName,
            fileURL: keeperURL,
            fileSize: 100,
            width: 10,
            height: 10
        )
        keeper.fileHash = hash
        keeper.rating = keeperRating
        let donor = Photo(
            filename: donorName,
            fileURL: donorURL,
            fileSize: 100,
            width: 10,
            height: 10
        )
        donor.fileHash = hash
        donor.rating = donorRating
        return (keeper, donor, hash)
    }

    @Test func recommendationPrefersAvailableRicherRatedCopy() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("np905-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let availableURL = root.appendingPathComponent("available.jpg")
        try Data([1]).write(to: availableURL)

        let available = makePhoto("available.jpg", hash: "same", rating: 5)
        available.fileURL = availableURL
        available.note = "keeper note"
        let missing = makePhoto("missing.jpg", hash: "same")
        let recommendation = try #require(
            DuplicateCleanupPolicy.recommendation(
                for: [missing, available],
                metadataByPhotoID: [:],
                albumIDsByPhotoID: [available.id: [UUID()]]
            )
        )

        #expect(recommendation.photoID == available.id)
        #expect(recommendation.reasons.contains(.availableOriginal))
        #expect(recommendation.reasons.contains(.higherRating))
    }

    @Test func cleanupMergesDetailsAndMovesOnlyDonorsToRecentlyDeleted() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let files = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: files) }
        let pair = try makeDuplicatePair(
            in: files,
            keeperName: "keeper.jpg",
            donorName: "donor.jpg",
            keeperRating: 1,
            donorRating: 5
        )
        let keeper = pair.keeper
        let donor = pair.donor
        donor.note = "donor note"
        let tag = Tag(name: "精选")
        donor.tags = [tag]
        let album = Folder(name: "旅行")
        let donorMetadata = PhotoMetadata(
            photoID: donor.id,
            capturedAt: Date(timeIntervalSince1970: 123),
            captureDateSource: .exifOriginal,
            fileCreatedAt: Date(timeIntervalSince1970: 120),
            originalTimeZoneOffsetMinutes: 480,
            originalDateTimeText: "2026:07:13 18:25:00",
            camera: "Leica",
            lens: "Summilux",
            focalLengthMM: 35,
            apertureFNumber: 1.4,
            exposureSeconds: 0.008,
            iso: 100
        )
        context.insert(keeper)
        context.insert(donor)
        context.insert(tag)
        context.insert(album)
        context.insert(donorMetadata)
        context.insert(PhotoAlbumMembership(photoID: donor.id, albumID: album.id))
        try context.save()

        let result = try await DuplicateCleanupService.clean(
            keeping: [pair.hash: keeper.id],
            in: container
        )
        context.rollback()
        let photos = try context.fetch(FetchDescriptor<Photo>())
        let storedKeeper = try #require(photos.first(where: { $0.id == keeper.id }))
        let storedDonor = try #require(photos.first(where: { $0.id == donor.id }))
        let metadata = try #require(
            context.fetch(FetchDescriptor<PhotoMetadata>()).first(where: { $0.photoID == keeper.id })
        )
        let memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>())

        #expect(result.groupCount == 1)
        #expect(result.recycledCount == 1)
        #expect(storedKeeper.trashedAt == nil)
        #expect(storedDonor.trashedAt != nil)
        #expect(storedKeeper.rating == 5)
        #expect(storedKeeper.note == "donor note")
        #expect(storedKeeper.tags.map(\.id).contains(tag.id))
        #expect(metadata.camera == "Leica")
        #expect(metadata.lens == "Summilux")
        #expect(metadata.focalLengthMM == 35)
        #expect(metadata.apertureFNumber == 1.4)
        #expect(metadata.exposureSeconds == 0.008)
        #expect(metadata.iso == 100)
        #expect(metadata.fileCreatedAt == Date(timeIntervalSince1970: 120))
        #expect(metadata.originalTimeZoneOffsetMinutes == 480)
        #expect(metadata.originalDateTimeText == "2026:07:13 18:25:00")
        #expect(memberships.contains { $0.photoID == keeper.id && $0.albumID == album.id })
    }

    @Test func cleanupFailureLeavesEveryPhotoAndMetadataUntouched() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let files = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: files) }
        let pair = try makeDuplicatePair(
            in: files,
            keeperName: "keeper.jpg",
            donorName: "donor.jpg",
            donorRating: 5
        )
        let keeper = pair.keeper
        let donor = pair.donor
        donor.note = "must not merge"
        context.insert(keeper)
        context.insert(donor)
        try context.save()

        await #expect(throws: InjectedFailure.beforeSave) {
            try await DuplicateCleanupService.clean(
                keeping: [pair.hash: keeper.id],
                in: container,
                beforeSave: { throw InjectedFailure.beforeSave }
            )
        }
        context.rollback()
        let photos = try context.fetch(FetchDescriptor<Photo>())
        let storedKeeper = try #require(photos.first(where: { $0.id == keeper.id }))
        let storedDonor = try #require(photos.first(where: { $0.id == donor.id }))

        #expect(storedKeeper.note.isEmpty)
        #expect(storedKeeper.rating == 0)
        #expect(storedDonor.trashedAt == nil)
    }

    @Test func duplicateGroupingExcludesRecentlyDeletedCopies() {
        let first = makePhoto("first.jpg", hash: "same")
        let trashed = makePhoto("trashed.jpg", hash: "same")
        trashed.trashedAt = .now

        #expect(PhotoStats.duplicateGroups(in: [first, trashed]).isEmpty)
        #expect(PhotoStats.duplicatesToPurge(in: [first, trashed]).isEmpty)
    }
}
