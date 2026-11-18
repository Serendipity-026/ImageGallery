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
//
//  V1 through V4 are release history. Do not mutate an existing version's
//  model list, fields, relationships, uniqueness, indexes, or delete rules.
//  The next persistent-model change must introduce a distinct V5 snapshot and
//  a tested V4 -> V5 migration.
//
//  ⚠️ 2026-11-18 事故：V1–V4 都引用**同一批顶层模型类**（Photo/Folder/Tag/…），
//  因此给 `Photo` 加一个 `rawFileURL` 会把四个版本的实体哈希**同时**改掉。
//  9 月 2 日写下的库于是与任何一版都对不上，启动即
//  `SwiftDataError.unknownDataStoreSchema`（错误 1），数据打不开。
//  临时处置：`Photo.rawFileURL` 标 `@Transient` 排除出持久化模型，让库恢复可打开。
//  代价是 RAW+JPEG 配对路径不落库（重开应用即丢）。真正的修法是给 V4 建立
//  **冻结的模型快照**（每个版本各自一套同名嵌套类），再以 V5 承载 `rawFileURL`，
//  用 V4 → V5 的轻量迁移补列。在那之前，不要再往 Photo 上加持久化字段。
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

/// V3 adds a separate metadata truth-source table. Keeping metadata out of
/// `Photo` preserves the released V1/V2 Photo entity checksum and relationships.
enum ImageGallerySchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Photo.self as any PersistentModel.Type,
         Folder.self as any PersistentModel.Type,
         Tag.self as any PersistentModel.Type,
         SmartFolder.self as any PersistentModel.Type,
         PhotoMetadata.self as any PersistentModel.Type]
    }
}

/// V4 adds a linking entity rather than changing the frozen `Photo.folder`
/// relation. The legacy relation remains a compatibility hint and is
/// deterministically backfilled into this table at startup.
enum ImageGallerySchemaV4: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(4, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Photo.self as any PersistentModel.Type,
         Folder.self as any PersistentModel.Type,
         Tag.self as any PersistentModel.Type,
         SmartFolder.self as any PersistentModel.Type,
         PhotoMetadata.self as any PersistentModel.Type,
         PhotoAlbumMembership.self as any PersistentModel.Type]
    }
}

/// The reviewable contract for the currently shipped SwiftData schema.
///
/// This is intentionally kept next to `VersionedSchema`: it makes a persistent
/// field change an explicit schema-review event rather than an incidental edit
/// to a domain model. The lists describe stored fields only; computed Swift
/// properties never belong here.
nonisolated enum ImageGallerySchemaContract {
    static let latestVersion = Schema.Version(4, 0, 0)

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

    /// A persistent-property change starts here. It is a deliberately narrow
    /// gate: no migration work should begin by editing V1 or V2 in place.
    static let requiredStepsForNextVersion = [
        "Add a distinct V5 VersionedSchema snapshot without mutating V1 through V4.",
        "Freeze V4 as its own nested model types; V1–V4 currently share top-level classes,",
        "so editing any model silently rewrites every version's entity hash.",
        "Append exactly one migration stage from the previous version.",
        "Add a persistent V4 store fixture created before the V5 model change.",
        "Verify upgrade and downgrade/recovery behavior before release.",
        "Restore Photo.rawFileURL as a real stored property in V5 (it is @Transient today)."
    ]
}
