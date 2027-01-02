//
//  PhotoRotationCoordinator.swift
//  ImageGallery
//
//  Window-owned queue that serializes rotation commands over frozen IDs.
//

import Foundation
import SwiftData
import os

/// Window-owned command queue. Targets are frozen IDs, not SwiftData objects
/// or the selection that happens to be current when background work finishes.
@MainActor
final class PhotoRotationCoordinator {
    struct Outcome {
        let requestedCount: Int
        let rotatedCount: Int
    }

    private var tail: Task<Void, Never>?
    private var tailID: UUID?

    @discardableResult
    func enqueue(
        photoIDs: [UUID], clockwise: Bool, context: ModelContext,
        undoManager: ImageGalleryUndoManager, storage: PhotoStorage = .shared,
        didCommit: @escaping ([UUID]) -> Void,
        didFinish: @escaping (Outcome) -> Void,
        didFailVersionSwitch: @escaping () -> Void
    ) -> Task<Void, Never> {
        var seen = Set<UUID>()
        let ids = photoIDs.filter { seen.insert($0).inserted }
        let previous = tail
        let requestID = UUID()
        tailID = requestID
        let task = Task { @MainActor [weak self] in
            await previous?.value
            guard let self else { return }
            defer { self.releaseTail(requestID) }
            guard !Task.isCancelled, !ids.isEmpty else { return }
            await self.perform(
                ids: ids, clockwise: clockwise, context: context,
                undoManager: undoManager, storage: storage, didCommit: didCommit,
                didFinish: didFinish, didFailVersionSwitch: didFailVersionSwitch
            )
        }
        tail = task
        return task
    }

    private func releaseTail(_ requestID: UUID) {
        if tailID == requestID {
            tail = nil
            tailID = nil
        }
    }

    private func perform(
        ids: [UUID], clockwise: Bool, context: ModelContext,
        undoManager: ImageGalleryUndoManager, storage: PhotoStorage,
        didCommit: @escaping ([UUID]) -> Void, didFinish: (Outcome) -> Void,
        didFailVersionSwitch: @escaping () -> Void
    ) async {
        let protection = LibraryMutationPublication.beginDraft(affecting: Set(ids), in: context)
        defer { protection.end() }
        let rotation = await rotateAll(
            ids: ids, clockwise: clockwise, context: context, storage: storage, didCommit: didCommit
        )
        if !rotation.changes.isEmpty {
            registerUndo(
                for: rotation.changes, context: context, storage: storage,
                undoManager: undoManager, didCommit: didCommit, didFailVersionSwitch: didFailVersionSwitch
            )
        }
        didFinish(Outcome(requestedCount: rotation.requestedCount, rotatedCount: rotation.changes.count))
    }

    private struct RotationBatch {
        let changes: [PhotoRotationTransaction.Change]
        let requestedCount: Int
    }

    private func rotateAll(
        ids: [UUID], clockwise: Bool, context: ModelContext, storage: PhotoStorage,
        didCommit: @escaping ([UUID]) -> Void
    ) async -> RotationBatch {
        var changes: [PhotoRotationTransaction.Change] = []
        // Only image targets count as requested; media that opens in another
        // app was never rotatable, so it is not a failure.
        var requestCount = 0
        for id in ids {
            if Task.isCancelled { break }
            do {
                // A previous queued rotation may have switched the URL. Read
                // the committed version now instead of replaying a stale URL.
                let current = try ModelContext(context.container).fetch(
                    FetchDescriptor<Photo>(
                        predicate: #Predicate { $0.id == id }
                    )
                ).first
                guard let current,
                    LibraryMediaKind.candidate(for: current.fileURL) == .image
                else { continue }
                requestCount += 1
                let change = try await PhotoRotationTransaction.rotate(
                    photoID: id, expectedURL: current.fileURL, clockwise: clockwise,
                    storage: storage, container: context.container,
                    didCommit: { state in didCommit([state.photoID]) }
                )
                changes.append(change)
            } catch is CancellationError {
                break
            } catch {
                Logger.swiftData.error("Rotation command failed: \(error.localizedDescription, privacy: .private)")
            }
        }
        return RotationBatch(changes: changes, requestedCount: requestCount)
    }

    private func registerUndo(
        for changes: [PhotoRotationTransaction.Change], context: ModelContext, storage: PhotoStorage,
        undoManager: ImageGalleryUndoManager, didCommit: @escaping ([UUID]) -> Void,
        didFailVersionSwitch: @escaping () -> Void
    ) {
        undoManager.registerUndoOnlyAsyncResult(
            description: Copy.Library.undoRotate(changes.count),
            affectedPhotoIDs: Set(changes.map { $0.after.photoID }),
            undo: { [weak self] in
                guard let self else { return false }
                return await self.switchVersions(
                    changes, restoringOriginals: true, context: context, storage: storage,
                    didCommit: didCommit, didFail: didFailVersionSwitch
                )
            },
            redo: { [weak self] in
                guard let self else { return false }
                return await self.switchVersions(
                    changes, restoringOriginals: false, context: context, storage: storage,
                    didCommit: didCommit, didFail: didFailVersionSwitch
                )
            }
        )
    }

    private func switchVersions(
        _ changes: [PhotoRotationTransaction.Change], restoringOriginals: Bool,
        context: ModelContext, storage: PhotoStorage,
        didCommit: ([UUID]) -> Void, didFail: () -> Void
    ) async -> Bool {
        let protection = LibraryMutationPublication.beginDraft(
            affecting: Set(changes.map { $0.after.photoID }), in: context
        )
        defer { protection.end() }
        do {
            _ = try await PhotoRotationTransaction.switchVersions(
                changes, restoringOriginals: restoringOriginals,
                storage: storage, container: context.container,
                didCommit: { didCommit($0.map(\.photoID)) }
            )
            return true
        } catch is CancellationError {
            return false
        } catch {
            Logger.swiftData.error("Rotation version switch failed: \(error.localizedDescription, privacy: .private)")
            didFail()
            return false
        }
    }
}
