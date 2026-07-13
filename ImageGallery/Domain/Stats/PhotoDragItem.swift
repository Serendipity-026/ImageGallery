//
//  PhotoDragItem.swift
//  ImageGallery
//
//  Drag payload that supports Finder export via URL and in-app reordering via photoID.
//
//  ProxyRepresentation behavior:
//  - .draggable(PhotoDragItem) 注册整个 item 为 transferable
//  - 当 drop target 期望 URL (Finder 或 in-app .dropDestination(for: URL.self)):
//    → SwiftUI 自动用 ProxyRepresentation 把 PhotoDragItem 转成 URL
//  - 当 drop target 期望 PhotoDragItem (in-app .dropDestination(for: PhotoDragItem.self)):
//    → SwiftUI 用原始 Transferable, drop 收完整 PhotoDragItem (含 photoID)
//

import Foundation
import CoreTransferable
import UniformTypeIdentifiers

/// Drag payload for one photo.
struct PhotoDragItem: Transferable, Sendable {
    let photoID: UUID           // in-app reorder 用, 拿 ID 查 modelContext
    let fileURL: URL            // ProxyRepresentation 暴露给 Finder

    init(photoID: UUID, fileURL: URL) {
        self.photoID = photoID
        self.fileURL = fileURL
    }

    /// Exposes fileURL to URL-based drop targets while preserving PhotoDragItem
    /// for in-app drop targets that need photoID.
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: \.fileURL)
    }
}
