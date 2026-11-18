import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct PhotoAlbumMembershipTests {
    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func makePhoto(_ name: String) -> Photo {
        Photo(
            filename: name,
            fileURL: URL(fileURLWithPath: "/tmp/\(name)"),
            fileSize: 100,
            width: 10,
            height: 10
        )
    }

    @Test func backfillIsIdempotentAndPreservesLegacyAssignment() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let album = Folder(name: "旅行")
        let photo = makePhoto("one.jpg")
        photo.folder = album
        context.insert(album)
        context.insert(photo)
        try context.save()

        let first = try PhotoAlbumMembershipService.backfillLegacyAssignments(in: context)
        let second = try PhotoAlbumMembershipService.backfillLegacyAssignments(in: context)
        let memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>())

        #expect(first.inserted == 1)
        #expect(second.inserted == 0)
        #expect(memberships.count == 1)
        #expect(memberships[0].photoID == photo.id)
        #expect(memberships[0].albumID == album.id)
    }

    @Test func v3StoreMigratesToCurrentSchemaAndBackfillsLegacyAlbum() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("np903-v3-v4-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storeURL = root.appendingPathComponent("default.store")
        let photoID: UUID
        let albumID: UUID

        do {
            let v3 = try ModelContainer(
                for: Schema(versionedSchema: ImageGallerySchemaV3.self),
                migrationPlan: ImageGalleryMigrationPlan.self,
                configurations: ModelConfiguration(url: storeURL)
            )
            // V3 owns a frozen model snapshot, so a historical store has to be
            // populated with that snapshot's types, not the live V5 classes.
            let album = ImageGallerySchemaV4.Folder(name: "旧相簿")
            let photo = ImageGallerySchemaV4.Photo(
                filename: "legacy-album.jpg",
                fileURL: URL(fileURLWithPath: "/tmp/legacy-album.jpg"),
                fileSize: 100,
                width: 10,
                height: 10
            )
            photo.folder = album
            photoID = photo.id
            albumID = album.id
            v3.mainContext.insert(album)
            v3.mainContext.insert(photo)
            try v3.mainContext.save()
            // Persistent @Attribute(.spotlight) indexing outlives save. Give
            // Core Data's delegate time to quiesce before closing the V3 store
            // and reopening the same URL under the current schema.
            try await Task.sleep(for: .seconds(1))
        }

        let current = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: ModelConfiguration(url: storeURL)
        )
        let context = current.mainContext
        #expect(try context.fetchCount(FetchDescriptor<Photo>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Folder>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<PhotoAlbumMembership>()) == 0)

        #expect(try PhotoAlbumMembershipService.backfillLegacyAssignments(in: context).inserted == 1)
        let membership = try #require(
            context.fetch(FetchDescriptor<PhotoAlbumMembership>()).first
        )
        #expect(membership.photoID == photoID)
        #expect(membership.albumID == albumID)
    }

    /// The V4 -> V5 upgrade must keep every row, add the nullable RAW column,
    /// and persist a value written after the upgrade across a relaunch.
    @Test @MainActor func v4StoreMigratesToV5AndPersistsRawPairing() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("v4-v5-raw-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storeURL = root.appendingPathComponent("default.store")

        do {
            let v4 = try ModelContainer(
                for: Schema(versionedSchema: ImageGallerySchemaV4.self),
                migrationPlan: ImageGalleryMigrationPlan.self,
                configurations: ModelConfiguration(url: storeURL)
            )
            let photo = ImageGallerySchemaV4.Photo(
                filename: "paired.jpg",
                fileURL: URL(fileURLWithPath: "/tmp/paired.jpg"),
                fileSize: 42,
                width: 4,
                height: 4
            )
            v4.mainContext.insert(photo)
            try v4.mainContext.save()
            try await Task.sleep(for: .seconds(1))
        }

        let rawURL = URL(fileURLWithPath: "/tmp/paired.CR3")
        do {
            let v5 = try ModelContainer(
                for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                migrationPlan: ImageGalleryMigrationPlan.self,
                configurations: ModelConfiguration(url: storeURL)
            )
            let photos = try v5.mainContext.fetch(FetchDescriptor<Photo>())
            #expect(photos.count == 1)
            // A column added by a lightweight stage starts empty for old rows.
            #expect(photos.first?.rawFileURL == nil)
            photos.first?.rawFileURL = rawURL
            try v5.mainContext.save()
            try await Task.sleep(for: .seconds(1))
        }

        let reopened = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: ModelConfiguration(url: storeURL)
        )
        let persisted = try reopened.mainContext.fetch(FetchDescriptor<Photo>())
        #expect(persisted.count == 1)
        #expect(persisted.first?.rawFileURL == rawURL)
    }

    @Test func onePhotoCanBelongToMultipleAlbumsWithoutDuplication() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let photo = makePhoto("many.jpg")
        let first = Folder(name: "旅行")
        let second = Folder(name: "精选")
        context.insert(photo)
        context.insert(first)
        context.insert(second)
        var memberships: [PhotoAlbumMembership] = []

        #expect(try PhotoAlbumMembershipService.add([photo], to: first, memberships: &memberships, in: context) == 1)
        #expect(try PhotoAlbumMembershipService.add([photo], to: second, memberships: &memberships, in: context) == 1)
        #expect(try PhotoAlbumMembershipService.add([photo], to: first, memberships: &memberships, in: context) == 0)
        #expect(Set(memberships.map(\.albumID)) == [first.id, second.id])
    }

    @Test func removingOneAlbumPreservesOtherMembershipAndCompatibilityHint() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let photo = makePhoto("remove.jpg")
        let first = Folder(name: "旅行")
        let second = Folder(name: "精选")
        context.insert(photo)
        context.insert(first)
        context.insert(second)
        var memberships: [PhotoAlbumMembership] = []
        _ = try PhotoAlbumMembershipService.add([photo], to: first, memberships: &memberships, in: context)
        _ = try PhotoAlbumMembershipService.add([photo], to: second, memberships: &memberships, in: context)

        let removed = try PhotoAlbumMembershipService.remove(
            [photo],
            from: first,
            memberships: &memberships,
            albumsByID: [first.id: first, second.id: second],
            in: context
        )

        #expect(removed == 1)
        #expect(memberships.map(\.albumID) == [second.id])
        #expect(photo.folder?.id == second.id)
    }

    @Test func albumFilteringUsesManyToManyMemberships() {
        let photo = makePhoto("filter.jpg")
        let legacyAlbum = Folder(name: "旧相簿")
        let additionalAlbum = Folder(name: "附加相簿")
        photo.folder = legacyAlbum
        let memberships = [photo.id: Set([legacyAlbum.id, additionalAlbum.id])]

        #expect(PhotoStats.folderFilter(
            [photo],
            ids: [additionalAlbum.id],
            albumIDsByPhotoID: memberships
        ).map(\.id) == [photo.id])
        #expect(PhotoStats.folderFilter(
            [photo],
            ids: [UUID()],
            albumIDsByPhotoID: memberships
        ).isEmpty)
    }

    @Test func searchMatchesAnAdditionalAlbumName() {
        let photo = makePhoto("search.jpg")
        let albumID = UUID()
        let result = PhotoSearch.filter(
            [photo],
            query: "冰岛",
            albumNamesByPhotoID: [photo.id: ["冰岛之旅"]]
        )
        #expect(result.map(\.id) == [photo.id])
        #expect(PhotoStats.smartFolderCount(
            [photo],
            smartFolderFilter: FilterState(folders: [albumID]),
            albumIDsByPhotoID: [photo.id: [albumID]]
        ) == 1)
    }
}
