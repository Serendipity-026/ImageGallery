//
//  ImageGallerySchema.swift
//  ImageGallery
//
//  V3.6.7 NEW: 显式 SwiftData VersionedSchema。
//
//  设计：
//  - V1 = baseline (Photo / Folder / Tag)
//  - V2 (P4.1): 加 SmartFolder — 用户自定义智能文件夹
//
//  V6.75 设计变更: Photo.isFavorite 改 computed (rating >= 5), 不开 V3 schema
//    V6.68 试过 V3 + EXIF 字段 (lightweight), 触发 test runner crash
//    V6.75 试过 custom stage V2 → V3, 同样触发 production init crash (custom migration
//      闭包在 SQLite store 跑有 abort 风险, 跟 V6.68 同源)
//    决策: 保留 V2 schema, runtime Photo 改 computed — SwiftData 容忍 runtime Photo 字段集
//      ≠ V2 schema 字段集 (多余列忽略, 缺字段自动迁移). 老 V2 store 多余 isFavorite 列
//      永久保留 (无副作用, 只占存储), runtime 不写不读
//
//  V6.95.16.10 (V-5 P0 hotfix): 删 V3 schema (V6.94.1 加的, 设计不完整)
//    根因: V6.94.1 (V-4 P0 #3 Markup PencilKit) 加 V3 schema 描述 markupData 字段
//      但 schema.static var models 引用顶层 Photo (非 nested V3.Photo),
//      SwiftData macro 生成 3 个 schema 的 versionChecksum 完全一样
//    运行时错误: Thread 1: "Duplicate version checksums detected."
//    修法: 删 V3 schema + V2→V3 migration stage, ImageGalleryApp 改用 V2
//      保留 Photo.markupData: Data? 字段 (V6.94.1 加的, runtime 用 MarkupService.compose 调)
//      SwiftData 容忍 runtime Photo 字段集 ≠ V2 schema 字段集 (多余列忽略, 跟 V6.75 同源决策)
//
//
//

import Foundation
import SwiftData

/// V1 schema: baseline (V3.6.7)
enum ImageGallerySchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    // V6.248 A.25 hotfix: Swift 6 mode 显式 as any PersistentModel.Type
    //   之前 [Photo.self, Folder.self, Tag.self] 在 Swift 6 mode 下报 'cannot convert value of type Photo.Type to expected element type any PersistentModel.Type'
    //   Photo/Folder/Tag 是具体 @Model class, 没标 any protocol 转换编译器不自动推
    //   显式 as any PersistentModel.Type 让 Swift 6 type-checker 满意
    static var models: [any PersistentModel.Type] {
        [Photo.self as any PersistentModel.Type,
         Folder.self as any PersistentModel.Type,
         Tag.self as any PersistentModel.Type]
    }
}

/// P4.1 NEW: V2 schema 加 SmartFolder
/// - 跟 V1 区别: 新增 SmartFolder @Model 表
/// - lightweight 自动迁移: SwiftData 检测新表, 自动建表
enum ImageGallerySchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Photo.self as any PersistentModel.Type,
         Folder.self as any PersistentModel.Type,
         Tag.self as any PersistentModel.Type,
         SmartFolder.self as any PersistentModel.Type]
    }
}
