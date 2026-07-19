//
//  ImageGallerySchema.swift
//  ImageGallery
//
//  SwiftData versioned schema definitions.
//
//  - V1 = baseline (Photo / Folder / Tag)
//  - V2 = adds SmartFolder for user-defined smart folders
//
//  V1 and V2 are release history. Do not mutate either version's model list or
//  persist new fields into its runtime models. The next persistent-model change
//  must introduce a distinct V3 snapshot and a tested V2 -> V3 migration.
//

import Foundation
import SwiftData

/// V1 schema: baseline Photo, Folder, and Tag models.
enum ImageGallerySchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Photo.self as any PersistentModel.Type,
         Folder.self as any PersistentModel.Type,
         Tag.self as any PersistentModel.Type]
    }
}

/// V2 schema adds SmartFolder via lightweight migration.
enum ImageGallerySchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Photo.self as any PersistentModel.Type,
         Folder.self as any PersistentModel.Type,
         Tag.self as any PersistentModel.Type,
         SmartFolder.self as any PersistentModel.Type]
    }
}

/// The reviewable contract for the currently shipped SwiftData schema.
///
/// This is intentionally kept next to `VersionedSchema`: it makes a persistent
/// field change an explicit schema-review event rather than an incidental edit
/// to a domain model. The lists describe stored fields only; computed Swift
/// properties never belong here.
enum ImageGallerySchemaContract {
    static let latestVersion = Schema.Version(2, 0, 0)

    struct Entity: Equatable, Sendable {
        let name: String
        let storedProperties: [String]
    }

    static let v2Entities: [Entity] = [
        Entity(
            name: "Photo",
            storedProperties: [
                "id", "filename", "fileURL", "importedAt", "fileSize", "width", "height",
                "isFavorite", "note", "folder", "tags", "fileHash", "sortOrder", "rating",
                "trashedAt", "markupData"
            ]
        ),
        Entity(
            name: "Folder",
            storedProperties: ["id", "name", "createdAt", "icon", "order", "photos"]
        ),
        Entity(
            name: "Tag",
            storedProperties: ["id", "name", "colorHex", "createdAt", "order", "photos"]
        ),
        Entity(
            name: "SmartFolder",
            storedProperties: ["id", "name", "iconName", "filterData", "order", "createdAt"]
        )
    ]

    /// A persistent-property change starts here. It is a deliberately narrow
    /// gate: no migration work should begin by editing V1 or V2 in place.
    static let requiredStepsForNextVersion = [
        "Add a distinct VersionedSchema snapshot for the new version.",
        "Append exactly one migration stage from the previous version.",
        "Add persistent-store migration fixtures for data and relationships.",
        "Verify upgrade and downgrade/recovery behavior before release."
    ]
}
