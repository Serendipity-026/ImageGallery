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
        guard !photos.isEmpty, let context = dependencies.state.library.modelContext(),
              photos.allSatisfy({ $0.modelContext === context }) else { return false }
        guard let records = metadataRecords(for: photos, in: context),
              records.count == photos.count
        else { return false }

        // Preserve original provenance when a material already has the
        // requested date, and avoid a no-op save and undo entry.
        let changedRecords = records.filter { $0.capturedAt != newDate }
        guard !changedRecords.isEmpty else { return true }
        for record in changedRecords where record.modelContext == nil {
            context.insert(record)
        }

        let previous = changedRecords.map {
            CaptureDateState(
                record: $0,
                date: $0.capturedAt,
                source: $0.captureDateSource,
                updatedAt: $0.updatedAt
            )
        }
        let edited = changedRecords.map {
            CaptureDateState(
                record: $0,
                date: newDate,
                source: .userEdited,
                updatedAt: .now
            )
        }
        guard persistCaptureDateStates(edited, in: context) else { return false }

        undoManager.registerUndoOnlyResult(
            description: Copy.Detail.undoEditCaptureDate(changedRecords.count),
            affectedPhotoIDs: Set(changedRecords.map(\.photoID)),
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
    ) -> [PhotoMetadata]? {
        let photoIDs = photos.map(\.id)
        let existing: [PhotoMetadata]
        do {
            existing = try context.fetch(FetchDescriptor<PhotoMetadata>(
                predicate: #Predicate { photoIDs.contains($0.photoID) }
            ))
        } catch {
            // A failed read is not evidence that no metadata exists. Creating
            // replacement records here could duplicate a real record and
            // leave the visible inspector out of sync with persisted data.
            dependencies.actions.presentError(
                GalleryError.photoMetadataUpdateFailed(
                    operation: .setCaptureDate,
                    underlying: error
                )
            )
            return nil
        }
        var recordsByPhotoID = Dictionary(
            uniqueKeysWithValues: existing.map { ($0.photoID, $0) }
        )
        return photos.map { photo in
            if let existing = recordsByPhotoID[photo.id] { return existing }
            let record = PhotoMetadata(
                photoID: photo.id,
                capturedAt: photo.importedAt,
                captureDateSource: .legacyImportTime
            )
            recordsByPhotoID[photo.id] = record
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
        for state in states {
            metadataByPhotoID[state.record.photoID] = PhotoMetadataSnapshot(metadata: state.record)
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
