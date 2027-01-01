//
//  GridMetadataEditor+CaptureDate.swift
//  ImageGallery
//
//  Capture-date editing on the grid selection: lazy metadata records, a
//  transactional save with rollback, and undo entries that re-apply them.
//

import Foundation
import SwiftData

extension GridMetadataEditor {
    // MARK: - Capture date

    func presentCaptureDateEditor() {
        guard let first = grid.selectedPhotosInVisible.first else { return }
        grid.captureDateDraft = grid.captureDate(for: first)
        grid.showingCaptureDateEditor = true
    }

    @discardableResult
    func updateCaptureDate(for photo: Photo, to newDate: Date) -> Bool {
        updateCaptureDate(for: [photo], to: newDate)
    }

    @discardableResult
    func updateCaptureDate(for photos: [Photo], to newDate: Date) -> Bool {
        guard !photos.isEmpty, let context = grid.dependencies.state.library.modelContext(),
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
        guard Self.persistCaptureDateStates(edited, in: context, on: grid) else { return false }

        grid.undoManager.registerUndoOnlyResult(
            description: Copy.Detail.undoEditCaptureDate(changedRecords.count),
            affectedPhotoIDs: Set(changedRecords.map(\.photoID)),
            undo: { [weak grid] in
                guard let grid, let context = grid.dependencies.state.library.modelContext() else { return false }
                return Self.persistCaptureDateStates(previous, in: context, on: grid)
            },
            redo: { [weak grid] in
                guard let grid, let context = grid.dependencies.state.library.modelContext() else { return false }
                return Self.persistCaptureDateStates(edited, in: context, on: grid)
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
            grid.dependencies.actions.presentError(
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
    private static func persistCaptureDateStates(
        _ states: [CaptureDateState],
        in context: ModelContext,
        on grid: GridViewModel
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
        guard context.saveWithLog(onError: { [weak grid] error in
            grid?.dependencies.actions.presentError(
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
            grid.metadataByPhotoID[state.record.photoID] = PhotoMetadataSnapshot(metadata: state.record)
        }
        grid.invalidatePhotoData()
        return true
    }

    private static func applyCaptureDateStates(_ states: [CaptureDateState]) {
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
