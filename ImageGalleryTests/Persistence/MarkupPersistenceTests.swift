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
        // A read-only store (allowsSave: false) crashed the macOS test host on
        // CI, so the save failure is injected through the saveContext seam.
        let container = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let photo = makePhoto()
        let oldData = Data([9, 9])
        photo.markupData = oldData
        context.insert(photo)
        try context.save()

        let saveError = NSError(domain: "MarkupPersistenceTests", code: 1)
        var errors: [Error] = []
        let saved = MarkupPersistence.save(
            Data([7, 7]),
            to: photo,
            in: context,
            onError: { errors.append($0) },
            saveContext: { throw saveError }
        )

        #expect(!saved)
        #expect(photo.markupData == oldData)
        #expect(errors.count == 1)
        #expect((errors.first as NSError?)?.domain == "MarkupPersistenceTests")
    }
}
