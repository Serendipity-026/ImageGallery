//
//  ImageGalleryMigrationPlan.swift
//  ImageGallery
//
//  V3.6.7 NEW: SwiftData 显式 SchemaMigrationPlan。
//  P4.1: V1 → V2 加 SmartFolder 表 (lightweight).
//
//  V6.75 设计变更: 不开 V3 schema. Photo.isFavorite 改 computed, 但 V2 schema 仍描述老字段集.
//    决策: SwiftData 容忍 runtime Photo 字段集与 V2 schema 不同, 多余 isFavorite 列忽略
//
//  V6.95.16.10: V6.94.1 加的 V3 schema 删了 (Duplicate version checksums detected 错误)
//    Photo.markupData 字段 (V6.94.1 加的) 保留 — SwiftData 容忍 runtime 多余字段
//

import Foundation
import SwiftData

enum ImageGalleryMigrationPlan: SchemaMigrationPlan {
    /// 所有 schema 版本（按版本顺序）
    ///   V6.95.16.10: 删 ImageGallerySchemaV3 (V6.94.1 加的, 设计不完整)
    ///     V3 schema 引用顶层 Photo class — SwiftData macro 不知道 V1/V2/V3 各自的字段集
    ///     运行时 "Duplicate version checksums detected" 错误
    ///     修法: 保留 V2 schema, Photo.markupData 字段 (V6.94.1 加的) 走 V2 schema 自动迁移
    ///     跟 V6.75 决策一致: SwiftData 容忍 runtime Photo 字段集 ≠ V2 schema 字段集
    static var schemas: [any VersionedSchema.Type] {
        [ImageGallerySchemaV1.self, ImageGallerySchemaV2.self]
    }

    /// 迁移阶段列表
    /// - V1 → V2: lightweight (新增 SmartFolder 表, SwiftData 自动建表)
    ///   V6.95.16.10: 删 V2 → V3 stage (V3 schema 删了, 走 V2 schema)
    ///   V6.68/V6.75 教训: 只用 lightweight migration, 不要 custom stage (闭包在 SQLite store 跑有 abort 风险)
    static var stages: [MigrationStage] {
        [
            // V1 → V2: lightweight
            .lightweight(fromVersion: ImageGallerySchemaV1.self, toVersion: ImageGallerySchemaV2.self)
        ]
    }
}