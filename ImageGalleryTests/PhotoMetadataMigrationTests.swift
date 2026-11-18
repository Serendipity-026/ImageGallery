import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct PhotoMetadataMigrationTests {
    @Test func v2StoreMigratesToCurrentSchemaAndBackfillsDeterministicLegacyDates() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("np9022-v2-v3-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storeURL = root.appendingPathComponent("default.store")
        let importedAt = Date(timeIntervalSince1970: 1_704_067_200)
        let photoID: UUID

        do {
            let v2Container = try ModelContainer(
                for: Schema(versionedSchema: ImageGallerySchemaV2.self),
                migrationPlan: ImageGalleryMigrationPlan.self,
                configurations: ModelConfiguration(url: storeURL)
            )
            // V2 owns a frozen model snapshot; historical rows are written with
            // that snapshot, never with the live V5 classes.
            let photo = ImageGallerySchemaV4.Photo(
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
            v2Container.mainContext.insert(photo)
            try v2Container.mainContext.save()
        }

        let currentContainer = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: ModelConfiguration(url: storeURL)
        )
        let context = currentContainer.mainContext
        let migratedPhotos = try context.fetch(FetchDescriptor<Photo>())
        let migrated = try #require(migratedPhotos.first)
        #expect(migrated.id == photoID)
        #expect(migrated.rating == 5)
        #expect(migrated.note == "preserve me")

        #expect(try context.fetchCount(FetchDescriptor<PhotoMetadata>()) == 0)
        #expect(try PhotoMetadataBackfillService.backfillLegacyPhotos(in: context) == 1)
        #expect(try PhotoMetadataBackfillService.backfillLegacyPhotos(in: context) == 0)

        let records = try context.fetch(FetchDescriptor<PhotoMetadata>())
        let metadata = try #require(records.first)
        #expect(metadata.photoID == photoID)
        #expect(metadata.capturedAt == importedAt)
        #expect(metadata.captureDateSource == .legacyImportTime)
        #expect(metadata.fileCreatedAt == nil)
        #expect(metadata.originalTimeZoneOffsetMinutes == nil)

        context.delete(migrated)
        try context.save()
        #expect(try PhotoMetadataBackfillService.backfillLegacyPhotos(in: context) == 0)
        #expect(try context.fetchCount(FetchDescriptor<PhotoMetadata>()) == 0)
    }
}
