//
//  ImageGallerySchema.swift
//  ImageGallery
//
//  SwiftData versioned schema definitions.
//
//  - V1 = baseline (Photo / Folder / Tag)
//  - V2 = adds SmartFolder for user-defined smart folders
//  - V3 = adds PhotoMetadata without mutating the released Photo entity
//  - V4 = adds additive PhotoAlbumMembership records
//  - V5 = restores Photo.rawFileURL as a real column (RAW+JPEG pairing)
//  - V6 = adds Photo.colorLabel
//  - V7 = adds webpage and image source URLs
//  - V8 = adds project parent identifiers
//
//  Note: favorite fields were removed from all snapshots; existing stores are unsupported.
//  Every version owns a *snapshot* of its model classes. V1–V4 use the frozen
//  copies nested in `ImageGallerySchemaV4`; V5 has its own frozen snapshot;
//  V6 and V7 have frozen snapshots; V8 uses the live top-level domain
//  models. A persistent-model change therefore has to introduce a new snapshot
//  instead of silently rewriting old ones.
//
//  ⚠️ 2026-11-18 事故：在这之前 V1–V4 都引用**同一批顶层模型类**，给 `Photo`
//  加一个 `rawFileURL` 就把四个版本的实体哈希**同时**改掉，9 月 2 日写下的库
//  与任何一版都对不上，启动即 `SwiftDataError.unknownDataStoreSchema`。
//  V5 与冻结快照就是这次事故的修复：V1–V4 从此不再能被新字段波及。
//

import Foundation
import SwiftData

/// V1 schema: baseline Photo, Folder, and Tag models.
///
/// V1 never had a snapshot of its own; it was released against the same
/// physical model set as V2–V4. It therefore reuses the frozen V4 classes,
/// which reproduces the exact checksum a real V1 store was written with.
enum ImageGallerySchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [ImageGallerySchemaV4.Photo.self as any PersistentModel.Type,
         ImageGallerySchemaV4.Folder.self as any PersistentModel.Type,
         ImageGallerySchemaV4.Tag.self as any PersistentModel.Type]
    }
}

/// V2 schema adds SmartFolder via lightweight migration.
enum ImageGallerySchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [ImageGallerySchemaV4.Photo.self as any PersistentModel.Type,
         ImageGallerySchemaV4.Folder.self as any PersistentModel.Type,
         ImageGallerySchemaV4.Tag.self as any PersistentModel.Type,
         ImageGallerySchemaV4.SmartFolder.self as any PersistentModel.Type]
    }
}

/// V3 adds a separate metadata truth-source table. Keeping metadata out of
/// `Photo` preserves the released V1/V2 Photo entity checksum and relationships.
enum ImageGallerySchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [ImageGallerySchemaV4.Photo.self as any PersistentModel.Type,
         ImageGallerySchemaV4.Folder.self as any PersistentModel.Type,
         ImageGallerySchemaV4.Tag.self as any PersistentModel.Type,
         ImageGallerySchemaV4.SmartFolder.self as any PersistentModel.Type,
         ImageGallerySchemaV4.PhotoMetadata.self as any PersistentModel.Type]
    }
}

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

    static let v2Entities: [Entity] = [
        Entity(
            name: "Photo",
            storedProperties: [
                "id", "filename", "fileURL", "importedAt", "fileSize", "width", "height",
                "note", "folder", "tags", "fileHash", "sortOrder", "rating",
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

    static let v3Entities: [Entity] = v2Entities + [
        Entity(
            name: "PhotoMetadata",
            storedProperties: [
                "photoID", "capturedAt", "captureDateSourceRawValue", "fileCreatedAt",
                "originalTimeZoneOffsetMinutes", "originalDateTimeText", "camera", "lens",
                "focalLengthMM", "apertureFNumber", "exposureSeconds", "iso", "updatedAt"
            ]
        )
    ]

    static let v4Entities: [Entity] = v3Entities + [
        Entity(
            name: "PhotoAlbumMembership",
            storedProperties: ["id", "photoID", "albumID", "createdAt"]
        )
    ]

    /// V5 differs from V4 by exactly one additive nullable column.
    static let v5Entities: [Entity] = v4Entities.map { entity in
        guard entity.name == "Photo" else { return entity }
        return Entity(
            name: entity.name,
            storedProperties: entity.storedProperties + ["rawFileURL"]
        )
    }

    static let v6Entities: [Entity] = v5Entities.map { entity in
        guard entity.name == "Photo" else { return entity }
        return Entity(name: entity.name, storedProperties: entity.storedProperties + ["colorLabel"])
    }

    static let v7Entities: [Entity] = v6Entities.map { entity in
        guard entity.name == "Photo" else { return entity }
        return Entity(name: entity.name, storedProperties: entity.storedProperties + ["sourcePageURL", "sourceImageURL"])
    }


    static let v8Entities: [Entity] = v7Entities.map { entity in
        guard entity.name == "Folder" else { return entity }
        return Entity(name: entity.name, storedProperties: entity.storedProperties + ["parentID"])
    }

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
