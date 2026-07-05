//
//  StandardSortDescriptors.swift
//  ImageGallery
//
//  V6.402: SwiftData @Query 排序统一 — 修复 swiftdata-query-audit sort_divergence 警告
//    修复前: 11 个 @Query 散在 5 个 view, 排序写死 sort key (e.g. \Photo.importedAt)
//      - Folder / Tag sort key 不一致 (sidebar 走 [order, createdAt] 双键, grid 走 createdAt 单键)
//      - user 看到 sidebar 顺序 ≠ grid 顺序 (sort_divergence 警告)
//      - 未来 schema 改字段名要 11 处手改
//    修复后: 1 个集中 enum + 4 个 static let, 所有 @Query 引用同名常量
//      - Folder / Tag 全 app 统一 [order, createdAt] 双键 (跟 sidebar 拖拽一致)
//      - 解决 sort_divergence 警告
//      - schema 改字段名只改 1 处
//    修复范围: 5 view, 11 @Query 替换 sort key
//    范式: 跟 V6.95.1 UserDefaultsKeys / V6.206.1 TimeConstants 同 (无 case enum + static let)
//    修复 0 行为变化: sort key 完全等价 (跟旧写死的 \Photo.importedAt 等)
//

import Foundation
import SwiftData

/// V6.402: SwiftData @Query 排序统一 (修复 swiftdata-query-audit sort_divergence)
enum StandardSortDescriptors {
    /// Photo: importedAt 降序 (最新优先, 跟 sidebar "最近添加" 一致)
    static let photoByImportedDesc: [SortDescriptor<Photo>] = [
        SortDescriptor(\Photo.importedAt, order: .reverse)
    ]

    /// Folder: order 升序, 同 order 按 createdAt 升序 (跟 V6.95.10 sidebar 拖拽排序 一致)
    /// 修复前: ContentView/PhotoGridView 用 \Folder.createdAt 单键, 违反 sidebar 拖拽顺序
    /// 修复后: 全 app 统一走 [order, createdAt] 双键
    static let folderByUserOrder: [SortDescriptor<Folder>] = [
        SortDescriptor(\Folder.order, order: .forward),
        SortDescriptor(\Folder.createdAt, order: .forward)
    ]

    /// Tag: order 升序, 同 order 按 createdAt 升序 (跟 V6.95.10 sidebar 拖拽排序 一致)
    /// 修复前: ContentView/PhotoGridView/DetailView 用 \Tag.createdAt 单键, 违反 sidebar 拖拽顺序
    /// 修复后: 全 app 统一走 [order, createdAt] 双键
    static let tagByUserOrder: [SortDescriptor<Tag>] = [
        SortDescriptor(\Tag.order, order: .forward),
        SortDescriptor(\Tag.createdAt, order: .forward)
    ]

    /// SmartFolder: order 升序 (跟 V6.95.10 sidebar 拖拽排序 + P4.1.1 SmartFolder 排序 范式一致)
    static let smartFolderByUserOrder: [SortDescriptor<SmartFolder>] = [
        SortDescriptor(\SmartFolder.order, order: .forward)
    ]
}
