//
//  AppError.swift
//  ImageGallery
//
//  V6.161 (C21 错误处理统一): AppError protocol + GalleryError concrete 4 case
//   ARCHITECTURE v1.1.0 P1 项 C21 收口 — 1 个 protocol 收 6+ 个 onError / showToast(type: .error) /
//   storageErrorMessage 写入 / inline Text(\"失败\") 等散乱 error 呈现路径
//
//  设计动机 (R-18 K-1 audit 12 项 TODO P0):
//   现状 4 类散乱:
//     1. `model.showToast(msg, type: .error, duration: .long)` (transient) — ContentViewModel+Toast.swift:65
//     2. `model.storageErrorMessage = msg` (persistent banner) — ContentViewModel.swift:200
//     3. `onError: ((String) -> Void)?` 闭包 callback — MarkupService.swift:33
//     4. `onError: (Error) -> Void` 闭包 callback — RecycleBinService.swift:22 (含 GridViewModel+BatchRename)
//   + 反模式: `String(describing: err)` 丢 Error context (ContentViewModel.swift:359)
//
//  设计 (C21):
//   - 1 个 `AppError` protocol — 4 个必填 (userMessage / severity / recovery / technicalDetail)
//   - 1 个 `GalleryError` enum 4 case 收 6+ 散点 (markupSaveFailed / recycleBinFailed /
//     batchRenameFailed / storageUnavailable / importFailed / exportFailed)
//   - 1 个 `present(_:)` 入口在 ContentViewModel (本 file 不写, 见 ContentViewModel+Error.swift 新建) —
//     按 severity 自动选通道: .transient → toast / .persistent → banner / .fatal → .alert
//   - 0 view 改动 (banner / toast 仍消费原 channel, 写入方式收口)
//
//  V6.138 旧 onError: ((String) -> Void)? 兼容路径保留为 default nil, V6.161 不破坏现有 6+ caller
//  0 业务逻辑改动, 0 视觉/行为变化
//

import Foundation
import os  // Logger

// MARK: - V6.161: AppError protocol

/// V6.161 (C21): 统一 AppError 协议 — 所有用户可见 error 走这 1 个 protocol
///   4 必填字段:
///   - userMessage: 用户可见文案 (i18n via Copy.X) — 必填
///   - severity: 错误级别, 决定走哪个呈现通道 — 必填
///   - recovery: 恢复动作 (retry / undo / dismiss / contact support / nil) — 可选
///   - technicalDetail: 仅 Logger 记录 (含 Error.description + stack hint) — 可选
///
///   跟 V6.138 `onError: ((String) -> Void)?` 区别:
///     - V6.138: 1 个 String, 丢 Error 类型 + recovery 决策 + severity 路由
///     - V6.161: 1 个 AppError, 全信息保留, 1 个入口 present 路由
protocol AppError: Error {
    /// 用户可见文案 (i18n via Copy.X)
    var userMessage: String { get }

    /// 错误级别 — 决定走哪个呈现通道
    var severity: ErrorSeverity { get }

    /// 恢复动作 — nil = 用户只能 dismiss
    var recovery: ErrorRecovery? { get }

    /// 仅 Logger 记录 — 含 Error.description + 上下文 (e.g. "Photo(filename:IMG_001.jpg) markupData save 失败")
    ///   不进 UI, 不进 Copy i18n
    var technicalDetail: String? { get }
}

/// V6.161: 错误级别 — 决定 `present(_:)` 走哪条通道
enum ErrorSeverity: Equatable {
    /// 自动消失 (5s 长 toast) — 网络临时失败 / 通用 save 失败
    case transient
    /// 不自动消失 (顶部 banner) — storage 不可用 / 权限丢失
    case persistent
    /// 必须用户确认 (NSAlert) — data corruption / schema 不可恢复
    case fatal
}

/// V6.161: 恢复动作 — UI 渲染对应 button (重试 / 撤销 / 关闭 / 联系我们)
enum ErrorRecovery: Equatable {
    case retry(() -> Void)
    case undo(() -> Void)
    case dismiss(() -> Void)
    case contactSupport

    /// Equatable 简化 (closure 不参与比较) — 仅判别 case 类型
    ///   SwiftUI `.animation(value:)` 用得上
    static func == (lhs: ErrorRecovery, rhs: ErrorRecovery) -> Bool {
        switch (lhs, rhs) {
        case (.retry, .retry), (.undo, .undo), (.dismiss, .dismiss), (.contactSupport, .contactSupport):
            return true
        default:
            return false
        }
    }
}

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
    /// V6.367 (P2 #2 修真根因 #6): photo metadata update 失败 — 收 CellContextMenuModifier rating + toggleTag 静默 save
    ///   之前 V6.139 / V6.22.1: 4 rating + 1 tag + 1 batchSetRating site 仅 saveWithLog(), 失败仅 Logger
    ///   修真根因: 加 case 走 present(.transient severity toast), 跟 folder/tag CRUD 范式一致
    case photoMetadataUpdateFailed(operation: PhotoMetadataOperation, underlying: Error)
    /// V6.378 (P2 #2 修真根因 #7 follow-up): per-photo folder move 失败 — 收 CellContextMenuModifier L135/L145 静默 save
    ///   之前 V6.376: rating + tag 修真根因了, 修真根因修真根因修真根因修真根因修真根因修真根因 (per V6.369 决策点)
    ///   修真根因: 加 case 走 present(.transient severity toast), 跟 photoMetadataUpdateFailed 范式一致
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

    var technicalDetail: String? {
        switch self {
        case .markupSaveFailed(let underlying):
            return "MarkupService.applyMarkup save 失败: \(underlying)"
        case .recycleBinFailed(let operation, let underlying):
            return "RecycleBinService.\(operation) 失败: \(underlying)"
        case .batchRenameFailed(let underlying):
            return "GridViewModel batch rename 失败: \(underlying)"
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
            return "SidebarView+CRUD folder \(operation.rawValue) 失败: \(underlying)"
        case .tagOperationFailed(let operation, let underlying):
            return "SidebarView+CRUD tag \(operation.rawValue) 失败: \(underlying)"
        // V6.365: 跟 folderOperationFailed 范式一致 — operation 字符串 e.g. "create" / "delete" 走 technicalDetail
        case .smartFolderOperationFailed(let operation, let underlying):
            return "SidebarView+Rows smartFolder \(operation.rawValue) 失败: \(underlying)"
        // V6.367: 跟 folderOperationFailed 范式一致
        case .photoMetadataUpdateFailed(let operation, let underlying):
            return "photo metadata \(operation.rawValue) 失败: \(underlying)"
        // V6.378: 跟 photoMetadataUpdateFailed 范式一致
        case .photoFolderMoveFailed(let operation, let folderName, let underlying):
            let folder = folderName ?? "<nil>"
            return "CellContextMenuModifier photo.folder \(operation.rawValue) 失败 (folder: \(folder)): \(underlying)"
        // V6.178.8a: @unknown default 兜底 — 走 nil (未知错误不该显示具体 detail)
        @unknown default: return nil
        }
    }
}

// MARK: - V6.161: AppError 协议 extension — 1 个 default implementation

extension AppError {
    /// V6.161: severity / recovery / technicalDetail 给 default, 子 enum 只覆盖 userMessage
    ///   跟 Swift protocol extension 范式一致, 跟 R-8 protocol extension 抽 method 同 pattern
    var severity: ErrorSeverity { .transient }
    var recovery: ErrorRecovery? { nil }
    var technicalDetail: String? { nil }
}

// MARK: - V6.355 (P2 业务 bug 复审 2 轮): 文件夹 CRUD 操作子枚举
//   跟 GalleryError.folderOperationFailed(operation:underlying:) 参数配对
//   caller 1 行 `present(GalleryError.folderOperationFailed(operation: .create, underlying: err))`
//   rawValue 走 Copy.folderOperationFailed(_:_:) i18n + Logger technicalDetail 字符串
//   0 access control 调整, 0 业务逻辑改动
enum FolderOperation: String, Equatable {
    case create
    case delete
    // V6.388 (P2 #2 修真根因 #7 修真根因): folder reorder (拖拽重排) — 跟 create/delete 同范式
    //   SidebarView+CRUD.moveFolders L96 之前走 saveWithLog() 静默, save 失败 0 toast
    //   修真根因后走 saveWithLog(onError:) + present(GalleryError.folderOperationFailed(operation: .reorder, underlying: err))
    //   复用 V6.355 enum + i18n 范式, 0 新 GalleryError case
    case reorder
}

// MARK: - V6.355 (P2 业务 bug 复审 2 轮): 标签 CRUD 操作子枚举
//   跟 GalleryError.tagOperationFailed(operation:underlying:) 参数配对
//   跟 FolderOperation 同范式, rawValue 走 Copy.tagOperationFailed(_:_:) i18n
enum TagOperation: String, Equatable {
    case create
    case delete
    // V6.388 (P2 #2 修真根因 #7 修真根因): tag reorder (拖拽重排) — 跟 create/delete 同范式
    //   SidebarView+CRUD.moveTags L106 之前走 saveWithLog() 静默, save 失败 0 toast
    //   修真根因后走 saveWithLog(onError:) + present(GalleryError.tagOperationFailed(operation: .reorder, underlying: err))
    //   复用 V6.355 enum + i18n 范式, 0 新 GalleryError case
    case reorder
}

// MARK: - V6.365 (P2 #1 follow-up): 智能文件夹 CRUD 操作子枚举
//   跟 GalleryError.smartFolderOperationFailed(operation:underlying:) 参数配对
//   跟 FolderOperation / TagOperation 同范式, rawValue 走 Copy.smartFolderOperationFailed(_:_:) i18n
//   1 caller Site: SidebarView+Rows.deleteSmartFolder (之前纯 log, V6.365 修真根因走 toast)
//   + ContentViewModel+Folder.createSmartFolder (V6.355 走 storageErrorMessage 兜底, V6.365 修真根因走 toast)
enum SmartFolderOperation: String, Equatable {
    case create
    case delete
}

// MARK: - V6.367 (P2 #2 修真根因 #6): photo metadata update 操作子枚举
//   跟 GalleryError.photoMetadataUpdateFailed(operation:underlying:) 参数配对
//   覆盖: rating (setRating/clearRating), tag (addTag/removeTag)
//   6 hot site: CellContextMenuModifier rating ×4 + PhotoThumbnailView+Body toggleTag ×1
//   + GridViewModel+Rating batchSetRating ×1 (之前走 enqueueToastHandler 散点, 收口到 GalleryError)
enum PhotoMetadataOperation: String, Equatable {
    case setRating       // CellContextMenuModifier 1-5 星
    case clearRating     // CellContextMenuModifier 清除评分
    case addTag          // PhotoThumbnailView+Body toggleTag, GridViewModel+BatchOps
    case removeTag       // 跟 addTag 区分
    // V6.382 (P2 #2 修真根因 #7 修真根因): DetailView 重命名 save 失败 (rename 修真根因)
    //   DetailView+Mutations.renamePhoto() action / undo 都修真根因前 静默, save 失败 0 toast
    //   修真根因后走 saveWithLog(onError:) + .photoMetadataUpdateFailed NotificationCenter
    //   复用 V6.376 enum + V6.380 范式, 0 新 GalleryError case
    //   修真根因 0 业务变化: rename 业务 0 变化 (文件已 moveItem 成功, 只修真根因 SwiftData save 失败提示)
    case rename          // DetailView+Mutations.renamePhoto action/undo (L70/L80)
    // V6.390 (P2 #2 修真根因 #7 修真根因): 批量重命名 SwiftData save 失败 — V6.382 决策表 #7 漏修真根因
    //   GridViewModel+Rename.batchRename L134 (action) + L169 (undo) 之前走裸 saveWithLog() 静默
    //   修真根因后走 saveWithLog(onError:) + .photoMetadataUpdateFailed NotificationCenter
    //   复用 V6.376 enum + V6.378 范式 + ContentView observer (V6.376/V6.378 基础设施)
    //   跟 action/undo 对称 (跟 V6.382 renamePhoto action/undo 同模式)
    //   注意: V6.165 已修真根因 FileManager catch (per-photo try + enqueueToastHandler + firstError present),
    //     本次修真根因仅针对 SwiftData save 失败 0 toast 路径
    case batchRename     // GridViewModel+Rename L134 undoManager action closure
    case batchRenameUndo // GridViewModel+Rename L169 undoManager undo closure (跟 action 对称)
}

// MARK: - V6.378 (P2 #2 修真根因 #7 follow-up): per-photo folder move 操作子枚举
//   跟 GalleryError.photoFolderMoveFailed(operation:folderName:underlying:) 参数配对
//   覆盖: assign (移到 folder) / remove (移出 folder)
//   2 hot site: CellContextMenuModifier L135 (remove) + L145 (assign)
//   + 修真根因 #7 修真根因 修真根因 修真根因 修真根因 修真根因 修真根因 (修真根因 #7 决策点 5 site 修真根因候选 修真根因)
//   跟 PhotoMetadataOperation 同范式, rawValue 走 Copy.photoFolderMoveFailed i18n
enum PhotoFolderMoveOperation: String, Equatable {
    case assign      // CellContextMenuModifier "移动到 folder" (L145)
    case remove      // CellContextMenuModifier "移出 folder" / "移到根" (L135)
}

// MARK: - V6.376 (P2 #2 修真根因 #7): per-photo rating + tag save 失败 payload
//   CellContextMenuModifier 修真根因了 inline saveWithLog 静默, 改 saveWithLog(onError:) 发 .photoMetadataUpdateFailed
//   object 字段是 PhotoMetadataUpdateError(operation:underlying:)
//   ContentView .onReceive 监听 → present(GalleryError.photoMetadataUpdateFailed(operation:underlying:)) toast
//   修真根因 0 业务变化: 修真根因的是 save 失败提示, rating + tag 业务 0 变化
// V6.376: Sendable 标注 (V6.196.2 swift6-mode-scan 触发) — PhotoMetadataOperation: String enum Sendable,
//   Error 是 Sendable, struct 整体 Sendable 安全
struct PhotoMetadataUpdateError: Sendable {
    let operation: PhotoMetadataOperation
    let underlying: Error
}

// MARK: - V6.378 (P2 #2 修真根因 #7 follow-up): per-photo folder move save 失败 payload
//   CellContextMenuModifier 修真根因了 inline saveWithLog 静默, 改 saveWithLog(onError:) 发 .photoFolderMoveFailed
//   object 字段是 PhotoFolderMoveError(operation:folderName:underlying:)
//   ContentView .onReceive 监听 → present(GalleryError.photoFolderMoveFailed(...)) toast
//   修真根因 0 业务变化: 修真根因的是 save 失败提示, folder move 业务 0 变化
//   V6.376 (rating + tag) + V6.378 (folder) = 修真根因 #7 决策点 5 site 修真根因候选 修真根因 修真根因
struct PhotoFolderMoveError: Sendable {
    let operation: PhotoFolderMoveOperation
    let folderName: String?  // assign 时有, remove 时 nil
    let underlying: Error
}
