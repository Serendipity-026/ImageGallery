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

    @Test func projectAndMembershipsRollBackTogetherOnFailure() throws {
        let container = try makeContainer()
        let photo = makePhoto("sample.md")
        container.mainContext.insert(photo)
        try container.mainContext.save()
        let album = Folder(name: "Review")
        enum Failure: Error { case save }
        #expect(throws: Failure.self) {
            _ = try PhotoAlbumMembershipService.setMembership(
                photoIDs: [photo.id], albumID: album.id, shouldBelong: true,
                in: container, inserting: album, beforeSave: { throw Failure.save }
            )
        }
        let check = ModelContext(container)
        #expect(try check.fetchCount(FetchDescriptor<Folder>()) == 0)
        #expect(try check.fetchCount(FetchDescriptor<PhotoAlbumMembership>()) == 0)
        #expect(try check.fetch(FetchDescriptor<Photo>()).first?.folder == nil)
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

    @Test func backfillAcrossBatchesKeepsAdditionalAlbumsAndRemovesOnlyOrphans() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let primary = Folder(name: "Primary")
        let extra = Folder(name: "Extra")
        context.insert(primary)
        context.insert(extra)
        for index in 0..<520 {
            let photo = makePhoto("photo-\(index).jpg")
            photo.folder = primary
            context.insert(photo)
            context.insert(PhotoAlbumMembership(photoID: photo.id, albumID: extra.id))
        }
        context.insert(PhotoAlbumMembership(photoID: UUID(), albumID: primary.id))
        try context.save()
        let first = try PhotoAlbumMembershipService.backfillLegacyAssignments(in: context)
        #expect(first.inserted == 520)
        #expect(first.removedOrphans == 1)
        let second = try PhotoAlbumMembershipService.backfillLegacyAssignments(in: context)
        #expect(second.inserted == 0)
        #expect(second.removedOrphans == 0)
        #expect(try context.fetchCount(FetchDescriptor<PhotoAlbumMembership>()) == 1040)
    }

    @Test func currentStoreBackfillsLegacyAlbumAssignmentAfterReopen() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("album-backfill-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storeURL = root.appendingPathComponent("default.store")
        let photoID: UUID
        let albumID: UUID

        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                migrationPlan: ImageGalleryMigrationPlan.self,
                configurations: ModelConfiguration(url: storeURL)
            )
            let album = Folder(name: "旧相簿")
            let photo = Photo(
                filename: "legacy-album.jpg",
                fileURL: URL(fileURLWithPath: "/tmp/legacy-album.jpg"),
                fileSize: 100,
                width: 10,
                height: 10
            )
            photo.folder = album
            photoID = photo.id
            albumID = album.id
            container.mainContext.insert(album)
            container.mainContext.insert(photo)
            try container.mainContext.save()
        }

        let current = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: ModelConfiguration(url: storeURL)
        )
        let context = current.mainContext
        #expect(try context.fetchCount(FetchDescriptor<Photo>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Folder>()) == 1)
        // The legacy folder relationship stays authoritative until backfill runs.
        #expect(try context.fetchCount(FetchDescriptor<PhotoAlbumMembership>()) == 0)

        #expect(try PhotoAlbumMembershipService.backfillLegacyAssignments(in: context).inserted == 1)
        let membership = try #require(
            context.fetch(FetchDescriptor<PhotoAlbumMembership>()).first
        )
        #expect(membership.photoID == photoID)
        #expect(membership.albumID == albumID)
    }

    /// The nullable RAW pairing column must survive a relaunch once written.
    @Test @MainActor func currentStorePersistsRawPairingAcrossReopen() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("raw-pairing-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storeURL = root.appendingPathComponent("default.store")
        let rawURL = URL(fileURLWithPath: "/tmp/paired.CR3")

        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                migrationPlan: ImageGalleryMigrationPlan.self,
                configurations: ModelConfiguration(url: storeURL)
            )
            let photo = Photo(
                filename: "paired.jpg",
                fileURL: URL(fileURLWithPath: "/tmp/paired.jpg"),
                fileSize: 42,
                width: 4,
                height: 4
            )
            photo.rawFileURL = rawURL
            container.mainContext.insert(photo)
            try container.mainContext.save()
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

        #expect(try PhotoAlbumMembershipService.add([photo, photo], to: first, memberships: &memberships, in: context) == 1)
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