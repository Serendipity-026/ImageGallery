//
//  ImageGalleryMigrationPlan.swift
//  ImageGallery
//
//  SwiftData migration plan.
//
//  Current policy:
//  - V1 -> V2 is lightweight and adds the SmartFolder table.
//  - V2 remains the latest schema. Runtime-only Photo fields can exist outside
//    the versioned schema; SwiftData ignores older unused columns.
//  - Avoid custom migration stages unless profiling proves they are safe with
//    production SQLite stores.
//

import Foundation
import SwiftData

enum ImageGalleryMigrationPlan: SchemaMigrationPlan {
    /// All schema versions in order.
    static var schemas: [any VersionedSchema.Type] {
        [ImageGallerySchemaV1.self, ImageGallerySchemaV2.self]
    }

    /// Migration stages.
    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: ImageGallerySchemaV1.self, toVersion: ImageGallerySchemaV2.self)
        ]
    }
}
