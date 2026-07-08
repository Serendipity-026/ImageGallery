//
//  AppError+GalleryError.swift
//  ImageGallery
//
//  V6.405 (P1-1 AppError 拆分): GalleryError concrete enum 拆出主 file
//    - 12 case + 4 property (userMessage/severity/recovery/technicalDetail) 集中在本 file
//    - AppError+Operations.swift 收 5 个 operation sub-enum (本 enum 参数配对)
//    - AppError+Payloads.swift 收 2 个 payload struct (本 enum case 参数类型)
//    行为零变化: 跟原 V6.161 GalleryError 1:1 等价, 只搬位置
//    跟 V6.95.1 UserDefaultsKeys / V6.402 StandardSortDescriptors 同范式
//

import Foundation

// MARK: - V6.161: GalleryError concrete 4 case

/// V6.161: 6+ 散点收口成 4 enum case — caller `model.present(GalleryError.X.failed(err))` 1 行
///   跟 V6.95.0 之前散在 MarkupService / RecycleBinService / GridViewModel+BatchRename / ContentViewModel.swift
///   的 4 类 error 入口对齐 — 加 2 个 transient case (importFailed / exportFailed) 收 ImportError / ExportError
enum GalleryError: AppError {
    /// V6.138 (旧 MarkupService.onError String): 标注保存失败
    case markupSaveFailed(underlying: Error)
    /// V6.95.1 (旧 RecycleBinService.onError Error): 回收站操作失败
    case recycleBinFailed(operation: String, underlying: Error)
    /// V6.95.0 (旧 GridViewModel+BatchRename onError Error): 批量重命名失败
    case batchRenameFailed(underlying: Error)
    /// V6.95.38 (旧 storageErrorMessage: String?): 存储不可用
    case storageUnavailable
    /// V6.95.0 + V6.95.2 (散在 ImageImporter): 导入失败
    case importFailed(filename: String)
    /// V6.163 (C21 follow-up): 导入位置不可用 — 收 ImportViewModel L120/154/172/180 散点 + handleBookmarkError 4 case
    ///   severity = .persistent (跟 storageUnavailable 同档 — "位置失效"是持续不消失问题,不该 5s 自动消失)
    case importLocationUnavailable(reason: ImportLocationIssue)
    /// V6.95.0 (散在 ExportService): 导出失败
    case exportFailed(filename: String)
    /// V6.355 (P2 业务 bug 复审 2 轮): 文件夹 CRUD 失败 — 收 SidebarView+CRUD 4 处静默 save 失败
    ///   之前 V6.95.1: createFolder/deleteFolder 调 saveWithLog() 失败仅 Logger.swiftData.error
    ///   用户无感 (UI 表现: 新 folder 没出现 / 已删 folder 仍显示)
    ///   V6.355 修: 走 present(GalleryError.folderOperationFailed(operation: .create, underlying: err))
    ///   severity = .transient (跟 recycleBinFailed 范式一致 — "操作失败" 5s 自动消失, 不需用户持续关注)
    case folderOperationFailed(operation: FolderOperation, underlying: Error)
    /// V6.355 (P2 业务 bug 复审 2 轮): 标签 CRUD 失败 — 收 SidebarView+CRUD createTag/deleteTag 静默 save 失败
    ///   跟 folderOperationFailed 同范式, operation 子枚举区分 create/delete
    case tagOperationFailed(operation: TagOperation, underlying: Error)
    /// V6.365 (P2 #1 follow-up): 智能文件夹 CRUD 失败 — 收 SidebarView+Rows deleteSmartFolder 真根因
    ///   之前 V6.355 留 1 处兜底 (createSmartFolder 走 storageErrorMessage), deleteSmartFolder 纯 log
    ///   V6.365 修: 加 case, 跟 folderOperationFailed/tagOperationFailed 范式一致, severity = .transient
    case smartFolderOperationFailed(operation: SmartFolderOperation, underlying: Error)
    /// V6.367 (P2 #2 修复 #6): photo metadata update 失败 — 收 CellContextMenuModifier rating + toggleTag 静默 save
    ///   之前 V6.139 / V6.22.1: 4 rating + 1 tag + 1 batchSetRating site 仅 saveWithLog(), 失败仅 Logger
    ///   修正: 加 case 走 present(.transient severity toast), 跟 folder/tag CRUD 范式一致
    case photoMetadataUpdateFailed(operation: PhotoMetadataOperation, underlying: Error)
    /// V6.378 (P2 #2 修复 #7 follow-up): per-photo folder move 失败 — 收 CellContextMenuModifier L135/L145 静默 save
    ///   之前 V6.376: rating + tag 修复完成 (per V6.369 决策点)
    ///   修正: 加 case 走 present(.transient severity toast), 跟 photoMetadataUpdateFailed 范式一致
    ///   folderName optional: assign 时有, remove 时 nil (用户移出 folder 不需要 name)
    case photoFolderMoveFailed(operation: PhotoFolderMoveOperation, folderName: String?, underlying: Error)

    // MARK: AppError 协议实现

    var userMessage: String {
        switch self {
        case .markupSaveFailed:
            return Copy.markupSaveFailed
        case .recycleBinFailed(_, let underlying):
            return Copy.recycleBinOperationFailed(underlying.localizedDescription)
        case .batchRenameFailed(let underlying):
            // V6.95.0: 跟 recycleBinFailed 同文案格式 ("X 失败: %@")
            return Copy.recycleBinOperationFailed(underlying.localizedDescription)
        case .storageUnavailable:
            return Copy.storageError
        case .importFailed(let filename):
            // V6.95.2: 走 Copy.importFailed(_ filename:) i18n 格式 ("导入失败: %@")
            return Copy.importFailed(filename)
        case .importLocationUnavailable(let reason):
            // V6.163: 复用 Copy.importLocationUnavailable(reason) — 5 case (missing/stale/permissionDenied/invalidData/unknown)
            //   走现有 importLocationMissingMessage / importLocationPermissionDeniedMessage i18n key
            //   0 破坏 i18n 兼容
            return Copy.importLocationUnavailable(reason)
        case .exportFailed(let filename):
            return Copy.exportFailed(filename)
        case .folderOperationFailed(let operation, let underlying):
            // V6.355: 跟 recycleBinFailed 范式一致 — operation 字符串 e.g. "create" / "delete" 走 technicalDetail
            return Copy.folderOperationFailed(operation, underlying.localizedDescription)
        case .tagOperationFailed(let operation, let underlying):
            return Copy.tagOperationFailed(operation, underlying.localizedDescription)
        case .smartFolderOperationFailed(let operation, let underlying):
            // V6.365: 跟 folderOperationFailed 范式一致
            return Copy.smartFolderOperationFailed(operation, underlying.localizedDescription)
        case .photoMetadataUpdateFailed(let operation, let underlying):
            // V6.367: 跟 folderOperationFailed 范式一致
            return Copy.photoMetadataUpdateFailed(operation, underlying.localizedDescription)
        case .photoFolderMoveFailed(let operation, let folderName, let underlying):
            // V6.378: 跟 photoMetadataUpdateFailed 范式一致 — operation 字符串 e.g. "assign" / "remove" 走 technicalDetail
            return Copy.photoFolderMoveFailed(operation, folderName, underlying.localizedDescription)
        // V6.178.8a: @unknown default 兜底 — 走 .storageUnavailable 文案 (最严肃)
        @unknown default: return Copy.storageError
        }
    }

    var severity: ErrorSeverity {
        switch self {
        case .markupSaveFailed, .recycleBinFailed, .batchRenameFailed, .importFailed, .exportFailed, .importLocationUnavailable:
            return .transient  // 自动消失 toast — importLocationUnavailable 4 个旧站点都是 toast, V6.163 不破坏行为
        case .storageUnavailable:
            return .persistent  // banner 不自动消失 — 真正"持续不可用"问题
        // V6.355: folderOperationFailed / tagOperationFailed 跟 recycleBinFailed 同范式, severity = .transient
        // V6.365: smartFolderOperationFailed 跟 folderOperationFailed 范式一致
        // V6.367: photoMetadataUpdateFailed 跟 folderOperationFailed 范式一致
        case .folderOperationFailed, .tagOperationFailed, .smartFolderOperationFailed, .photoMetadataUpdateFailed, .photoFolderMoveFailed:
            return .transient
        // V6.178.8a: @unknown default 兜底 — 走 .transient (跟多数 case 范式一致)
        @unknown default: return .transient
        }
    }

    var recovery: ErrorRecovery? {
        switch self {
        case .storageUnavailable:
            return .retry({})  // 实际 retry closure 由 caller present 时提供 — 这里占位
        default:
            return nil  // toast 自动消失 = 用户 dismiss
        }
    }

    // V6.166.15 (P0 fix): technicalDetail \(underlying) → \(underlying.localizedDescription)
    //   swift interpolation of Error 走 String(describing:) → 返 "TestError()"
    //   测试 AppErrorTests.technicalDetail_includesOperationLabel + batchRenameFailed_severityAndTechnicalDetail
    //   要 err.technicalDetail?.contains(TestError.stub.localizedDescription) == true
    //   之前 8 case (markupSaveFailed / recycleBinFailed / batchRenameFailed / folder / tag /
    //   smartFolder / photoMetadata / photoFolderMove) 都用 \(underlying) → fail
    var technicalDetail: String? {
        switch self {
        case .markupSaveFailed(let underlying):
            return "MarkupService.applyMarkup save 失败: \(underlying.localizedDescription)"
        case .recycleBinFailed(let operation, let underlying):
            return "RecycleBinService.\(operation) 失败: \(underlying.localizedDescription)"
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
        // V6.355: 跟 recycleBinFailed 范式一致 — operation 字符串 e.g. "create" / "delete" 走 technicalDetail
        case .folderOperationFailed(let operation, let underlying):
            return "SidebarView+CRUD folder \(operation.rawValue) 失败: \(underlying.localizedDescription)"
        case .tagOperationFailed(let operation, let underlying):
            return "SidebarView+CRUD tag \(operation.rawValue) 失败: \(underlying.localizedDescription)"
        // V6.365: 跟 folderOperationFailed 范式一致 — operation 字符串 e.g. "create" / "delete" 走 technicalDetail
        case .smartFolderOperationFailed(let operation, let underlying):
            return "SidebarView+Rows smartFolder \(operation.rawValue) 失败: \(underlying.localizedDescription)"
        // V6.367: 跟 folderOperationFailed 范式一致
        case .photoMetadataUpdateFailed(let operation, let underlying):
            return "photo metadata \(operation.rawValue) 失败: \(underlying.localizedDescription)"
        // V6.378: 跟 photoMetadataUpdateFailed 范式一致
        case .photoFolderMoveFailed(let operation, let folderName, let underlying):
            let folder = folderName ?? "<nil>"
            return "CellContextMenuModifier photo.folder \(operation.rawValue) 失败 (folder: \(folder)): \(underlying.localizedDescription)"
        // V6.178.8a: @unknown default 兜底 — 走 nil (未知错误不该显示具体 detail)
        @unknown default: return nil
        }
    }
}
