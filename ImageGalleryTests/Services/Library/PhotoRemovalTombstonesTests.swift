import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite("Photo removal tombstones", .serialized)
struct PhotoRemovalTombstonesTests {
    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Photo.self, PhotoMetadata.self, PhotoAlbumMembership.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    @Test func purgeFiltersDeletedPhotosAndSnapshotsUntilReset() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let kept = Photo(filename: "kept.jpg", fileURL: URL(fileURLWithPath: "/tmp/kept.jpg"), fileSize: 1, width: 10, height: 10)
        let removed = Photo(filename: "removed.jpg", fileURL: URL(fileURLWithPath: "/tmp/removed.jpg"), fileSize: 1, width: 10, height: 10)
        let metadata = PhotoMetadata(photoID: removed.id, capturedAt: Date(), captureDateSource: .importTime)
        context.insert(kept)
        context.insert(removed)
        context.insert(metadata)
        try context.save()

        let purge = LibraryMutationPublication.Purge(photos: [removed], metadata: [metadata])
        let tombstones = PhotoRemovalTombstones()
        tombstones.record(purge)

        #expect(tombstones.photoIDs == Set([removed.id]))
        #expect(tombstones.filter([kept, removed]).map { $0.id } == [kept.id])
        #expect(tombstones.orderedIDs(in: [kept, removed]) == [kept.id, removed.id])

        let keptMetadata = PhotoMetadataSnapshot(photoID: kept.id, capturedAt: Date())
        let removedMetadata = PhotoMetadataSnapshot(photoID: removed.id, capturedAt: Date())
        #expect(tombstones.filterMetadata([keptMetadata, removedMetadata]) == [keptMetadata])

        let keptMembership = PhotoAlbumMembershipSnapshot(membership: PhotoAlbumMembership(photoID: kept.id, albumID: UUID()))
        let removedMembership = PhotoAlbumMembershipSnapshot(membership: PhotoAlbumMembership(photoID: removed.id, albumID: UUID()))
        #expect(tombstones.filterMemberships([keptMembership, removedMembership]) == [keptMembership])

        tombstones.reset()
        #expect(tombstones.photoIDs.isEmpty)
        #expect(tombstones.filter([kept, removed]).count == 2)
        #expect(tombstones.filterMetadata([keptMetadata, removedMetadata]).count == 2)
    }
}
