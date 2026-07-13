//
//  StandardSortDescriptors.swift
//  ImageGallery
//
//  SwiftData @Query 排序统一。
//  Folder / Tag 全 app 统一使用 [order, createdAt] 双键，和 sidebar 拖拽顺序一致。
//

import Foundation
import SwiftData

/// SwiftData @Query 排序统一。
enum StandardSortDescriptors {
    /// Photo: importedAt 降序 (最新优先, 跟 sidebar "最近添加" 一致)
    static let photoByImportedDesc: [SortDescriptor<Photo>] = [
        SortDescriptor(\Photo.importedAt, order: .reverse)
    ]

    /// Folder: order 升序，同 order 按 createdAt 升序。
    static let folderByUserOrder: [SortDescriptor<Folder>] = [
        SortDescriptor(\Folder.order, order: .forward),
        SortDescriptor(\Folder.createdAt, order: .forward)
    ]

    /// Tag: order 升序，同 order 按 createdAt 升序。
    static let tagByUserOrder: [SortDescriptor<Tag>] = [
        SortDescriptor(\Tag.order, order: .forward),
        SortDescriptor(\Tag.createdAt, order: .forward)
    ]

    /// SmartFolder: order 升序。
    static let smartFolderByUserOrder: [SortDescriptor<SmartFolder>] = [
        SortDescriptor(\SmartFolder.order, order: .forward)
    ]
}
