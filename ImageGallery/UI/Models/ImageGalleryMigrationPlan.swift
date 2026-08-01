//
//  ImageGalleryMigrationPlan.swift
//  ImageGallery
//
//  SwiftData migration plan.
//
//  Current policy:
//  - V1 -> V2 is lightweight and adds the SmartFolder table.
//  - V1 through V4 are frozen release history; never edit their model list,
//    persistent fields, relationships, indexes, or delete rules in place.
//  - V3 adds a separate PhotoMetadata table without mutating released entities.
//  - V4 adds PhotoAlbumMembership as an additive linking entity.
//

import Foundation
import SwiftData

enum ImageGalleryMigrationPlan: SchemaMigrationPlan {
    /// All schema versions in order.
    static var schemas: [any VersionedSchema.Type] {
        [
            ImageGallerySchemaV1.self,
            ImageGallerySchemaV2.self,
            ImageGallerySchemaV3.self,
            ImageGallerySchemaV4.self
        ]
    }

    /// Migration stages.
    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: ImageGallerySchemaV1.self, toVersion: ImageGallerySchemaV2.self),
            .lightweight(fromVersion: ImageGallerySchemaV2.self, toVersion: ImageGallerySchemaV3.self),
            .lightweight(fromVersion: ImageGallerySchemaV3.self, toVersion: ImageGallerySchemaV4.self)
        ]
    }
}
