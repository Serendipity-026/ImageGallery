import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@Suite("NP-902.1 photo note editing")
@MainActor
struct PhotoNoteEditingTests {
    private static let defaults = FakeUserDefaults()

    private func makeModel() throws -> (ContentViewModel, ModelContainer, Photo) {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self, SmartFolder.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = ContentViewModel(
            settings: UserSettings(defaults: Self.defaults),
            modelContext: context
        )
        let photo = Photo(
            filename: "note.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/np-902-1-note.jpg"),
            fileSize: 1,
            width: 100,
            height: 100
        )
        context.insert(photo)
        try context.save()
        model.grid.replaceAllPhotos([photo])
        return (model, container, photo)
    }

    @Test func editPersistsAndImmediatelyBecomesSearchable() throws {
        let (model, container, photo) = try makeModel()
        let context = container.mainContext

        #expect(model.grid.metadataEditor.updateNote(for: photo, to: "杭州 西湖\n夏日下午"))
        #expect(photo.note == "杭州 西湖\n夏日下午")
        #expect(PhotoSearch.matches(photo, query: "西湖"))

        let fetched = try context.fetch(FetchDescriptor<Photo>())
        #expect(fetched.first?.note == "杭州 西湖\n夏日下午")
    }

    @Test func editSupportsDatabaseBackedUndoAndRedo() throws {
        let (model, container, photo) = try makeModel()
        let context = container.mainContext
        photo.note = "原备注"
        try context.save()

        #expect(model.grid.metadataEditor.updateNote(for: photo, to: "新备注"))
        #expect(model.undoManager.canUndo)

        model.undoManager.undo()
        #expect(photo.note == "原备注")
        #expect(try context.fetch(FetchDescriptor<Photo>()).first?.note == "原备注")

        model.undoManager.redo()
        #expect(photo.note == "新备注")
        #expect(try context.fetch(FetchDescriptor<Photo>()).first?.note == "新备注")
    }

    @Test func failedSaveRestoresTheLastCommittedValue() {
        let photo = Photo(
            filename: "failure.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/np-902-1-failure.jpg"),
            fileSize: 1,
            width: 10,
            height: 10
        )
        photo.note = "最后成功值"

        let saved = PhotoNotePersistence.apply("不能落盘的值", to: photo) { false }

        #expect(!saved)
        #expect(photo.note == "最后成功值")
    }

    @Test func noContextDoesNotMutateThePhoto() {
        let model = ContentViewModel(settings: UserSettings(defaults: Self.defaults))
        let photo = Photo(
            filename: "detached.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/np-902-1-detached.jpg"),
            fileSize: 1,
            width: 10,
            height: 10
        )
        photo.note = "原值"

        #expect(!model.grid.metadataEditor.updateNote(for: photo, to: "新值"))
        #expect(photo.note == "原值")
        #expect(!model.undoManager.canUndo)
    }
}
