//
//  ImageGallerySchema.swift
//  ImageGallery
//
//  SwiftData versioned schema.
//
//  Current policy (2026-11-30, see docs/design/SCHEMA-COMPATIBILITY-DECISION-2026-11-30.md):
//  - The app ships a single versioned schema, `ImageGallerySchemaV8`, bound to the
//    live domain models. It is the only schema the app opens, writes, or backs up.
//  - Stores written by earlier development builds are intentionally unsupported.
//    Opening one fails loudly (PersistentStoreBootstrap shows a critical alert with
//    Reveal/Retry/Quit) and never deletes, moves, or rewrites the store.
//  - History V1–V7 has been removed rather than kept as unreachable snapshots: with
//    no supported upgrade path they were dead code that still had to be reviewed on
//    every model change.
//
//  A persistent-model change still starts by freezing the current schema as its own
//  snapshot; see `ImageGallerySchemaContract.requiredStepsForNextVersion`.
//

import Foundation
import SwiftData

/// The schema the app opens, writes, and validates backups against.
///
/// Call sites should use this alias instead of naming a version directly, so a
/// future bump touches the schema files and tests only.
enum ImageGallerySchemaV8: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(8, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [Photo.self, Folder.self, Tag.self, SmartFolder.self, PhotoMetadata.self, PhotoAlbumMembership.self]
    }
}

typealias ImageGalleryCurrentSchema = ImageGallerySchemaV8

/// The reviewable contract for the currently shipped SwiftData schema.
///
/// This is intentionally kept next to `VersionedSchema`: it makes a persistent
/// field change an explicit schema-review event rather than an incidental edit
/// to a domain model. The lists describe stored fields only; computed Swift
/// properties never belong here.
nonisolated enum ImageGallerySchemaContract {
    static let latestVersion = Schema.Version(8, 0, 0)

    struct Entity: Equatable, Sendable {
        let name: String
        let storedProperties: [String]
    }

    static let currentEntities: [Entity] = [
        Entity(
            name: "Photo",
            storedProperties: [
                "id", "filename", "fileURL", "importedAt", "fileSize", "width", "height",
                "note", "folder", "tags", "fileHash", "sortOrder", "rating",
                "trashedAt", "markupData", "rawFileURL", "colorLabel",
                "sourcePageURL", "sourceImageURL"
            ]
        ),
        Entity(
            name: "Folder",
            storedProperties: ["id", "name", "createdAt", "parentID", "icon", "order", "photos"]
        ),
        Entity(
            name: "Tag",
            storedProperties: ["id", "name", "colorHex", "createdAt", "order", "photos"]
        ),
        Entity(
            name: "SmartFolder",
            storedProperties: ["id", "name", "iconName", "filterData", "order", "createdAt"]
        ),
        Entity(
            name: "PhotoMetadata",
            storedProperties: [
                "photoID", "capturedAt", "captureDateSourceRawValue", "fileCreatedAt",
                "originalTimeZoneOffsetMinutes", "originalDateTimeText", "camera", "lens",
                "focalLengthMM", "apertureFNumber", "exposureSeconds", "iso", "updatedAt"
            ]
        ),
        Entity(
            name: "PhotoAlbumMembership",
            storedProperties: ["id", "photoID", "albumID", "createdAt"]
        )
    ]

    /// A persistent-property change starts by freezing the current schema.
    static let requiredStepsForNextVersion = [
        "Freeze V8 as its own nested model snapshot before editing any domain model.",
        "Preserve the released V8 entity checksums.",
        "Add a distinct V9 VersionedSchema on top of the frozen V8 snapshot.",
        "Append exactly one migration stage from V8.",
        "Add a persistent V8 store fixture created before the V9 model change.",
        "Verify upgrade and downgrade/recovery behavior before release.",
        "Update backup compatibility and schema contracts."
    ]
}
