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
            for: Schema(versionedSchema: ImageGallerySchemaV4.self),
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
        let keeper = makePhoto("keeper.jpg", hash: "same", rating: 1)
        let donor = makePhoto("donor.jpg", hash: "same", rating: 5)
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
            keeping: ["same": keeper.id],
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
        let keeper = makePhoto("keeper.jpg", hash: "same")
        let donor = makePhoto("donor.jpg", hash: "same", rating: 5)
        donor.note = "must not merge"
        context.insert(keeper)
        context.insert(donor)
        try context.save()

        await #expect(throws: InjectedFailure.beforeSave) {
            try await DuplicateCleanupService.clean(
                keeping: ["same": keeper.id],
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
