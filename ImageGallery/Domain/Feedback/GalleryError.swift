//
//  GalleryError.swift
//  ImageGallery
//
//  Concrete app error enum and presentation mapping.
//

import Foundation

// MARK: - GalleryError

/// Errors that can be presented through the app's shared error router.
enum GalleryError: AppError {
    /// Markup save failed.
    case markupSaveFailed(underlying: Error)
    /// Recycle bin operation failed.
    case recycleBinFailed(operation: RecycleBinOperation, underlying: Error)
    /// Batch rename failed.
    case batchRenameFailed(underlying: Error)
    /// Storage is unavailable.
    case storageUnavailable
    /// Import failed for a specific file.
    case importFailed(filename: String)
    /// Saved import location is unavailable or cannot be resolved.
    case importLocationUnavailable(reason: ImportLocationIssue)
    /// Export failed for a specific file.
    case exportFailed(filename: String)
    /// An audio or video file could not be opened in its default app.
    case externalMediaOpenFailed(filename: String)
    /// Folder create, delete, rename, or reorder failed.
    case folderOperationFailed(operation: FolderOperation, underlying: Error)
    /// Tag create, delete, rename, or reorder failed.
    case tagOperationFailed(operation: TagOperation, underlying: Error)
    /// Smart folder create, delete, rename, or reorder failed.
    case smartFolderOperationFailed(operation: SmartFolderOperation, underlying: Error)
    /// Photo rating or tag metadata update failed.
    case photoMetadataUpdateFailed(operation: PhotoMetadataOperation, underlying: Error)
    /// Moving a photo into or out of a folder failed.
    /// `folderName` is set for assign and nil for remove.
    case photoFolderMoveFailed(operation: PhotoFolderMoveOperation, folderName: String?, underlying: Error)

    // MARK: AppError 协议实现

    var userMessage: String {
        switch self {
        case .markupSaveFailed:
            return Copy.Feedback.markupSaveFailed
        case .recycleBinFailed(let operation, let underlying):
            return Copy.Action.recycleBinFailure(operation, reason: underlying.localizedDescription)
        case .batchRenameFailed(let underlying):
            return Copy.Action.batchRenameFailure(underlying.localizedDescription)
        case .storageUnavailable:
            return Copy.Action.storageError
        case .importFailed(let filename):
            return Copy.Action.importFailed(filename)
        case .importLocationUnavailable(let reason):
            return Copy.Import.importLocationUnavailable(reason)
        case .exportFailed(let filename):
            return Copy.Action.exportFailed(filename)
        case .externalMediaOpenFailed(let filename):
            return String(format: String(localized: "externalMediaOpenFailed", defaultValue: "无法打开“%@”。请检查文件是否存在以及是否安装了可打开它的应用。"), filename)
        case .folderOperationFailed(let operation, let underlying):
            return Copy.Action.folderOperationFailed(operation, underlying.localizedDescription)
        case .tagOperationFailed(let operation, let underlying):
            return Copy.Action.tagOperationFailed(operation, underlying.localizedDescription)
        case .smartFolderOperationFailed(let operation, let underlying):
            return Copy.Action.smartFolderOperationFailed(operation, underlying.localizedDescription)
        case .photoMetadataUpdateFailed(let operation, let underlying):
            return Copy.Action.photoMetadataUpdateFailed(operation, underlying.localizedDescription)
        case .photoFolderMoveFailed(let operation, let folderName, let underlying):
            return Copy.Action.photoFolderMoveFailed(operation, folderName, underlying.localizedDescription)
        @unknown default: return Copy.Action.storageError
        }
    }

    var severity: ErrorSeverity {
        switch self {
        case .markupSaveFailed, .recycleBinFailed, .batchRenameFailed, .importFailed, .exportFailed, .externalMediaOpenFailed, .importLocationUnavailable:
            return .transient  // 自动消失 toast；导入位置问题沿用 toast 呈现。
        case .storageUnavailable:
            return .persistent  // banner 不自动消失 — 真正"持续不可用"问题
        case .folderOperationFailed, .tagOperationFailed, .smartFolderOperationFailed, .photoMetadataUpdateFailed, .photoFolderMoveFailed:
            return .transient
        @unknown default: return .transient
        }
    }

    var recovery: ErrorRecovery? {
        // `.persistent` errors surface through the storage banner, whose retry is
        // wired by the hosting view to ContentViewModel.checkStorage(). `.retry`
        // is reserved for `.fatal` errors presented via MainWindowFatalAlert.
        return nil
    }

    var technicalDetail: String? {
        switch self {
        case .markupSaveFailed(let underlying):
            return "MarkupPersistence.save 失败: \(underlying.localizedDescription)"
        case .recycleBinFailed(let operation, let underlying):
            return "RecycleBinService.\(operation.rawValue) 失败: \(underlying.localizedDescription)"
        case .batchRenameFailed(let underlying):
            return "GridViewModel batch rename 失败: \(underlying.localizedDescription)"
        case .storageUnavailable:
            return "ContentViewModel.checkStorage 检测到存储不可用"
        case .importFailed(let filename):
            return "ImageImporter 失败: \(filename)"
        case .importLocationUnavailable(let reason):
            return "ImportViewModel 检测到导入位置失效: \(reason.rawValue)"
        case .exportFailed(let filename):
            return "ExportService 失败: \(filename)"
        case .externalMediaOpenFailed(let filename):
            return "External media open failed: \(filename)"
        case .folderOperationFailed(let operation, let underlying):
            return "SidebarView+CRUD folder \(operation.rawValue) 失败: \(underlying.localizedDescription)"
        case .tagOperationFailed(let operation, let underlying):
            return "SidebarView+CRUD tag \(operation.rawValue) 失败: \(underlying.localizedDescription)"
        case .smartFolderOperationFailed(let operation, let underlying):
            return "SidebarView+Rows smartFolder \(operation.rawValue) 失败: \(underlying.localizedDescription)"
        case .photoMetadataUpdateFailed(let operation, let underlying):
            return "photo metadata \(operation.rawValue) 失败: \(underlying.localizedDescription)"
        case .photoFolderMoveFailed(let operation, let folderName, let underlying):
            let folder = folderName ?? "<nil>"
            return "CellContextMenuModifier photo.folder \(operation.rawValue) 失败 (folder: \(folder)): \(underlying.localizedDescription)"
        @unknown default: return nil
        }
    }
}
