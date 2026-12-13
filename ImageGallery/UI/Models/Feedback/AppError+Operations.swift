//
//  AppError+Operations.swift
//  ImageGallery
//
//  Operation labels used by GalleryError cases and localized error copy.
//

import Foundation

// MARK: - Recycle Bin

enum RecycleBinOperation: String, Equatable {
    case recycle
    case restore
    case purge
    case purgeAll
    case purgeExpired
    case duplicateCleanup
}

// MARK: - Folder

enum FolderOperation: String, Equatable {
    case create
    case delete
    case rename
    case reorder
}

// MARK: - Tag

enum TagOperation: String, Equatable {
    case create
    case delete
    case rename
    case merge
    case reorder
}

// MARK: - Smart Folder

enum SmartFolderOperation: String, Equatable {
    case create
    case delete
    case rename
    case update
}

// MARK: - Photo Metadata

enum PhotoMetadataOperation: String, Equatable {
    case setNote         // Viewer Inspector 单张备注编辑 / undo / redo
    case setCaptureDate  // Inspector / batch capture-date editing
    case setRating       // CellContextMenuModifier 1-5 星
    case setColorLabel   // 照片色标
    case clearRating     // CellContextMenuModifier 清除评分
    case addTag          // PhotoThumbnailView+Body toggleTag, GridViewModel+BatchOps
    case removeTag       // 跟 addTag 区分
    case rename          // DetailView+Mutations.renamePhoto action/undo (L70/L80)
    case batchRename     // GridViewModel+Rename L134 undoManager action closure
    case batchRenameUndo // GridViewModel+Rename L169 undoManager undo closure (跟 action 对称)
    case relink          // ContentViewModel+FileAvailability replacement original
}

// MARK: - Photo Folder Move

enum PhotoFolderMoveOperation: String, Equatable {
    case assign      // CellContextMenuModifier "移动到 folder" (L145)
    case remove      // CellContextMenuModifier "移出 folder" / "移到根" (L135)
}
