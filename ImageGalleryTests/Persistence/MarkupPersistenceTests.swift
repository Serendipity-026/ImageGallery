import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct MarkupPersistenceTests {
    private func makePhoto() -> Photo {
        Photo(
            filename: "photo.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/markup-photo.jpg"),
            fileSize: 10,
            width: 20,
            height: 10
        )
    }

    @Test func saveWritesMarkupAndRegistersUndo() throws {
        let container = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let photo = makePhoto()
        context.insert(photo)
        let oldData = Data([1, 2, 3])
        photo.markupData = oldData
        try context.save()

        let newData = Data([4, 5, 6])
        let undoManager = ImageGalleryUndoManager()
        var errors: [Error] = []
        let saved = MarkupPersistence.save(
            newData,
            to: photo,
            in: context,
            undoManager: undoManager,
            onError: { errors.append($0) }
        )

        #expect(saved)
        #expect(photo.markupData == newData)
        #expect(errors.isEmpty)
        #expect(undoManager.canUndo)

        undoManager.undo()
        #expect(photo.markupData == oldData)
    }

    @Test func failedSaveRestoresPreviousMarkup() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = root.appendingPathComponent("markup.store")
        let oldData = Data([9, 9])
        var photoID = UUID()

        do {
            let writable = try ModelContainer(
                for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
                configurations: ModelConfiguration(url: store)
            )
            let photo = makePhoto()
            photo.markupData = oldData
            photoID = photo.id
            writable.mainContext.insert(photo)
            try writable.mainContext.save()
        }

        // Reopening the store read-only makes the next context.save() fail.
        let readOnly = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            configurations: ModelConfiguration(url: store, allowsSave: false)
        )
        let context = readOnly.mainContext
        let descriptor = FetchDescriptor<Photo>(predicate: #Predicate { $0.id == photoID })
        let photo = try #require(try context.fetch(descriptor).first)

        var errors: [Error] = []
        let saved = MarkupPersistence.save(
            Data([7, 7]),
            to: photo,
            in: context,
            onError: { errors.append($0) }
        )

        #expect(!saved)
        #expect(photo.markupData == oldData)
        #expect(errors.count == 1)
    }
}
