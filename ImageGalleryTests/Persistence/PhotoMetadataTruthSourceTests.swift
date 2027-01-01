import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct PhotoMetadataTruthSourceTests {
    private static let defaults = FakeUserDefaults()

    private func makeModel(photoCount: Int = 2) throws -> (ContentViewModel, ModelContainer, [Photo], [PhotoMetadata]) {
        let container = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let model = ContentViewModel(
            settings: UserSettings(defaults: Self.defaults),
            modelContext: container.mainContext
        )
        var photos: [Photo] = []
        var metadata: [PhotoMetadata] = []
        for index in 0..<photoCount {
            let photo = Photo(
                filename: "photo-\(index).jpg",
                fileURL: URL(fileURLWithPath: "/tmp/photo-\(index).jpg"),
                fileSize: 1,
                width: 10,
                height: 10
            )
            photo.importedAt = Date(timeIntervalSince1970: TimeInterval(100 + index))
            let record = PhotoMetadata(
                photoID: photo.id,
                capturedAt: ISO8601DateFormatter().date(
                    from: "2026-07-0\(2 - index)T12:00:00Z"
                )!,
                captureDateSource: .exifOriginal,
                originalTimeZoneOffsetMinutes: 480,
                originalDateTimeText: "2026:07:0\(2 - index) 12:00:00",
                camera: index == 0 ? "Canon EOS R5" : "NIKON D850",
                iso: index == 0 ? 400 : 100
            )
            container.mainContext.insert(photo)
            container.mainContext.insert(record)
            photos.append(photo)
            metadata.append(record)
        }
        try container.mainContext.save()
        model.grid.replaceAllPhotos(photos)
        model.grid.replaceAllMetadata(metadata)
        return (model, container, photos, metadata)
    }

    @Test func dateSortUsesCapturedAtInsteadOfImportedAt() throws {
        let (model, container, photos, _) = try makeModel()
        model.grid.sortOption = .importedAtDesc
        #expect(model.grid.visiblePhotos.map(\.id) == [photos[0].id, photos[1].id])
        // importedAt ordering is the opposite, proving the metadata date won.
        #expect(photos[0].importedAt < photos[1].importedAt)
        withExtendedLifetime(container) {}
    }

    @Test func searchUsesPersistedCameraISOAndCaptureDate() throws {
        let (model, container, photos, _) = try makeModel()
        model.grid.setSearchTextImmediately("Canon")
        #expect(model.grid.visiblePhotos.map(\.id) == [photos[0].id])
        model.grid.setSearchTextImmediately("400")
        #expect(model.grid.visiblePhotos.map(\.id) == [photos[0].id])
        model.grid.setSearchTextImmediately("2026-07-02")
        #expect(model.grid.visiblePhotos.map(\.id) == [photos[0].id])
        withExtendedLifetime(container) {}
    }

    @Test func singleAndBatchDateEditsPersistAndUndoRedo() throws {
        let (model, container, photos, metadata) = try makeModel()
        let editedDate = Date(timeIntervalSince1970: 9_999)
        let originalDates = metadata.map(\.capturedAt)

        #expect(model.grid.metadataEditor.updateCaptureDate(for: photos, to: editedDate))
        #expect(metadata.allSatisfy { $0.capturedAt == editedDate })
        #expect(metadata.allSatisfy { $0.captureDateSource == .userEdited })
        #expect(model.undoManager.canUndo)

        model.undoManager.undo()
        #expect(metadata.map(\.capturedAt) == originalDates)
        #expect(metadata.allSatisfy { $0.captureDateSource == .exifOriginal })

        model.undoManager.redo()
        #expect(metadata.allSatisfy { $0.capturedAt == editedDate })
        let fetched = try container.mainContext.fetch(FetchDescriptor<PhotoMetadata>())
        #expect(fetched.allSatisfy { $0.capturedAt == editedDate })
    }

    @Test func unchangedDatePreservesProvenanceAndDoesNotCreateUndo() throws {
        let (model, container, photos, metadata) = try makeModel(photoCount: 1)
        let originalUpdateTime = metadata[0].updatedAt

        #expect(model.grid.metadataEditor.updateCaptureDate(for: photos, to: metadata[0].capturedAt))
        #expect(metadata[0].captureDateSource == .exifOriginal)
        #expect(metadata[0].updatedAt == originalUpdateTime)
        #expect(!model.undoManager.canUndo)
        withExtendedLifetime(container) {}
    }

    @Test func batchDateEditLeavesMatchingMaterialProvenanceUnchanged() throws {
        let (model, container, photos, metadata) = try makeModel()
        let firstDate = metadata[0].capturedAt
        let secondDate = metadata[1].capturedAt

        #expect(model.grid.metadataEditor.updateCaptureDate(for: photos, to: firstDate))
        #expect(metadata[0].captureDateSource == .exifOriginal)
        #expect(metadata[1].capturedAt == firstDate)
        #expect(metadata[1].captureDateSource == .userEdited)
        model.undoManager.undo()
        #expect(metadata[0].capturedAt == firstDate)
        #expect(metadata[0].captureDateSource == .exifOriginal)
        #expect(metadata[1].capturedAt == secondDate)
        #expect(metadata[1].captureDateSource == .exifOriginal)
        model.undoManager.redo()
        #expect(metadata[1].capturedAt == firstDate)
        #expect(metadata[0].captureDateSource == .exifOriginal)
        withExtendedLifetime(container) {}
    }

    @Test func unchangedFallbackDateDoesNotInsertMetadata() throws {
        let (model, container, photos, metadata) = try makeModel(photoCount: 1)
        container.mainContext.delete(metadata[0])
        try container.mainContext.save()

        #expect(model.grid.metadataEditor.updateCaptureDate(for: photos, to: photos[0].importedAt))
        #expect(try container.mainContext.fetchCount(FetchDescriptor<PhotoMetadata>()) == 0)
        #expect(!container.mainContext.hasChanges)
        #expect(!model.undoManager.canUndo)
    }

    @Test func changingFallbackDateCreatesMetadata() throws {
        let (model, container, photos, metadata) = try makeModel(photoCount: 1)
        container.mainContext.delete(metadata[0])
        try container.mainContext.save()
        let newDate = Date(timeIntervalSince1970: 12345)

        #expect(model.grid.metadataEditor.updateCaptureDate(for: photos, to: newDate))
        let created = try #require(container.mainContext.fetch(FetchDescriptor<PhotoMetadata>()).first)
        #expect(created.capturedAt == newDate)
        #expect(created.captureDateSource == .userEdited)
        model.undoManager.undo()
        #expect(created.capturedAt == photos[0].importedAt)
        #expect(created.captureDateSource == .legacyImportTime)
    }

    @Test func dateGroupingUsesCapturedAtInsteadOfImportedAt() throws {
        let (_, container, photos, metadata) = try makeModel(photoCount: 1)
        let capturedDate = ISO8601DateFormatter().date(from: "2026-07-19T12:00:00Z")!
        photos[0].importedAt = Date(timeIntervalSince1970: 0)
        metadata[0].capturedAt = capturedDate
        // The timeline renderer was removed; the surviving date-grouping entry
        // point must still prefer persisted capture metadata over importedAt.
        let groups = PhotoStats.groupByDate(
            photos,
            now: capturedDate,
            metadataByPhotoID: [photos[0].id: PhotoMetadataSnapshot(metadata: metadata[0])]
        )
        #expect(groups.first?.id == "today")
        withExtendedLifetime(container) {}
    }
}
