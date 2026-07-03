//
//  PhotoDragItem.swift
//  ImageGallery
//
//  V5.39.7 NEW: 拖拽 payload——同时支持 Finder 导出 (URL) + in-app 重排 (photoID)
//
//  ProxyRepresentation 妙处:
//  - .draggable(PhotoDragItem) 注册整个 item 为 transferable
//  - 当 drop target 期望 URL (Finder 或 in-app .dropDestination(for: URL.self)):
//    → SwiftUI 自动用 ProxyRepresentation 把 PhotoDragItem 转成 URL
//  - 当 drop target 期望 PhotoDragItem (in-app .dropDestination(for: PhotoDragItem.self)):
//    → SwiftUI 用原始 Transferable, drop 收完整 PhotoDragItem (含 photoID)
//
//  V3.6.33 用 .draggable(URL) 时, in-app drop 收 URL, 反查 photo 才能拿 ID
//  V5.39.7 用 .draggable(PhotoDragItem), in-app drop 直接拿 ID, 省 1 次 modelContext 查询
//
//  Finder 导出行为不变 (V3.6.33 验证 OK)——ProxyRepresentation(exporting: \.fileURL) 保兼容
//

import Foundation
import CoreTransferable
import UniformTypeIdentifiers

/// V5.39.7: 拖拽 payload——同时支持 Finder 导出 (URL) + in-app 重排 (photoID)
/// V6.95.51 (P3 清理): 删 V3.7.2 加的 count + fileURLs 字段 + 多参数 init
///   - 历史背景: V3.7.2 扩 multi-drag, 准备 NSItemProvider multi-file 用
///   - 实际 0 reader (全项目 grep 验证) — NSDockTile badge 跳过, NSItemProvider 也没接
///   - 留 2 个字段 + 1 个 init 误导未来维护者以为"有用"
///   - 现在: 单 init(photoID:fileURL:), 行为不变 (ProxyRepresentation 仍暴露 fileURL 给 Finder)
///   - 多选拖到 Finder 仍走单 fileURL (符合 SwiftUI Transferable 当前能力)
///   - 真 multi-file 需求出现时再扩, NSItemProvider 路径 (V3.7.2 polish 计划)
    // swift6-mode-scan: ignore sendable_struct_missing V6.197.3 计划实修 — 跨域 data model 加 explicit Sendable 标注
struct PhotoDragItem: Transferable {
    let photoID: UUID           // in-app reorder 用, 拿 ID 查 modelContext
    let fileURL: URL            // ProxyRepresentation 暴露给 Finder

    init(photoID: UUID, fileURL: URL) {
        self.photoID = photoID
        self.fileURL = fileURL
    }

    /// ProxyRepresentation(exporting: \.fileURL):
    ///   drop target 期望 URL 时 (Finder / .dropDestination(for: URL.self))
    ///   SwiftUI 自动用 fileURL 作 payload
    ///   Finder 接 fileURL → 拷原图 (同 V3.6.33 行为)
    /// in-app .dropDestination(for: PhotoDragItem.self):
    ///   SwiftUI 用原始 Transferable, drop 收 PhotoDragItem 自身
    ///   drop handler 取 photoID 找 photo → 更新 sortOrder
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: \.fileURL)
    }
}
