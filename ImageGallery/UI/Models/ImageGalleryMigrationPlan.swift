//
//  ImageGalleryMigrationPlan.swift
//  ImageGallery
//
//  SwiftData migration plan.
//
//  Current policy:
//  - V1 -> V2 is lightweight and adds the SmartFolder table.
//  - V1 and V2 are frozen release history; never edit their model list or
//    persistent fields in place.
//  - A future V3 must use a distinct schema snapshot, one adjacent migration
//    stage, and persistent-store fixture tests before becoming the app default.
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
