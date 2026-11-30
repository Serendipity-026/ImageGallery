import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct ProjectHierarchyPersistenceTests {
    @Test func currentStorePersistsProjectNestingAndMembershipsAcrossReopen() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = root.appendingPathComponent("projects.store")
        var parentID = UUID()
        var childID = UUID()
        var photoID = UUID()
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                configurations: ModelConfiguration(url: store)
            )
            let parent = Folder(name: "Parent")
            let child = Folder(name: "Child")
            let photo = Photo(filename: "media.pdf", fileURL: root.appendingPathComponent("media.pdf"), fileSize: 42, width: 0, height: 0)
            parentID = parent.id; childID = child.id; photoID = photo.id
            container.mainContext.insert(parent)
            container.mainContext.insert(child)
            container.mainContext.insert(photo)
            container.mainContext.insert(PhotoAlbumMembership(photoID: photo.id, albumID: parent.id))
            container.mainContext.insert(PhotoAlbumMembership(photoID: photo.id, albumID: child.id))
            try container.mainContext.save()
        }
        do {
            let container = try ModelContainer(
                for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                configurations: ModelConfiguration(url: store)
            )
            let context = container.mainContext
            let folders = try context.fetch(FetchDescriptor<Folder>())
            #expect(folders.count == 2)
            let child = try #require(folders.first { $0.id == childID })
            #expect(child.parentID == nil)
            child.parentID = parentID
            let memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>())
            #expect(Set(memberships.filter { $0.photoID == photoID }.map(\.albumID)) == Set([parentID, childID]))
            #expect(try context.fetchCount(FetchDescriptor<Photo>()) == 1)
            try context.save()
        }
        let reopened = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            configurations: ModelConfiguration(url: store)
        )
        #expect(try reopened.mainContext.fetch(FetchDescriptor<Folder>()).first { $0.id == childID }?.parentID == parentID)
    }
}
