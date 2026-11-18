import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct ImageGalleryStartupArchitectureTests {
    @Test func startupMigrationsAreIdempotentAcrossV3AndV4Backfills() throws {
        let container = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let folder = Folder(name: "Startup")
        let photo = Photo(
            filename: "startup.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/startup.jpg"),
            fileSize: 1,
            width: 1,
            height: 1
        )
        photo.folder = folder
        context.insert(folder)
        context.insert(photo)
        try context.save()

        StartupMaintenanceService.runMigrations(in: container)
        StartupMaintenanceService.runMigrations(in: container)

        let metadata = try context.fetch(FetchDescriptor<PhotoMetadata>())
        let memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>())
        #expect(metadata.count == 1)
        #expect(metadata.first?.photoID == photo.id)
        #expect(memberships.count == 1)
        #expect(memberships.first?.photoID == photo.id)
        #expect(memberships.first?.albumID == folder.id)
    }
}
