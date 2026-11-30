import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct PhotoMetadataBackfillTests {
    /// Current-baseline round trip: write with the shipped schema, reopen, then
    /// backfill missing metadata exactly once.
    @Test func currentStoreReopensAndBackfillsLegacyDates() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("metadata-backfill-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storeURL = root.appendingPathComponent("default.store")
        let importedAt = Date(timeIntervalSince1970: 1_704_067_200)
        let photoID: UUID

        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                migrationPlan: ImageGalleryMigrationPlan.self,
                configurations: ModelConfiguration(url: storeURL)
            )
            let photo = Photo(
                filename: "legacy.jpg",
                fileURL: root.appendingPathComponent("legacy.jpg"),
                fileSize: 42,
                width: 4,
                height: 2
            )
            photo.importedAt = importedAt
            photo.rating = 5
            photo.note = "preserve me"
            photoID = photo.id
            container.mainContext.insert(photo)
            try container.mainContext.save()
        }

        let reopened = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: ModelConfiguration(url: storeURL)
        )
        let context = reopened.mainContext
        let photo = try #require(try context.fetch(FetchDescriptor<Photo>()).first)
        #expect(photo.id == photoID)
        #expect(photo.rating == 5)
        #expect(photo.note == "preserve me")

        #expect(try context.fetchCount(FetchDescriptor<PhotoMetadata>()) == 0)
        #expect(try PhotoMetadataBackfillService.backfillLegacyPhotos(in: context) == 1)
        #expect(try PhotoMetadataBackfillService.backfillLegacyPhotos(in: context) == 0)

        let metadata = try #require(try context.fetch(FetchDescriptor<PhotoMetadata>()).first)
        #expect(metadata.photoID == photoID)
        #expect(metadata.capturedAt == importedAt)
        #expect(metadata.captureDateSource == .legacyImportTime)
        #expect(metadata.fileCreatedAt == nil)
        #expect(metadata.originalTimeZoneOffsetMinutes == nil)

        context.delete(photo)
        try context.save()
        #expect(try PhotoMetadataBackfillService.backfillLegacyPhotos(in: context) == 0)
        #expect(try context.fetchCount(FetchDescriptor<PhotoMetadata>()) == 0)
    }
}
