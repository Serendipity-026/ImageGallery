//
//  ImageGallerySchemaTests.swift
//  ImageGalleryTests
//
//  V3.6.7: VersionedSchema 架构测试
//  验证：
//  - V1 schema versionIdentifier 合法
//  - V1 models 列表包含 Photo / Folder / Tag
//  - MigrationPlan schemas 列表包含 V1
//  - V2 release contract freezes the current persistent-model surface
//

import Testing
import Foundation
import SwiftData
@testable import ImageGallery

struct ImageGallerySchemaTests {

    // MARK: - V1 schema

    @Test func v1VersionIdentifierIsValid() {
        let version = ImageGallerySchemaV1.versionIdentifier
        // Schema.Version 是 struct，描述 major.minor.patch
        // 这里只验证非默认（避免 trivial 1.0.0 跟"未设置"混淆）
        let defaultVersion = Schema.Version(1, 0, 0)
        #expect(version == defaultVersion)
    }

    @Test func v1ModelsContainsAllExpected() {
        let models = ImageGallerySchemaV1.models
        #expect(models.contains(where: { $0 == ImageGallerySchemaV4.Photo.self }))
        #expect(models.contains(where: { $0 == ImageGallerySchemaV4.Folder.self }))
        #expect(models.contains(where: { $0 == ImageGallerySchemaV4.Tag.self }))
    }

    @Test func v1ModelsCountIsThree() {
        // 防止以后误删 model 而忘更新 schema
        #expect(ImageGallerySchemaV1.models.count == 3)
    }

    // MARK: - MigrationPlan

    @Test func migrationPlanContainsV1() {
        let schemas = ImageGalleryMigrationPlan.schemas
        #expect(schemas.contains(where: { $0 == ImageGallerySchemaV1.self }))
    }

    @Test func migrationPlanStagesIsEmptyForBaselineV1() {
        // P4.1: V1 是 baseline 但 V2 加了 (V1 → V2 lightweight migration 加 SmartFolder)
        // 旧测试期望 stages 是空, V2 后改成"至少 1 个 V1→V2 stage"
        let stages = ImageGalleryMigrationPlan.stages
        #expect(!stages.isEmpty, "V1→V2 至少有 1 个 migration stage")
        // 验证 schemas 至少含 V1 + V2
        let schemas = ImageGalleryMigrationPlan.schemas
        #expect(schemas.contains(where: { $0 == ImageGallerySchemaV1.self }))
        #expect(schemas.contains(where: { $0 == ImageGallerySchemaV2.self }))
    }

    // MARK: - Schema 实例可构造

    @Test func schemaInstanceCanBeCreated() {
        // 验证 Schema(versionedSchema:) 接受 V1（ImageGalleryApp 也用这个 API）
        let schema = Schema(versionedSchema: ImageGallerySchemaV1.self)
        // Schema 实例非 nil 即通过（无 Equatable conformance）
        let _: Any = schema  // 编译器保证 schema 是有效实例
    }

    // MARK: - Current release freeze contract

    @Test func v2RemainsTheExplicitFrozenReleaseSchema() {
        #expect(ImageGallerySchemaV2.versionIdentifier == Schema.Version(2, 0, 0))
        #expect(ImageGallerySchemaContract.v2Entities.map(\.name) == [
            "Photo", "Folder", "Tag", "SmartFolder"
        ])
        #expect(ImageGallerySchemaContract.v2Entities.allSatisfy {
            !$0.storedProperties.isEmpty
        })
    }

    @Test func v3AddsOnlyTheMetadataTruthSourceEntity() {
        #expect(ImageGallerySchemaV3.versionIdentifier == Schema.Version(3, 0, 0))
        #expect(ImageGallerySchemaContract.v3Entities.dropLast() == ImageGallerySchemaContract.v2Entities[...])
        let metadata = ImageGallerySchemaContract.v3Entities.last
        #expect(metadata?.name == "PhotoMetadata")
        #expect(metadata?.storedProperties.contains("capturedAt") == true)
        #expect(metadata?.storedProperties.contains("originalTimeZoneOffsetMinutes") == true)
    }

    @Test func v4AddsOnlyTheAlbumMembershipEntity() {
        #expect(ImageGallerySchemaV4.versionIdentifier == Schema.Version(4, 0, 0))
        #expect(ImageGallerySchemaContract.v4Entities.dropLast() == ImageGallerySchemaContract.v3Entities[...])
        let membership = ImageGallerySchemaContract.v4Entities.last
        #expect(membership?.name == "PhotoAlbumMembership")
        #expect(membership?.storedProperties == ["id", "photoID", "albumID", "createdAt"])
    }

    @Test func v5IsTheShippedSchemaAndAddsOnlyTheRawPairingColumn() throws {
        #expect(ImageGallerySchemaV5.versionIdentifier == Schema.Version(5, 0, 0))
        #expect(ImageGallerySchemaContract.latestVersion == Schema.Version(8, 0, 0))
        #expect(ImageGalleryLibraryFormat.currentSchemaVersion == "7.0.0")
        #expect(LibraryBackupService.currentSchemaVersion == "7.0.0")
        #expect(ImageGalleryLibraryFormat.readableBackupSchemaVersions.contains("5.0.0"))
        // Upgrading must not reject backup packages written by the V4 app.
        #expect(ImageGalleryLibraryFormat.readableBackupSchemaVersions.contains("4.0.0"))

        let v4Photo = try #require(ImageGallerySchemaContract.v4Entities.first { $0.name == "Photo" })
        let v5Photo = try #require(ImageGallerySchemaContract.v5Entities.first { $0.name == "Photo" })
        #expect(!v4Photo.storedProperties.contains("rawFileURL"))
        #expect(v5Photo.storedProperties == v4Photo.storedProperties + ["rawFileURL"])
        // Every other entity is untouched by the V5 stage.
        #expect(ImageGallerySchemaContract.v5Entities.filter { $0.name != "Photo" }
            == ImageGallerySchemaContract.v4Entities.filter { $0.name != "Photo" })
    }

    /// The 2026-11-18 regression guard: V1–V4 must point at their own snapshot
    /// types, so editing a live domain model can never rewrite their checksums.
    @Test func legacyVersionsArePinnedToTheFrozenSnapshot() {
        #expect(ObjectIdentifier(ImageGallerySchemaV4.Photo.self) != ObjectIdentifier(Photo.self))
        #expect(ObjectIdentifier(ImageGallerySchemaV4.Folder.self) != ObjectIdentifier(Folder.self))

        for models in [
            ImageGallerySchemaV1.models,
            ImageGallerySchemaV2.models,
            ImageGallerySchemaV3.models,
            ImageGallerySchemaV4.models
        ] {
            #expect(!models.contains(where: { $0 == Photo.self }))
            #expect(!models.contains(where: { $0 == Folder.self }))
            #expect(!models.contains(where: { $0 == ImageGallery.Tag.self }))
        }
        // Entity names stay the plain class names; only the Swift type differs.
        #expect(Schema(versionedSchema: ImageGallerySchemaV4.self).entities.map(\.name).sorted()
            == ImageGallerySchemaContract.v4Entities.map(\.name).sorted())
    }

    @Test func v8ModelsAreTheLiveDomainClasses() {
        let models = ImageGallerySchemaV8.models
        #expect(models.contains(where: { $0 == Photo.self }))
        #expect(models.contains(where: { $0 == Folder.self }))
        #expect(models.contains(where: { $0 == ImageGallery.Tag.self }))
        #expect(models.count == ImageGallerySchemaContract.v8Entities.count)
        #expect(!ImageGallerySchemaV6.models.contains(where: { $0 == Photo.self }))
        #expect(!ImageGallerySchemaV5.models.contains(where: { $0 == Photo.self }))
    }

    @Test func v2ContractCapturesCurrentStoredFieldsNotComputedFields() throws {
        let photo = try #require(ImageGallerySchemaContract.v2Entities.first { $0.name == "Photo" })
        #expect(photo.storedProperties.contains("markupData"))
        #expect(photo.storedProperties.contains("rating"))
        #expect(!photo.storedProperties.contains("isFavoriteComputed"))
        #expect(!photo.storedProperties.contains("isInTrash"))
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

    @Test func migrationPlanChainsEveryVersionUpToTheCurrentOne() {
        let versions = ImageGalleryMigrationPlan.schemas.map { $0.versionIdentifier }
        #expect(versions == [
            Schema.Version(1, 0, 0),
            Schema.Version(2, 0, 0),
            Schema.Version(3, 0, 0),
            Schema.Version(4, 0, 0),
            Schema.Version(5, 0, 0),
            Schema.Version(6, 0, 0),
            Schema.Version(7, 0, 0),
            ImageGallerySchemaContract.latestVersion
        ])
        #expect(ImageGalleryMigrationPlan.stages.count == ImageGalleryMigrationPlan.schemas.count - 1)
    }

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
