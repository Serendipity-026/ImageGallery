//
//  ImageGalleryMigrationPlan.swift
//  ImageGallery
//
//  SwiftData migration plan.
//
//  Compatibility policy (2026-11-30): the project is in development and stores
//  written by earlier builds are intentionally unsupported. The plan therefore
//  contains the single shipped schema and no stages; there is no upgrade path to
//  preserve. A store from an older build fails loudly in
//  PersistentStoreBootstrap (critical alert with Reveal/Retry/Quit) and is never
//  deleted, moved, or rewritten automatically.
//
//  When the next schema version is introduced, freeze V8 as a snapshot and add one
//  stage V8 -> V9 per ImageGallerySchemaContract.requiredStepsForNextVersion.
//

import Foundation
import SwiftData

enum ImageGalleryMigrationPlan: SchemaMigrationPlan {
    /// The shipped schema. Earlier versions are intentionally absent.
    static var schemas: [any VersionedSchema.Type] {
        [ImageGallerySchemaV8.self]
    }

    /// No migration stages: there is no supported older store to migrate from.
    static var stages: [MigrationStage] { [] }
}
