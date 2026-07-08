//
//  AppError+Payloads.swift
//  ImageGallery
//
//  V6.405 (P1-1 AppError 拆分): 2 个 payload struct 拆出独立 file
//    NotificationCenter.object 字段专用 payload
//    ContentView .onReceive 监听 → unwrap payload → present GalleryError
//    Sendable 标注 (V6.196.2 swift6-mode-scan 触发)
//      - operation 字段是 String enum (Sendable)
//      - folderName 是 String? (Sendable)
//      - underlying 是 Error (Sendable)
//      - struct 整体 Sendable 安全
//

import Foundation

// MARK: - V6.376 (P2 #2 修复 #7): per-photo rating + tag save 失败 payload
//   CellContextMenuModifier 修正了 inline saveWithLog 静默, 改 saveWithLog(onError:) 发 .photoMetadataUpdateFailed
//   object 字段是 PhotoMetadataUpdateError(operation:underlying:)
//   ContentView .onReceive 监听 → present(GalleryError.photoMetadataUpdateFailed(operation:underlying:)) toast
//   修复 0 业务变化: 修正的是 save 失败提示, rating + tag 业务 0 变化
// V6.376: Sendable 标注 (V6.196.2 swift6-mode-scan 触发) — PhotoMetadataOperation: String enum Sendable,
//   Error 是 Sendable, struct 整体 Sendable 安全
struct PhotoMetadataUpdateError: Sendable {
    let operation: PhotoMetadataOperation
    let underlying: Error
}

// MARK: - V6.378 (P2 #2 修复 #7 follow-up): per-photo folder move save 失败 payload
//   CellContextMenuModifier 修正了 inline saveWithLog 静默, 改 saveWithLog(onError:) 发 .photoFolderMoveFailed
//   object 字段是 PhotoFolderMoveError(operation:folderName:underlying:)
//   ContentView .onReceive 监听 → present(GalleryError.photoFolderMoveFailed(...)) toast
//   修复 0 业务变化: 修正的是 save 失败提示, folder move 业务 0 变化
//   V6.376 (rating + tag) + V6.378 (folder) = 全部完成 #7 决策点 5 site 修复候选
struct PhotoFolderMoveError: Sendable {
    let operation: PhotoFolderMoveOperation
    let folderName: String?  // assign 时有, remove 时 nil
    let underlying: Error
}
