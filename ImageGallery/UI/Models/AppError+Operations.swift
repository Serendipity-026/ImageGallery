//
//  AppError+Operations.swift
//  ImageGallery
//
//  V6.405 (P1-1 AppError 拆分): 5 个 operation sub-enum 拆出独立 file
//    跟 GalleryError 4 个 case 参数配对 (folderOperationFailed / tagOperationFailed /
//    smartFolderOperationFailed / photoMetadataUpdateFailed / photoFolderMoveFailed)
//    rawValue 走 Copy.X(_:_:) i18n + Logger technicalDetail 字符串
//    0 业务逻辑改动, 0 行为变化
//

import Foundation

// MARK: - V6.355 (P2 业务 bug 复审 2 轮): 文件夹 CRUD 操作子枚举
//   跟 GalleryError.folderOperationFailed(operation:underlying:) 参数配对
//   caller 1 行 `present(GalleryError.folderOperationFailed(operation: .create, underlying: err))`
//   rawValue 走 Copy.folderOperationFailed(_:_:) i18n + Logger technicalDetail 字符串
//   0 access control 调整, 0 业务逻辑改动
enum FolderOperation: String, Equatable {
    case create
    case delete
    case rename
    // V6.388 (P2 #2 修复 #7): folder reorder (拖拽重排) — 跟 create/delete 同范式
    //   SidebarView+CRUD.moveFolders L96 之前走 saveWithLog() 静默, save 失败 0 toast
    //   修复后走 saveWithLog(onError:) + present(GalleryError.folderOperationFailed(operation: .reorder, underlying: err))
    //   复用 V6.355 enum + i18n 范式, 0 新 GalleryError case
    case reorder
}

// MARK: - V6.355 (P2 业务 bug 复审 2 轮): 标签 CRUD 操作子枚举
//   跟 GalleryError.tagOperationFailed(operation:underlying:) 参数配对
//   跟 FolderOperation 同范式, rawValue 走 Copy.tagOperationFailed(_:_:) i18n
enum TagOperation: String, Equatable {
    case create
    case delete
    case rename
    // V6.388 (P2 #2 修复 #7): tag reorder (拖拽重排) — 跟 create/delete 同范式
    //   SidebarView+CRUD.moveTags L106 之前走 saveWithLog() 静默, save 失败 0 toast
    //   修复后走 saveWithLog(onError:) + present(GalleryError.tagOperationFailed(operation: .reorder, underlying: err))
    //   复用 V6.355 enum + i18n 范式, 0 新 GalleryError case
    case reorder
}

// MARK: - V6.365 (P2 #1 follow-up): 智能文件夹 CRUD 操作子枚举
//   跟 GalleryError.smartFolderOperationFailed(operation:underlying:) 参数配对
//   跟 FolderOperation / TagOperation 同范式, rawValue 走 Copy.smartFolderOperationFailed(_:_:) i18n
//   1 caller Site: SidebarView+Rows.deleteSmartFolder (之前纯 log, V6.365 修复走 toast)
//   + ContentViewModel+Folder.createSmartFolder (V6.355 走 storageErrorMessage 兜底, V6.365 修复走 toast)
enum SmartFolderOperation: String, Equatable {
    case create
    case delete
}

// MARK: - V6.367 (P2 #2 修复 #6): photo metadata update 操作子枚举
//   跟 GalleryError.photoMetadataUpdateFailed(operation:underlying:) 参数配对
//   覆盖: rating (setRating/clearRating), tag (addTag/removeTag)
//   6 hot site: CellContextMenuModifier rating ×4 + PhotoThumbnailView+Body toggleTag ×1
//   + GridViewModel+Rating batchSetRating ×1 (之前走 enqueueToastHandler 散点, 收口到 GalleryError)
enum PhotoMetadataOperation: String, Equatable {
    case setRating       // CellContextMenuModifier 1-5 星
    case clearRating     // CellContextMenuModifier 清除评分
    case addTag          // PhotoThumbnailView+Body toggleTag, GridViewModel+BatchOps
    case removeTag       // 跟 addTag 区分
    // V6.382 (P2 #2 修复 #7): DetailView 重命名 save 失败 (rename 修正)
    //   DetailView+Mutations.renamePhoto() action / undo 都修复前 静默, save 失败 0 toast
    //   修复后走 saveWithLog(onError:) + .photoMetadataUpdateFailed NotificationCenter
    //   复用 V6.376 enum + V6.380 范式, 0 新 GalleryError case
    //   修复 0 业务变化: rename 业务 0 变化 (文件已 moveItem 成功, 只修正 SwiftData save 失败提示)
    case rename          // DetailView+Mutations.renamePhoto action/undo (L70/L80)
    // V6.390 (P2 #2 修复 #7): 批量重命名 SwiftData save 失败 — V6.382 决策表 #7 漏修正
    //   GridViewModel+Rename.batchRename L134 (action) + L169 (undo) 之前走裸 saveWithLog() 静默
    //   修复后走 saveWithLog(onError:) + .photoMetadataUpdateFailed NotificationCenter
    //   复用 V6.376 enum + V6.378 范式 + ContentView observer (V6.376/V6.378 基础设施)
    //   跟 action/undo 对称 (跟 V6.382 renamePhoto action/undo 同模式)
    //   注意: V6.165 已修正 FileManager catch (per-photo try + enqueueToastHandler + firstError present),
    //     本次修正仅针对 SwiftData save 失败 0 toast 路径
    case batchRename     // GridViewModel+Rename L134 undoManager action closure
    case batchRenameUndo // GridViewModel+Rename L169 undoManager undo closure (跟 action 对称)
}

// MARK: - V6.378 (P2 #2 修复 #7 follow-up): per-photo folder move 操作子枚举
//   跟 GalleryError.photoFolderMoveFailed(operation:folderName:underlying:) 参数配对
//   覆盖: assign (移到 folder) / remove (移出 folder)
//   2 hot site: CellContextMenuModifier L135 (remove) + L145 (assign)
//   + 修复 #7 (修复 #7 决策点 5 site 修复候选)
//   跟 PhotoMetadataOperation 同范式, rawValue 走 Copy.photoFolderMoveFailed i18n
enum PhotoFolderMoveOperation: String, Equatable {
    case assign      // CellContextMenuModifier "移动到 folder" (L145)
    case remove      // CellContextMenuModifier "移出 folder" / "移到根" (L135)
}
