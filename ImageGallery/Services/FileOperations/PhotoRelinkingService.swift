//
//  PhotoRelinkingService.swift
//  ImageGallery
//
//  Relinks missing photo files to user-chosen replacements in a journaled transaction.
//

import Foundation
import SwiftData
import os

/// Owns the copied replacement until its database transaction has committed.
/// Failure cannot dirty the window context or silently lose the orphan journal.
@MainActor
enum PhotoRelinkingService {
    enum ChangeError: LocalizedError {
        case stalePhoto, changedFile, incompatibleType

        var errorDescription: String? {
            switch self {
            case .stalePhoto: "图库记录已更改或原文件已恢复，请检查后再试。"
            case .changedFile: "文件在操作期间发生变化，请重新选择。"
            case .incompatibleType: "所选文件类型与原文件不符，请重新选择。"
            }
        }
    }

    // Preserve the viewer and document format while allowing equivalent
    // extensions such as .md/.markdown and different image encodings.
    nonisolated static func acceptsReplacement(for original: URL, candidate: URL) -> Bool {
        let kind = LibraryMediaKind.viewerKind(for: original)
        guard LibraryMediaKind.candidate(for: candidate) == kind else { return false }
        if kind != .document { return true }
        return DocumentFormat.allCases.contains { $0.matches(original) && $0.matches(candidate) }
    }

    struct Result {
        let photoID: UUID
        let filename: String
        let identity: PhotoFileIdentity
        let metadata: PhotoMetadataSnapshot

        func publish(to photo: Photo) {
            guard photo.id == photoID else { return }
            photo.fileURL = identity.url
            photo.filename = filename
            photo.fileHash = identity.sha256
            photo.fileSize = identity.byteCount
            photo.width = identity.width
            photo.height = identity.height
        }
    }

    static func replace(
        photoID: UUID,
        expectedURL: URL,
        sourceURL: URL,
        /// Validates the replacement and returns the extension implied by its
        /// bytes (nil keeps the source name). Images and other media use
        /// different validators, so the caller owns the dispatch.
        validate: @escaping @Sendable (URL) async throws -> String?,
        storage: PhotoStorage,
        container: ModelContainer,
        preferredTimeSource: DefaultTimeSource,
        readsEXIF: Bool,
        beforeSave: () throws -> Void = {},
        didCommit: (Result) -> Void = { _ in }
    ) async throws -> Result {
        let validation = Task.detached(priority: .userInitiated) {
            let accessed = sourceURL.startAccessingSecurityScopedResource()
            defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }
            try Task.checkCancellation()
            return try await validate(sourceURL)
        }
        let canonicalExtension = try await withTaskCancellationHandler {
            try await validation.value
        } onCancel: {
            validation.cancel()
        }
        let filename: String
        if let canonicalExtension, !canonicalExtension.isEmpty {
            filename =
                sourceURL.deletingPathExtension().lastPathComponent
                + "." + canonicalExtension.lowercased()
        } else {
            filename = sourceURL.lastPathComponent
        }
        let validatedURL = sourceURL.deletingLastPathComponent().appendingPathComponent(filename)
        guard acceptsReplacement(for: expectedURL, candidate: validatedURL) else {
            throw ChangeError.incompatibleType
        }
        // Book the journaled destination only after the final name is known.
        let destination = try storage.makeImportDestination(
            for: sourceURL, filenameExtension: canonicalExtension
        )
        let journal = try ImportOperationJournal(storage: storage)
        do {
            try await journal.recordPlannedDestination(destination)
            let preparation = Task.detached(priority: .userInitiated) {
                let accessed = sourceURL.startAccessingSecurityScopedResource()
                defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }
                try Task.checkCancellation()
                try storage.copyImportFile(from: sourceURL, to: destination)
                return try PhotoFileIdentity.read(at: destination, readsEXIF: readsEXIF)
            }
            let identity = try await withTaskCancellationHandler {
                try await preparation.value
            } onCancel: {
                preparation.cancel()
            }
            try Task.checkCancellation()
            let result = try commit(
                photoID: photoID, expectedURL: expectedURL, identity: identity,
                filename: filename, storage: storage,
                container: container, preferredTimeSource: preferredTimeSource,
                readsEXIF: readsEXIF, beforeSave: beforeSave
            )
            // Publish before awaiting journal cleanup. A window with unrelated
            // dirty fields must not save its stale file fields in that gap.
            didCommit(result)
            // A failed journal removal after commit is not a failed relink:
            // startup will find the persisted Photo and retain its original.
            do { try await journal.complete() } catch {
                Logger.app.error(
                    "Retained recovery journal after relinking the original: \(error.localizedDescription, privacy: .private)"
                )
            }
            return result
        } catch {
            // Remove the journal only after compensation succeeds. A backup
            // may temporarily prevent deletion; keep its durable retry record.
            do {
                if FileManager.default.fileExists(atPath: destination.path) {
                    let cleanupContext = ModelContext(container)
                    let references = try PhotoFileReferenceIndex.paths(in: cleanupContext)
                    guard !references.contains(PhotoFileReferenceIndex.path(for: destination)) else {
                        throw ChangeError.stalePhoto
                    }
                    try storage.delete(photoURL: destination)
                }
                try await journal.complete()
            } catch {
                Logger.app.error(
                    "Retained copy recovery journal after relinking failed: \(error.localizedDescription, privacy: .private)"
                )
            }
            throw error
        }
    }

    private static func commit(
        photoID: UUID, expectedURL: URL, identity: PhotoFileIdentity,
        filename: String, storage: PhotoStorage, container: ModelContainer,
        preferredTimeSource: DefaultTimeSource, readsEXIF: Bool,
        beforeSave: () throws -> Void
    ) throws -> Result {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        do {
            guard
                let photo = try context.fetch(
                    FetchDescriptor<Photo>(
                        predicate: #Predicate { $0.id == photoID }
                    )
                ).first,
                photo.fileURL.standardizedFileURL.path == expectedURL.standardizedFileURL.path,
                !FileManager.default.isReadableFile(atPath: expectedURL.path)
            else {
                throw ChangeError.stalePhoto
            }
            let existing = try context.fetch(
                FetchDescriptor<PhotoMetadata>(
                    predicate: #Predicate { $0.photoID == photoID }
                )
            ).first
            let publication = LibraryMutationPublication.Transaction(
                photos: [photo], metadata: existing.map { [$0] } ?? []
            )
            let draft = PhotoMetadataResolver.resolve(
                exif: identity.exif, fileCreatedAt: identity.fileCreatedAt,
                importedAt: photo.importedAt, preferredSource: preferredTimeSource,
                readsEXIF: readsEXIF
            )
            let metadata = updateMetadata(existing, draft: draft, photoID: photoID, in: context)
            let result = Result(
                photoID: photoID, filename: filename, identity: identity,
                metadata: PhotoMetadataSnapshot(metadata: metadata)
            )
            result.publish(to: photo)
            try beforeSave()
            try Task.checkCancellation()
            guard identity.isCurrent(at: identity.url), storage.isManagedPhotoFile(identity.url),
                !FileManager.default.isReadableFile(atPath: expectedURL.path)
            else {
                throw ChangeError.changedFile
            }
            try context.save()
            publication.publish(photos: [photo], metadata: [metadata], in: container)
            return result
        } catch {
            context.rollback()
            throw error
        }
    }

    /// Inserts or updates the metadata row from the replacement's resolved
    /// draft, keeping an explicit user-edited capture date intact.
    private static func updateMetadata(
        _ existing: PhotoMetadata?, draft: PhotoMetadataDraft, photoID: UUID, in context: ModelContext
    ) -> PhotoMetadata {
        let metadata =
            existing
            ?? PhotoMetadata(
                photoID: photoID, capturedAt: draft.capturedAt,
                captureDateSource: draft.captureDateSource
            )
        if existing == nil { context.insert(metadata) }
        if metadata.captureDateSource != .userEdited {
            metadata.capturedAt = draft.capturedAt
            metadata.captureDateSource = draft.captureDateSource
        }
        metadata.fileCreatedAt = draft.fileCreatedAt
        metadata.originalTimeZoneOffsetMinutes = draft.originalTimeZoneOffsetMinutes
        metadata.originalDateTimeText = draft.originalDateTimeText
        metadata.camera = draft.camera
        metadata.lens = draft.lens
        metadata.focalLengthMM = draft.focalLengthMM
        metadata.apertureFNumber = draft.apertureFNumber
        metadata.exposureSeconds = draft.exposureSeconds
        metadata.iso = draft.iso
        metadata.updatedAt = .now
        return metadata
    }
}
