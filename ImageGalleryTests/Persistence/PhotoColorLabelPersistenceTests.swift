import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct PhotoColorLabelPersistenceTests {
    @Test func currentStoreRoundTripsRelationshipsAndTrashedState() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = root.appendingPathComponent("fixture.store")
        var photoID = UUID()

        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                configurations: ModelConfiguration(url: store)
            )
            let photo = Photo(filename: "photo.jpg", fileURL: root.appendingPathComponent("photo.jpg"), fileSize: 10, width: 20, height: 10)
            photo.rating = 4
            photo.note = "preserved"
            photo.rawFileURL = root.appendingPathComponent("photo.raw")
            let folder = Folder(name: "Album")
            let tag = Tag(name: "Tag")
            photo.folder = folder
            photo.tags = [tag]
            photoID = photo.id
            let trashed = Photo(filename: "trash.jpg", fileURL: root.appendingPathComponent("trash.jpg"), fileSize: 1, width: 1, height: 1)
            trashed.trashedAt = Date()
            container.mainContext.insert(photo)
            container.mainContext.insert(folder)
            container.mainContext.insert(tag)
            container.mainContext.insert(SmartFolder(name: "Smart"))
            container.mainContext.insert(PhotoMetadata(photoID: photoID, capturedAt: Date(), captureDateSource: .legacyImportTime))
            container.mainContext.insert(PhotoAlbumMembership(photoID: photoID, albumID: folder.id))
            container.mainContext.insert(trashed)
            try container.mainContext.save()
        }

        let reopened = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            configurations: ModelConfiguration(url: store)
        )
        let context = reopened.mainContext
        let photos = try context.fetch(FetchDescriptor<Photo>())
        let photo = try #require(photos.first { $0.id == photoID })
        #expect(photo.rating == 4)
        #expect(photo.note == "preserved")
        #expect(photo.rawFileURL?.lastPathComponent == "photo.raw")
        #expect(photo.folder?.name == "Album")
        #expect(photo.tags.first?.name == "Tag")
        #expect(photo.colorLabel == nil)
        #expect(photos.contains { $0.trashedAt != nil })
        #expect(try context.fetchCount(FetchDescriptor<SmartFolder>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<PhotoMetadata>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<PhotoAlbumMembership>()) == 1)
    }

    @Test func currentStorePersistsColorLabelAndWebSourceAcrossReopen() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = root.appendingPathComponent("fixture.store")
        let page = URL(string: "https://example.com/design")!
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                configurations: ModelConfiguration(url: store)
            )
            let photo = Photo(filename: "photo.jpg", fileURL: root.appendingPathComponent("photo.jpg"), fileSize: 10, width: 20, height: 10)
            photo.colorLabel = "red"
            container.mainContext.insert(photo)
            try container.mainContext.save()
        }
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                configurations: ModelConfiguration(url: store)
            )
            let photo = try #require(try container.mainContext.fetch(FetchDescriptor<Photo>()).first)
            #expect(photo.colorLabel == "red")
            #expect(photo.sourcePageURL == nil)
            photo.sourcePageURL = page
            try container.mainContext.save()
        }
        let reopened = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            configurations: ModelConfiguration(url: store)
        )
        let photo = try #require(try reopened.mainContext.fetch(FetchDescriptor<Photo>()).first)
        #expect(photo.colorLabel == "red")
        #expect(photo.sourcePageURL == page)
    }
}
