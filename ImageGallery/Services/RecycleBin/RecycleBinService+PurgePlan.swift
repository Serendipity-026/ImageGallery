//
//  RecycleBinService+PurgePlan.swift
//  ImageGallery
//
//  Pure data loading and failure recovery for the permanent-deletion
//  transaction. Kept separate so RecycleBinService.swift stays within the
//  file-size budget and each phase can be reviewed on its own.
//

import Foundation
import SwiftData
import os

extension RecycleBinService {
    struct DeletionPlan {
        let photos: [Photo]
        let metadata: [PhotoMetadata]
        let memberships: [PhotoAlbumMembership]
        let candidates: [PermanentDeletionFileTransaction.Candidate]
    }

    /// Loads selected records and their file candidates in an isolated context.
    /// Returns nil when a restore invalidated the cutoff before staging; throws
    /// on fetch errors so callers report them as preflight failures.
    func loadDeletionPlan(
        selectedIDs: Set<UUID>,
        cutoff: Date?,
        in deletionContext: ModelContext,
        container: ModelContainer
    ) throws -> DeletionPlan? {
        let selectedPhotoIDs = Array(selectedIDs)
        let storedPhotos = try deletionContext.fetch(
            FetchDescriptor<Photo>(
                predicate: #Predicate { selectedPhotoIDs.contains($0.id) }
            ))
        if let cutoff, Self.itemsEligibleForPurge(among: storedPhotos, cutoffDate: cutoff).count != storedPhotos.count {
            return nil
        }
        let storedMetadata: [PhotoMetadata]
        if container.schema.entities.contains(where: { $0.name == "PhotoMetadata" }) {
            storedMetadata = try deletionContext.fetch(
                FetchDescriptor<PhotoMetadata>(
                    predicate: #Predicate { selectedPhotoIDs.contains($0.photoID) }
                ))
        } else {
            // Compatibility for focused legacy-schema tests and V1/V2 tools.
            storedMetadata = []
        }
        let storedMemberships: [PhotoAlbumMembership]
        if container.schema.entities.contains(where: { $0.name == "PhotoAlbumMembership" }) {
            storedMemberships = try deletionContext.fetch(
                FetchDescriptor<PhotoAlbumMembership>(
                    predicate: #Predicate { selectedPhotoIDs.contains($0.photoID) }
                ))
        } else {
            storedMemberships = []
        }
        var stagedPaths = Set<String>()
        let candidates = storedPhotos.flatMap { photo in
            var photoCandidates: [PermanentDeletionFileTransaction.Candidate] = []
            let managedFileURLs = [photo.fileURL] + (photo.rawFileURL.map { [$0] } ?? [])
            for fileURL in managedFileURLs {
                let path = PhotoFileReferenceIndex.path(for: fileURL)
                guard stagedPaths.insert(path).inserted else { continue }
                photoCandidates.append(
                    PermanentDeletionFileTransaction.Candidate(photoID: photo.id, originalURL: fileURL)
                )
            }
            return photoCandidates
        }
        return DeletionPlan(
            photos: storedPhotos, metadata: storedMetadata, memberships: storedMemberships, candidates: candidates)
    }

    /// Restores staged files after a save failure and reports every recovery
    /// error; the journal stays on disk whenever a restore failed.
    func handlePurgeSaveFailure(
        _ error: Error,
        stagedTransaction: PermanentDeletionFileTransaction,
        storage: PhotoStorage,
        onError: (Error) -> Void
    ) async {
        let recoveryErrors = await Task.detached(priority: .userInitiated) {
            stagedTransaction.restoreFiles(storage: storage)
        }.value
        Logger.swiftData.error(
            "Permanent deletion transaction failed during save: \(error.localizedDescription, privacy: .private)"
        )
        onError(error)
        for recoveryError in recoveryErrors {
            Logger.swiftData.fault(
                "Permanent deletion recovery failed; staged file requires recovery: \(recoveryError.localizedDescription, privacy: .private)"
            )
            onError(recoveryError)
        }
        if recoveryErrors.isEmpty {
            await Task.detached(priority: .utility) {
                do {
                    try stagedTransaction.completeJournal()
                } catch {
                    Logger.swiftData.fault(
                        "Failed to delete the recovery journal after rolling back a failed permanent deletion; startup recovery will handle it: \(error.localizedDescription, privacy: .private)"
                    )
                }
            }.value
        }
    }

}
