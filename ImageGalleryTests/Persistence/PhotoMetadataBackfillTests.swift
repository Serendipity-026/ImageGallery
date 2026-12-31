import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct PhotoMetadataBackfillTests {
    @Test func relationRefreshAcrossBatchesKeepsOrderAndRejectsCancelledReplacement() async throws {
        let container = try ModelContainer(
            for: PhotoMetadata.self, PhotoAlbumMembership.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let album = UUID()
        let ids = (0..<520).map { _ in UUID() }
        for index in ids.indices.reversed() {
            let date = Date(timeIntervalSince1970: Double(index))
            context.insert(PhotoMetadata(photoID: ids[index], capturedAt: date, captureDateSource: .importTime))
            context.insert(PhotoAlbumMembership(photoID: ids[index], albumID: album, createdAt: date))
        }
        try context.save()
        let state = MainWindowRelationSnapshotState()
        await state.refresh(in: context)
        #expect(Set(state.metadata.map(\.photoID)) == Set(ids))
        #expect(state.memberships.map(\.photoID) == ids)
        context.insert(PhotoAlbumMembership(photoID: UUID(), albumID: album))
        try context.save()
        let refresh = Task { @MainActor in await state.refresh(in: context) }
        refresh.cancel()
        await refresh.value
        #expect(state.memberships.count == ids.count)
        await state.refresh(in: context)
        #expect(state.memberships.count == ids.count + 1)
    }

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
