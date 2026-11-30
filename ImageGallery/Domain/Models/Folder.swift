//
//  Folder.swift
//  ImageGallery
//
//  文件夹数据模型。用 SwiftData 持久化。
//

import Foundation
import SwiftData

@Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro 隐式 @MainActor
final class Folder {
    @Attribute(.unique) var id: UUID
    var name: String               // 文件夹名
    var createdAt: Date            // 创建时间
    var parentID: UUID?
    var icon: String               // SF Symbol 图标
    // sidebar 拖拽排序，越小越前；createdAt 用作兜底排序。
    var order: Int = 0             // sidebar 显示顺序 (排序主键, createdAt 兜底)

    // 与 Photo 的反向关系：删除文件夹时，图片的 folder 字段设为 nil（不删图片）
    @Relationship(deleteRule: .nullify, inverse: \Photo.folder)
    var photos: [Photo] = []

    init(name: String, icon: String = "folder.fill", order: Int = 0) {
        self.id = UUID()
        self.name = name
        self.createdAt = Date()
        self.icon = icon
        self.order = order
    }
}
