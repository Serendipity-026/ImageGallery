import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct ProjectHierarchyMigrationTests {
    @Test func v7ProjectsAndMembershipsSurviveUpgradeAndNesting() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = root.appendingPathComponent("projects.store")
        var parentID = UUID()
        var childID = UUID()
        var photoID = UUID()
        do {
            let old = try ModelContainer(for: Schema(versionedSchema: ImageGallerySchemaV7.self), configurations: ModelConfiguration(url: store))
            let parent = ImageGallerySchemaV7.Folder(name: "Parent")
            let child = ImageGallerySchemaV7.Folder(name: "Child")
            let photo = ImageGallerySchemaV7.Photo(filename: "media.pdf", fileURL: root.appendingPathComponent("media.pdf"), fileSize: 42, width: 0, height: 0)
            parentID = parent.id; childID = child.id; photoID = photo.id
            old.mainContext.insert(parent); old.mainContext.insert(child); old.mainContext.insert(photo)
            old.mainContext.insert(ImageGallerySchemaV7.PhotoAlbumMembership(photoID: photo.id, albumID: parent.id))
            old.mainContext.insert(ImageGallerySchemaV7.PhotoAlbumMembership(photoID: photo.id, albumID: child.id))
            try old.mainContext.save()
        }
        do {
            let current = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self), migrationPlan: ImageGalleryMigrationPlan.self, configurations: ModelConfiguration(url: store))
            let folders = try current.mainContext.fetch(FetchDescriptor<Folder>())
            let child = try #require(folders.first { $0.id == childID })
            #expect(child.parentID == nil)
            child.parentID = parentID
            let memberships = try current.mainContext.fetch(FetchDescriptor<PhotoAlbumMembership>())
            #expect(Set(memberships.filter { $0.photoID == photoID }.map(\.albumID)) == Set([parentID, childID]))
            #expect(try current.mainContext.fetchCount(FetchDescriptor<Photo>()) == 1)
            try current.mainContext.save()
        }
        let reopened = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self), migrationPlan: ImageGalleryMigrationPlan.self, configurations: ModelConfiguration(url: store))
        #expect(try reopened.mainContext.fetch(FetchDescriptor<Folder>()).first { $0.id == childID }?.parentID == parentID)
    }
}
