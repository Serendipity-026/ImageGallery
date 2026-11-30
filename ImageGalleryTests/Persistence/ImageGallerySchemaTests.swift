//
//  ImageGallerySchemaTests.swift
//  ImageGalleryTests
//
//  Guards the single shipped SwiftData schema (V8) and the schema contract.
//  History V1–V7 was retired on 2026-11-30 together with store compatibility;
//  see docs/design/SCHEMA-COMPATIBILITY-DECISION-2026-11-30.md.
//

import Testing
import Foundation
import SwiftData
@testable import ImageGallery

struct ImageGallerySchemaTests {

    // MARK: - Current schema

    @Test func currentVersionIsV8() {
        #expect(ImageGalleryCurrentSchema.versionIdentifier == Schema.Version(8, 0, 0))
        #expect(ImageGallerySchemaContract.latestVersion == ImageGalleryCurrentSchema.versionIdentifier)
    }

    @Test func currentSchemaOwnsTheLiveDomainModels() {
        let models = ImageGalleryCurrentSchema.models
        #expect(models.contains(where: { $0 == Photo.self }))
        #expect(models.contains(where: { $0 == Folder.self }))
        #expect(models.contains(where: { $0 == ImageGallery.Tag.self }))
        #expect(models.contains(where: { $0 == SmartFolder.self }))
        #expect(models.contains(where: { $0 == PhotoMetadata.self }))
        #expect(models.contains(where: { $0 == PhotoAlbumMembership.self }))
        #expect(models.count == ImageGallerySchemaContract.currentEntities.count)
    }

    @Test func contractEntityNamesMatchTheLiveSchema() {
        let live = Schema(versionedSchema: ImageGalleryCurrentSchema.self)
        #expect(live.entities.map(\.name).sorted()
            == ImageGallerySchemaContract.currentEntities.map(\.name).sorted())
    }

    @Test func contractCapturesStoredFieldsNotComputedFields() throws {
        let photo = try #require(ImageGallerySchemaContract.currentEntities.first { $0.name == "Photo" })
        #expect(photo.storedProperties.contains("markupData"))
        #expect(photo.storedProperties.contains("rating"))
        #expect(photo.storedProperties.contains("rawFileURL"))
        #expect(photo.storedProperties.contains("colorLabel"))
        #expect(photo.storedProperties.contains("sourcePageURL"))
        #expect(photo.storedProperties.contains("sourceImageURL"))
        #expect(!photo.storedProperties.contains("isFavoriteComputed"))
        #expect(!photo.storedProperties.contains("isInTrash"))

        let folder = try #require(ImageGallerySchemaContract.currentEntities.first { $0.name == "Folder" })
        #expect(folder.storedProperties.contains("parentID"))
    }

    // MARK: - Migration plan

    @Test func migrationPlanHasNoLegacyVersionsOrStages() {
        let schemas = ImageGalleryMigrationPlan.schemas
        #expect(schemas.count == 1)
        #expect(schemas.contains(where: { $0 == ImageGallerySchemaV8.self }))
        #expect(ImageGalleryMigrationPlan.stages.isEmpty)
    }

    @Test func migrationPlanCanOpenTheCurrentSchema() throws {
        let schema = Schema(versionedSchema: ImageGalleryCurrentSchema.self)
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: schema,
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: configuration
        )
        let _: Any = container
    }

    // MARK: - Backup compatibility

    @Test func backupFormatTracksTheCurrentSchemaOnly() {
        #expect(ImageGalleryLibraryFormat.currentSchemaVersion == "8.0.0")
        #expect(LibraryBackupService.currentSchemaVersion == "8.0.0")
        #expect(ImageGalleryLibraryFormat.readableBackupSchemaVersions == ["8.0.0"])
        // Development-era packages from retired schemas are not restorable.
        #expect(!ImageGalleryLibraryFormat.readableBackupSchemaVersions.contains("7.0.0"))
    }

    // MARK: - Next version policy

    @Test func nextVersionPolicyRequiresSnapshotAndFixtureCoverage() {
        #expect(ImageGallerySchemaContract.requiredStepsForNextVersion.count == 7)
        #expect(ImageGallerySchemaContract.requiredStepsForNextVersion.contains {
            $0.contains("distinct V9 VersionedSchema")
        })
        #expect(ImageGallerySchemaContract.requiredStepsForNextVersion.contains {
            $0.contains("persistent V8 store fixture")
        })
    }
}
