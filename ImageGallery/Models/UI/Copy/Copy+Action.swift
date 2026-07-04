//
//  Copy+Action.swift
//  ImageGallery
//
//  V6.145.1: 抽 Copy 动作结果 + 错误 段 → Copy+Action.swift
//    动作结果: imported / importedPartial / exported / movedToRecycleBin / restoredFromRecycleBin / copiedToPasteboard / batchRatingApplied (7 func)
//    错误 (3 段式): storageError / pendingPhotoNotFound / importFailed / recycleBinOperationFailed / batchRatingFailed (5 func+let)
//    之前在 Copy+Core.swift (跟 14 个 MARK 段同 file, V6.41 起点)
//    抽出理由: 动作结果 + 错误都是"操作反馈层" — 跟 EmptyState (V6.145.2) + Detail/StatusBar/Settings (V6.145.3) + Sidebar (V6.145.4) + Filter/Drop/Confirm/Dup/ContextMenu/Count (V6.145.5) 主题归类
//    范式: enum Copy extension (跟 V6.144 Copy+Accessibility/Menu/Toolbar/ContextMenu 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.imported / Copy.storageError 等直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - ContentViewModel (Models/ViewModel) — imported / exported / movedToRecycleBin / restoredFromRecycleBin / copiedToPasteboard 调用方
//    - ErrorHandler / ToastManager — storageError / importFailed / batchRatingFailed 调用方
//

import Foundation

extension Copy {
    // MARK: - 动作结果
    static func imported(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "imported", defaultValue: "已导入 %lld 张图片"), count) }
    static func importedPartial(inserted: Int, failed: Int) -> String { String.localizedStringWithFormat(String(localized: "importedPartial", defaultValue: "已导入 %lld 张，%lld 张失败"), inserted, failed) }
    static func exported(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "exported", defaultValue: "已导出 %lld 张图片"), count) }
    static func movedToRecycleBin(_ count: Int, retentionDays: Int) -> String { String.localizedStringWithFormat(String(localized: "movedToRecycleBin", defaultValue: "已移到回收站（%lld 天后永久删除）"), count, retentionDays) }
    static func movedDuplicates(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "movedDuplicates", defaultValue: "已移到回收站 %lld 张重复图"), count) }
    static func recycledBinEmptied(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "recycledBinEmptied", defaultValue: "已清空回收站（%lld 张）"), count) }
    static func copiedToPasteboard(_ count: Int) -> String {
        // V6.37.9 printf 修复: 原 'count == 1 ? ... : ...\\(count) ...' 是 Swift 字面拼接 — i18n 盲点
        //   英文 "Copied 1 photo" / "Copied 2 photos" 复数变化不在 zh 体现, 但 word order 仍可调整
        String.localizedStringWithFormat(String(localized: "copiedToPasteboard", defaultValue: "已复制 %lld 张图片"), count)
    }

    // MARK: - 错误 (3 段式)
    static let storageError = String(localized: "storageError", defaultValue: "无法保存图片到图库。请检查磁盘空间，或在「系统设置 → 隐私与安全 → 完整磁盘访问权限」中授权 ImageGallery，然后重试。")
    // V6.95.53 (V-7.5 扩展): URL scheme open 找不到 photo — 简短提示 (跟 macOS Photos "Open URL" 失败对齐)
    static let pendingPhotoNotFound = String(localized: "pendingPhotoNotFound", defaultValue: "未找到指定照片。可能在回收站或当前筛选外。")
    static func importFailed(_ filename: String) -> String { String.localizedStringWithFormat(String(localized: "importFailed", defaultValue: "导入失败：%@"), filename) }
    static func exportFailed(_ filename: String) -> String { String.localizedStringWithFormat(String(localized: "exportFailed", defaultValue: "导出失败：%@"), filename) }
    static func moveToRecycleBinFailed(_ error: String) -> String { String.localizedStringWithFormat(String(localized: "moveToRecycleBinFailed", defaultValue: "移到回收站失败：%@"), error) }
    static func emptyRecycleBinFailed(_ error: String) -> String { String.localizedStringWithFormat(String(localized: "emptyRecycleBinFailed", defaultValue: "清空回收站失败：%@"), error) }
    static let batchRatingFailed = String(localized: "batchRatingFailed", defaultValue: "批量评分失败")
    static func recycleBinOperationFailed(_ error: String) -> String { String.localizedStringWithFormat(String(localized: "recycleBinOperationFailed", defaultValue: "回收站操作失败：%@"), error) }

    // V6.355 (P2 业务 bug 复审 2 轮): 文件夹 CRUD 失败文案 — 收 SidebarView+CRUD 4 处静默 save 失败
    //   跟 recycleBinOperationFailed 范式一致, 2 参 (operation + error), i18n key 走 String Catalog
    //   operation 中文文案 (创建 / 删除) 在 Copy 这里 switch 翻译 — 跟 Copy.batchRatingFailed 同 pattern
    //   FolderOperation / TagOperation 是 AppError.swift 的子 enum, Copy 引用 OK (同 module, 0 access control)
    static func folderOperationFailed(_ operation: FolderOperation, _ error: String) -> String {
        let opStr: String
        switch operation {
        case .create: opStr = String(localized: "folderCreate", defaultValue: "创建")
        case .delete: opStr = String(localized: "folderDelete", defaultValue: "删除")
        // V6.388 (P2 #2 修真根因 #7 修真根因): folder reorder (拖拽重排) 失败 — 跟 create/delete 同 i18n 范式
        case .reorder: opStr = String(localized: "folderReorder", defaultValue: "排序")
        }
        return String.localizedStringWithFormat(String(localized: "folderOperationFailed", defaultValue: "文件夹%@失败：%@"), opStr, error)
    }
    // V6.355: 标签 CRUD 失败文案 — 跟 folderOperationFailed 同范式
    static func tagOperationFailed(_ operation: TagOperation, _ error: String) -> String {
        let opStr: String
        switch operation {
        case .create: opStr = String(localized: "tagCreate", defaultValue: "创建")
        case .delete: opStr = String(localized: "tagDelete", defaultValue: "删除")
        // V6.388 (P2 #2 修真根因 #7 修真根因): tag reorder (拖拽重排) 失败 — 跟 create/delete 同 i18n 范式
        case .reorder: opStr = String(localized: "tagReorder", defaultValue: "排序")
        }
        return String.localizedStringWithFormat(String(localized: "tagOperationFailed", defaultValue: "标签%@失败：%@"), opStr, error)
    }
    // V6.365 (P2 #1 follow-up): 智能文件夹 CRUD 失败文案 — 跟 folderOperationFailed/tagOperationFailed 同范式
    //   1 caller Site: SidebarView+Rows.deleteSmartFolder (修真根因) + ContentViewModel+Folder.createSmartFolder (V6.355 兜底修真根因)
    static func smartFolderOperationFailed(_ operation: SmartFolderOperation, _ error: String) -> String {
        let opStr: String
        switch operation {
        case .create: opStr = String(localized: "smartFolderCreate", defaultValue: "创建")
        case .delete: opStr = String(localized: "smartFolderDelete", defaultValue: "删除")
        }
        return String.localizedStringWithFormat(String(localized: "smartFolderOperationFailed", defaultValue: "智能文件夹%@失败：%@"), opStr, error)
    }
    // V6.367 (P2 #2 修真根因 #6): photo metadata update 失败文案 — 跟 folderOperationFailed 同范式
    //   6 hot site: rating (setRating/clearRating) + tag (addTag/removeTag) 静默 save 失败
    static func photoMetadataUpdateFailed(_ operation: PhotoMetadataOperation, _ error: String) -> String {
        let opStr: String
        switch operation {
        case .setRating: opStr = String(localized: "photoSetRating", defaultValue: "设置评分")
        case .clearRating: opStr = String(localized: "photoClearRating", defaultValue: "清除评分")
        case .addTag: opStr = String(localized: "photoAddTag", defaultValue: "添加标签")
        case .removeTag: opStr = String(localized: "photoRemoveTag", defaultValue: "移除标签")
        // V6.382 (P2 #2 修真根因 #7 修真根因): DetailView rename save 失败文案
        //   跟 setRating / addTag 范式一致, userMessage 走 "照片重命名失败" toast
        //   修真根因 0 业务变化: rename 业务 0 变化 (Copy.photoRename opStr 单独)
        case .rename: opStr = String(localized: "photoRename", defaultValue: "重命名")
        // V6.390 (P2 #2 修真根因 #7 修真根因): 批量重命名 SwiftData save 失败文案 — 跟 .rename 同范式
        //   GridViewModel+Rename L134 (action) + L169 (undo) 走 saveWithLog(onError:) + .photoMetadataUpdateFailed
        //   跟 V6.382 .rename 范式 1:1 (action 走 "批量重命名", undo 走 "撤销批量重命名")
        //   注意: .batchRename + .batchRenameUndo 都是 SwiftData save 失败 toast, 跟 FileManager catch 失败 (V6.165) 是不同路径
        case .batchRename: opStr = String(localized: "photoBatchRename", defaultValue: "批量重命名")
        case .batchRenameUndo: opStr = String(localized: "photoBatchRenameUndo", defaultValue: "撤销批量重命名")
        }
        return String.localizedStringWithFormat(String(localized: "photoMetadataUpdateFailed", defaultValue: "照片%@失败：%@"), opStr, error)
    }
    // V6.378 (P2 #2 修真根因 #7 follow-up): photo folder move 失败文案 — 跟 photoMetadataUpdateFailed 同范式
    //   2 hot site: CellContextMenuModifier L135 (remove) + L145 (assign) 静默 save 失败
    //   folderName optional: assign 时有, remove 时 nil (用户移出 folder 不需要 name)
    static func photoFolderMoveFailed(_ operation: PhotoFolderMoveOperation, _ folderName: String?, _ error: String) -> String {
        let opStr: String
        switch operation {
        case .assign: opStr = String(localized: "photoFolderAssign", defaultValue: "移动到")
        case .remove: opStr = String(localized: "photoFolderRemove", defaultValue: "移出")
        }
        let folderStr: String
        if let folderName = folderName {
            folderStr = String(localized: "photoFolderNameSuffix", defaultValue: "到 %@")
                .replacingOccurrences(of: "%@", with: folderName)
        } else {
            folderStr = ""
        }
        return String.localizedStringWithFormat(String(localized: "photoFolderMoveFailed", defaultValue: "照片%@%@失败：%@"), opStr, folderStr, error)
    }
}
