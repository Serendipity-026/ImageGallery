//
//  PhotoRotationTransaction.swift
//  ImageGallery
//
//  Copy-on-write rotation that keeps the original bytes for exact undo.
//

import Foundation
import ImageIO
import SwiftData

/// A rotation edits a new managed copy. The existing bytes are never rewritten
/// and remain available for an exact-byte undo while Change is retained.
@MainActor
enum PhotoRotationTransaction {
    enum ChangeError: Error { case stalePhoto, unsupportedImage, changedFile }

    nonisolated struct State: Sendable {
        let photoID: UUID
        let filename: String
        let identity: PhotoFileIdentity

        @MainActor func publish(to photo: Photo) {
            guard photo.id == photoID else { return }
            photo.fileURL = identity.url
            photo.filename = filename
            photo.fileHash = identity.sha256
            photo.fileSize = identity.byteCount
            photo.width = identity.width
            photo.height = identity.height
        }
    }

    struct Change {
        let before: State
        let after: State
        // Ownership is intentionally part of the result, not a global cache.
        // Both undo and redo closures retain the same lease.
        private let lease: OriginalEditRetention.Lease

        fileprivate init(before: State, after: State, lease: OriginalEditRetention.Lease) {
            self.before = before
            self.after = after
            self.lease = lease
        }
    }

    static func rotate(
        photoID: UUID, expectedURL: URL, clockwise: Bool,
        storage: PhotoStorage, container: ModelContainer,
        beforeSave: () throws -> Void = {},
        didCommit: (State) -> Void = { _ in }
    ) async throws -> Change {
        let context = ModelContext(container)
        guard
            let photo = try context.fetch(
                FetchDescriptor<Photo>(
                    predicate: #Predicate { $0.id == photoID }
                )
            ).first, !photo.isInTrash,
            photo.fileURL.standardizedFileURL.path == expectedURL.standardizedFileURL.path,
            storage.isManagedPhotoFile(expectedURL)
        else { throw ChangeError.stalePhoto }
        let filename = photo.filename
        // Do not accumulate UUID prefixes on every consecutive rotation.
        let destination = try storage.makeImportDestination(
            for: URL(fileURLWithPath: "edit.\(expectedURL.pathExtension)")
        )
        let lease = try OriginalEditRetention.hold(
            original: expectedURL, replacement: destination, storage: storage, container: container,
            photoID: photoID
        )
        do {
            let preparation = Task.detached(priority: .userInitiated) {
                try prepareRotation(
                    expectedURL: expectedURL, destination: destination, clockwise: clockwise, storage: storage
                )
            }
            let identities = try await withTaskCancellationHandler {
                try await preparation.value
            } onCancel: {
                preparation.cancel()
            }
            let before = State(photoID: photoID, filename: filename, identity: identities.0)
            let after = State(photoID: photoID, filename: filename, identity: identities.1)
            try commit(
                expected: [before], targets: [after], storage: storage, container: container, beforeSave: beforeSave)
            didCommit(after)
            return Change(before: before, after: after, lease: lease)
        } catch {
            lease.discard()
            throw error
        }
    }

    /// Reads the source identity, applies the rotated bytes to the managed
    /// destination, and verifies the source did not change underneath us.
    nonisolated private static func prepareRotation(
        expectedURL: URL, destination: URL, clockwise: Bool, storage: PhotoStorage
    ) throws -> (PhotoFileIdentity, PhotoFileIdentity) {
        let before = try PhotoFileIdentity.read(at: expectedURL, readsEXIF: false)
        guard let source = CGImageSourceCreateWithURL(expectedURL as CFURL, nil),
            CGImageSourceGetCount(source) == 1,
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        else {
            throw ChangeError.unsupportedImage
        }
        let original =
            (properties[kCGImagePropertyOrientation] as? UInt32)
            .flatMap(PhotoOrientation.init(rawValue:)) ?? .up
        try storage.copyImportFile(from: expectedURL, to: destination)
        try Task.checkCancellation()
        let orientation = clockwise ? original.rotated90Clockwise() : original.rotated90CounterClockwise()
        guard PhotoRotationService.applyOrientation(orientation, to: destination) else {
            throw ChangeError.unsupportedImage
        }
        let after = try PhotoFileIdentity.read(at: destination, readsEXIF: false)
        guard before.isCurrent(at: expectedURL) else { throw ChangeError.changedFile }
        return (before, after)
    }

    /// All selected versions are checked off the main actor, then committed in
    /// one transaction. A failure cannot advance only part of an undo batch.
    static func switchVersions(
        _ changes: [Change], restoringOriginals: Bool,
        storage: PhotoStorage, container: ModelContainer,
        beforeSave: () throws -> Void = {},
        didCommit: ([State]) -> Void = { _ in }
    ) async throws -> [State] {
        let expected = changes.map { restoringOriginals ? $0.after : $0.before }
        let targets = changes.map { restoringOriginals ? $0.before : $0.after }
        guard Set(targets.map(\.photoID)).count == targets.count else { throw ChangeError.stalePhoto }
        let verification = Task.detached(priority: .userInitiated) {
            try (expected + targets).map { state in
                let current = try PhotoFileIdentity.read(at: state.identity.url, readsEXIF: false)
                guard current.sha256 == state.identity.sha256 else { throw ChangeError.changedFile }
                return State(photoID: state.photoID, filename: state.filename, identity: current)
            }
        }
        let verified = try await withTaskCancellationHandler {
            try await verification.value
        } onCancel: {
            verification.cancel()
        }
        let verifiedTargets = Array(verified.dropFirst(expected.count))
        try commit(
            expected: Array(verified.prefix(expected.count)), targets: verifiedTargets,
            storage: storage, container: container, beforeSave: beforeSave
        )
        didCommit(verifiedTargets)
        return verifiedTargets
    }

    private static func commit(
        expected: [State], targets: [State], storage: PhotoStorage,
        container: ModelContainer, beforeSave: () throws -> Void
    ) throws {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        do {
            let ids = Set(expected.map(\.photoID))
            let photos = try context.fetch(FetchDescriptor<Photo>(predicate: #Predicate { ids.contains($0.id) }))
            let byID = Dictionary(uniqueKeysWithValues: photos.map { ($0.id, $0) })
            guard photos.count == expected.count else { throw ChangeError.stalePhoto }
            let publication = LibraryMutationPublication.Transaction(photos: photos)
            for (source, target) in zip(expected, targets) {
                guard source.photoID == target.photoID, let photo = byID[source.photoID], !photo.isInTrash,
                    photo.fileURL.standardizedFileURL.path == source.identity.url.standardizedFileURL.path,
                    photo.filename == source.filename,
                    storage.isManagedPhotoFile(source.identity.url),
                    storage.isManagedPhotoFile(target.identity.url)
                else { throw ChangeError.stalePhoto }
                target.publish(to: photo)
            }
            try beforeSave()
            try Task.checkCancellation()
            guard (expected + targets).allSatisfy({ $0.identity.isCurrent(at: $0.identity.url) }) else {
                throw ChangeError.changedFile
            }
            try context.save()
            publication.publish(photos: photos, in: container)
        } catch {
            context.rollback()
            throw error
        }
    }
}
