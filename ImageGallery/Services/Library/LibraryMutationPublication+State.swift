//
//  LibraryMutationPublication+State.swift
//  ImageGallery
//
//  Value snapshots used by LibraryMutationPublication to publish committed changes.
//

import Foundation
import SwiftData

extension LibraryMutationPublication {
    struct Endpoint: Equatable {
        let id: UUID
        let modelID: PersistentIdentifier
        init(_ folder: Folder) {
            id = folder.id
            modelID = folder.persistentModelID
        }
        init(_ tag: Tag) {
            id = tag.id
            modelID = tag.persistentModelID
        }
    }

    struct FileState: Equatable {
        let url: URL
        let filename: String
        let hash: String?
        let size: Int64
        let width: Int
        let height: Int
        init(_ photo: Photo) {
            url = photo.fileURL
            filename = photo.filename
            hash = photo.fileHash
            size = photo.fileSize
            width = photo.width
            height = photo.height
        }
        func apply(to photo: Photo) {
            photo.fileURL = url
            photo.filename = filename
            photo.fileHash = hash
            photo.fileSize = size
            photo.width = width
            photo.height = height
        }
    }

    struct PhotoState: Equatable {
        let id: UUID
        let modelID: PersistentIdentifier
        let file: FileState
        let folder: Endpoint?
        let tags: [Endpoint]
        let note: String
        let rating: Int
        let trashedAt: Date?
        let importedAt: Date
        let sortOrder: Int
        let markup: Data?

        init(_ photo: Photo) {
            id = photo.id
            modelID = photo.persistentModelID
            file = FileState(photo)
            folder = photo.folder.map(Endpoint.init)
            // Tag membership is a set, not a user-editable relationship order.
            tags = photo.tags.map(Endpoint.init).sorted { $0.id.uuidString < $1.id.uuidString }
            note = photo.note
            rating = photo.rating
            trashedAt = photo.trashedAt
            importedAt = photo.importedAt
            sortOrder = photo.sortOrder
            markup = photo.markupData
        }

        func apply(from old: Self?, to photo: Photo, in context: ModelContext) {
            // A committed file version is an indivisible identity. Other file
            // edits must use expected-URL/version checks before committing.
            if old?.file != file { file.apply(to: photo) }
            if old?.folder != folder {
                let current = photo.folder.map(Endpoint.init)
                if old == nil || current == old?.folder {
                    photo.folder = folder.flatMap { context.model(for: $0.modelID) as? Folder }
                }
            }
            if old?.trashedAt != trashedAt { photo.trashedAt = trashedAt }
            if let old { applyScalars(from: old, to: photo) }
            let previous = Set(old?.tags.map(\.id) ?? [])
            guard previous != Set(tags.map(\.id)) else { return }
            photo.tags = resolvedTags(previous: previous, in: context, existing: photo.tags)
        }

        /// Applies scalar edits that the receiver has not changed since the
        /// publication baseline, so local window drafts remain untouched.
        private func applyScalars(from old: Self, to photo: Photo) {
            if note != old.note && photo.note == old.note { photo.note = note }
            if rating != old.rating && photo.rating == old.rating { photo.rating = rating }
            if importedAt != old.importedAt && photo.importedAt == old.importedAt { photo.importedAt = importedAt }
            if sortOrder != old.sortOrder && photo.sortOrder == old.sortOrder { photo.sortOrder = sortOrder }
            if markup != old.markup && photo.markupData == old.markup { photo.markupData = markup }
        }

        /// Resolves the desired tag set while preserving edits made locally
        /// since the publication baseline was captured.
        private func resolvedTags(previous: Set<UUID>, in context: ModelContext, existing: [Tag]) -> [Tag] {
            let next = Set(tags.map(\.id))
            let local = Set(existing.map(\.id))
            let locallyAdded = local.subtracting(previous)
            let locallyRemoved = previous.subtracting(local)
            let desired = local.union(next.subtracting(previous).subtracting(locallyRemoved))
                .subtracting(previous.subtracting(next).subtracting(locallyAdded))
            var resolved = existing.filter { desired.contains($0.id) }
            for endpoint in tags
            where desired.contains(endpoint.id) && !resolved.contains(where: { $0.id == endpoint.id }) {
                if let tag = context.model(for: endpoint.modelID) as? Tag { resolved.append(tag) }
            }
            return resolved
        }
    }

    struct MetadataState: Equatable {
        let photoID: UUID
        let modelID: PersistentIdentifier
        let date: Date
        let source: String
        let created: Date?
        let offset: Int?
        let originalText: String?
        let camera: String?
        let lens: String?
        let focal: Double?
        let aperture: Double?
        let exposure: Double?
        let iso: Int?
        let updated: Date
        init(_ record: PhotoMetadata) {
            photoID = record.photoID
            modelID = record.persistentModelID
            date = record.capturedAt
            source = record.captureDateSourceRawValue
            created = record.fileCreatedAt
            offset = record.originalTimeZoneOffsetMinutes
            originalText = record.originalDateTimeText
            camera = record.camera
            lens = record.lens
            focal = record.focalLengthMM
            aperture = record.apertureFNumber
            exposure = record.exposureSeconds
            iso = record.iso
            updated = record.updatedAt
        }
        func apply(from old: Self?, to record: PhotoMetadata) {
            applyCaptureDate(from: old, to: record)
            if old?.created != created { record.fileCreatedAt = created }
            if old?.offset != offset { record.originalTimeZoneOffsetMinutes = offset }
            if old?.originalText != originalText { record.originalDateTimeText = originalText }
            if old?.camera != camera { record.camera = camera }
            if old?.lens != lens { record.lens = lens }
            if old?.focal != focal { record.focalLengthMM = focal }
            if old?.aperture != aperture { record.apertureFNumber = aperture }
            if old?.exposure != exposure { record.exposureSeconds = exposure }
            if old?.iso != iso { record.iso = iso }
            if old == nil || record.updatedAt == old?.updated { record.updatedAt = updated }
        }

        private func applyCaptureDate(from old: Self?, to record: PhotoMetadata) {
            let dateChanged = date != old?.date || source != old?.source
            let recordMatchesBaseline =
                record.capturedAt == old?.date && record.captureDateSourceRawValue == old?.source
            if old == nil || (dateChanged && recordMatchesBaseline) {
                record.capturedAt = date
                record.captureDateSourceRawValue = source
            }
        }
    }

    struct MembershipState: Equatable {
        let id: String
        let modelID: PersistentIdentifier
        let photoID: UUID
        let albumID: UUID
        let createdAt: Date
        init(_ membership: PhotoAlbumMembership) {
            id = membership.id
            modelID = membership.persistentModelID
            photoID = membership.photoID
            albumID = membership.albumID
            createdAt = membership.createdAt
        }
    }
}
