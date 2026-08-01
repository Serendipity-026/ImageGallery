import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct PhotoAlbumMembershipTests {
    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Schema(versionedSchema: ImageGallerySchemaV4.self),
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

    @Test func v3StoreMigratesToV4AndBackfillsLegacyAlbum() async throws {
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
            let album = Folder(name: "旧相簿")
            let photo = makePhoto("legacy-album.jpg")
            photo.folder = album
            photoID = photo.id
            albumID = album.id
            v3.mainContext.insert(album)
            v3.mainContext.insert(photo)
            try v3.mainContext.save()
            // Persistent @Attribute(.spotlight) indexing outlives save. Give
            // Core Data's delegate time to quiesce before closing the V3 store
            // and reopening the same URL under V4.
            try await Task.sleep(for: .seconds(1))
        }

        let v4 = try ModelContainer(
            for: Schema(versionedSchema: ImageGallerySchemaV4.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: ModelConfiguration(url: storeURL)
        )
        let context = v4.mainContext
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
