import Foundation
import SwiftUI
import SwiftData
import os

extension GridViewModel {
    // V6.164 (C21 follow-up): executeExportCopy 失败 toast → core?.present(GalleryError.exportFailed(filename:)) 收口
    // V6.165 (C21 收尾): batchRename 2 catch 块 (action + undo) 采集 firstError, 最后 present(GalleryError.batchRenameFailed) 1 次
    //   GalleryError.batchRenameFailed case 存在 0 caller 状态修复 (V6.161 创建后 0 caller)
    //   行为: errors > 0 时 1 个 partial-fail count toast + 1 个 GalleryError toast, partial 可定位具体原因
    //   1 个站点: L265 (V6.67 硬编码 string "导出失败：...") 切到 i18n 真源 + present(_:) 入口




    /// 在 visiblePhotos ∩ selectedIDs 上执行 trash 操作
    /// V5.13: 注入 onError
    /// V6.29.1: 不显示 toast, 由 caller 自己决定 (e.g. batchDelete 走 undo toast, permanentDeleteSelected 走普通 toast)
    ///   返回操作的照片数 (caller 用来生成 toast message / undo description)
    @discardableResult
    func performOnSelectedTrash(
        _ operation: (RecycleBinService, [Photo]) -> Void
    ) -> Int {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty, let modelContext = core?.modelContext else { return 0 }
        // V6.161 (C21 错误处理统一): 改走 present(GalleryError.recycleBinFailed) 替代 enqueueToastHandler
        //   旧 V6.95.0: 走 Copy.recycleBinOperationFailed(error.localizedDescription) 拼文案
        //   新: present(_:) 收口 1 行, .transient severity → enqueueToast, 走 GalleryError.userMessage
        //   operation 字符串 (e.g. "recycle" / "restore") 走 technicalDetail, 便于 log 定位
        let service = RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] error in
                self?.core?.present(GalleryError.recycleBinFailed(operation: "recycle", underlying: error))
            }
        )
        operation(service, photos)
        let count = photos.count
        selection = .empty
        return count
    }

    /// 清空回收站
    func emptyTrash() {
        let trashed = allPhotos.filter { $0.isInTrash }
        guard !trashed.isEmpty, let modelContext = core?.modelContext else { return }
        // V6.161 (C21 错误处理统一): 改走 present(GalleryError.recycleBinFailed) 替代 inline 文案
        //   旧 V6.95.0: inline "清空回收站失败：\(error.localizedDescription)" 拼文案 (丢 i18n)
        //   新: present(_:) 走 GalleryError.recycleBinFailed → Copy.recycleBinOperationFailed (i18n)
        //   operation: "purgeAll" 让 technicalDetail 包含具体操作, 便于 log 定位
        RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] error in
                self?.core?.present(GalleryError.recycleBinFailed(operation: "purgeAll", underlying: error))
            }
        ).purgeAll(trashed)
        let count = trashed.count
        selection = .empty
        enqueueToastHandler("已清空回收站（\(count) 张）", .info, .normal, nil)
    }
}
