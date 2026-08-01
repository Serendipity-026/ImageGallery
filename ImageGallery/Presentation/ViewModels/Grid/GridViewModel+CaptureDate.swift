import Foundation
import SwiftData

extension GridViewModel {
    func presentCaptureDateEditor() {
        guard let first = selectedPhotosInVisible.first else { return }
        captureDateDraft = captureDate(for: first)
        showingCaptureDateEditor = true
    }

    @discardableResult
    func updateCaptureDate(for photo: Photo, to newDate: Date) -> Bool {
        updateCaptureDate(for: [photo], to: newDate)
    }

    @discardableResult
    func updateCaptureDate(for photos: [Photo], to newDate: Date) -> Bool {
        guard !photos.isEmpty, let context = dependencies.state.library.modelContext() else { return false }
        let records = metadataRecords(for: photos, in: context)
        guard records.count == photos.count else { return false }

        let previous = records.map {
            CaptureDateState(
                record: $0,
                date: $0.capturedAt,
                source: $0.captureDateSource,
                updatedAt: $0.updatedAt
            )
        }
        let edited = records.map {
            CaptureDateState(
                record: $0,
                date: newDate,
                source: .userEdited,
                updatedAt: .now
            )
        }
        guard persistCaptureDateStates(edited, in: context) else { return false }

        undoManager.registerUndoOnlyResult(
            description: Copy.undoEditCaptureDate(photos.count),
            undo: { [weak self] in
                guard let self, let context = self.dependencies.state.library.modelContext() else { return false }
                return self.persistCaptureDateStates(previous, in: context)
            },
            redo: { [weak self] in
                guard let self, let context = self.dependencies.state.library.modelContext() else { return false }
                return self.persistCaptureDateStates(edited, in: context)
            }
        )
        return true
    }

    private func metadataRecords(
        for photos: [Photo],
        in context: ModelContext
    ) -> [PhotoMetadata] {
        photos.map { photo in
            if let existing = metadataByPhotoID[photo.id] { return existing }
            let record = PhotoMetadata(
                photoID: photo.id,
                capturedAt: photo.importedAt,
                captureDateSource: .legacyImportTime
            )
            context.insert(record)
            metadataByPhotoID[photo.id] = record
            return record
        }
    }

    @discardableResult
    private func persistCaptureDateStates(
        _ states: [CaptureDateState],
        in context: ModelContext
    ) -> Bool {
        let rollback = states.map {
            CaptureDateState(
                record: $0.record,
                date: $0.record.capturedAt,
                source: $0.record.captureDateSource,
                updatedAt: $0.record.updatedAt
            )
        }
        applyCaptureDateStates(states)
        guard context.saveWithLog(onError: { [weak self] error in
            self?.dependencies.actions.presentError(
                GalleryError.photoMetadataUpdateFailed(
                    operation: .setCaptureDate,
                    underlying: error
                )
            )
        }) else {
            applyCaptureDateStates(rollback)
            return false
        }
        invalidatePhotoData()
        return true
    }

    private func applyCaptureDateStates(_ states: [CaptureDateState]) {
        for state in states {
            state.record.capturedAt = state.date
            state.record.captureDateSource = state.source
            state.record.updatedAt = state.updatedAt
        }
    }
}

private struct CaptureDateState {
    let record: PhotoMetadata
    let date: Date
    let source: PhotoCaptureDateSource
    let updatedAt: Date
}
