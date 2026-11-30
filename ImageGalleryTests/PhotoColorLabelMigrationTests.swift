import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct PhotoColorLabelMigrationTests {
    @Test func migratesV6AndPersistsWebSource() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = root.appendingPathComponent("fixture.store")
        let page = URL(string: "https://example.com/design")!
        do {
            let old = try ModelContainer(for: Schema(versionedSchema: ImageGallerySchemaV6.self), configurations: ModelConfiguration(url: store))
            let photo = ImageGallerySchemaV6.Photo(filename: "photo.jpg", fileURL: root.appendingPathComponent("photo.jpg"), fileSize: 10, width: 20, height: 10)
            photo.colorLabel = "red"
            old.mainContext.insert(photo)
            try old.mainContext.save()
        }
        do {
            let current = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self), migrationPlan: ImageGalleryMigrationPlan.self, configurations: ModelConfiguration(url: store))
            let photo = try #require(current.mainContext.fetch(FetchDescriptor<Photo>()).first)
            #expect(photo.colorLabel == "red")
            #expect(photo.sourcePageURL == nil)
            photo.sourcePageURL = page
            try current.mainContext.save()
        }
        let reopened = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self), migrationPlan: ImageGalleryMigrationPlan.self, configurations: ModelConfiguration(url: store))
        #expect(try reopened.mainContext.fetch(FetchDescriptor<Photo>()).first?.sourcePageURL == page)
    }
    @Test func migratesV5AndPersistsColorWithoutLosingPhotoData() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = root.appendingPathComponent("fixture.store")
        var id = UUID()
        do {
            let old = try ModelContainer(for: Schema(versionedSchema: ImageGallerySchemaV5.self),
                configurations: ModelConfiguration(url: store))
            let photo = ImageGallerySchemaV5.Photo(filename: "photo.jpg", fileURL: root.appendingPathComponent("photo.jpg"), fileSize: 10, width: 20, height: 10)
            photo.rating = 4
            photo.note = "preserved"
            photo.rawFileURL = root.appendingPathComponent("photo.raw")
            let folder = ImageGallerySchemaV5.Folder(name: "Album")
            let tag = ImageGallerySchemaV5.Tag(name: "Tag")
            photo.folder = folder
            photo.tags = [tag]
            id = photo.id
            old.mainContext.insert(photo)
            old.mainContext.insert(folder)
            old.mainContext.insert(tag)
            old.mainContext.insert(ImageGallerySchemaV5.SmartFolder(name: "Smart"))
            old.mainContext.insert(ImageGallerySchemaV5.PhotoMetadata(
                photoID: id, capturedAt: Date(), captureDateSourceRawValue: "legacyImportTime"))
            old.mainContext.insert(ImageGallerySchemaV5.PhotoAlbumMembership(photoID: id, albumID: folder.id))
            let trashed = ImageGallerySchemaV5.Photo(filename: "trash.jpg", fileURL: root.appendingPathComponent("trash.jpg"), fileSize: 1, width: 1, height: 1)
            trashed.trashedAt = Date()
            old.mainContext.insert(trashed)
            try old.mainContext.save()
        }
        do {
            let current = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                migrationPlan: ImageGalleryMigrationPlan.self, configurations: ModelConfiguration(url: store))
            let photos = try current.mainContext.fetch(FetchDescriptor<Photo>())
            let photo = try #require(photos.first { $0.id == id })
            #expect(photo.id == id)
            #expect(photo.rating == 4)
            #expect(photo.note == "preserved")
            #expect(photo.rawFileURL?.lastPathComponent == "photo.raw")
            #expect(photo.folder?.name == "Album")
            #expect(photo.tags.first?.name == "Tag")
            #expect(photo.colorLabel == nil)
            #expect(photos.contains { $0.trashedAt != nil })
            #expect(try current.mainContext.fetchCount(FetchDescriptor<SmartFolder>()) == 1)
            #expect(try current.mainContext.fetchCount(FetchDescriptor<PhotoMetadata>()) == 1)
            #expect(try current.mainContext.fetchCount(FetchDescriptor<PhotoAlbumMembership>()) == 1)
            photo.colorLabel = "red"
            try current.mainContext.save()
        }
        let reopened = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            migrationPlan: ImageGalleryMigrationPlan.self, configurations: ModelConfiguration(url: store))
        #expect(try reopened.mainContext.fetch(FetchDescriptor<Photo>()).first { $0.id == id }?.colorLabel == "red")
    }
}
