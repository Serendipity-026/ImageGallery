//
//  ContentViewModel+Recycle.swift
//  ImageGallery
//
//  V6.119.3: 抽 Recycle 业务 2 func 到独立 file
//    - immersiveDelete: ImmersivePhotoView 调, 走 RecycleBinService.recycle
//    - purgeExpiredTrashOnStartup: ContentView.task 调, 启动期清理过期 trash
//    跟 V6.119.1/2 (+Navigation/+Startup) 同范式 — 跨 file extension, 0 access control 调整
//    主 file 留 toggleSortDirection (L246-249) + 段间注释 (V6.95.1 immersive 业务历史)
//
//  关联字段 (主 file):
//    - settings.trashRetentionDays (UserSettings)
//    - undoManager.registerUndoOnly (ImageGalleryUndoManager)
//    - present(GalleryError.recycleBinFailed) (ContentViewModel+Error.swift)
//    - enqueueToast (ContentViewModel+Toast.swift)
//    - RecycleBinService / TrashRetentionDays
//

import Foundation
import SwiftUI
import SwiftData

extension ContentViewModel {
    // V6.95.1: 沉浸式视图内删除当前 photo
    //   跟 grid.deleteSinglePhoto 区别:
    //     - 走当前 immersive photo (currentIndex snapshot), 不是 grid selection
    //     - 不依赖 singleSelectedPhoto 状态 (immersive view 期间 grid selection 可能清空)
    //   行为: RecycleBinService.recycle (跟主流程一致) + 显示 toast + 同步 push undo
    //   删完不自动 dismiss (用户可能想继续翻看剩余照片), 改 currentIndex 由 ImmersivePhotoView 自己处理
    func immersiveDelete(photo: Photo) {
        // V6.95.1: 走 RecycleBinService.recycle — 返回 Void, saveWithLog 失败通过 service.onError 上抛
        //   之前误以为 recycle 返回 Bool (像 performOnSelectedTrash), 实际签名是 Void
        //   错误已通过 onError: { msg in showToast(msg, type: .error) } 走 toast 通道, 此处不需再 guard
        guard let modelContext else { return }
        // V6.161 (C21 错误处理统一): 走 present(GalleryError.recycleBinFailed) 替代 String(describing:) 反模式
        //   旧 V6.95.1 走 String(describing: err) 丢 Error type + recovery 决策 + severity 路由
        //   新 present(_:) 收口 1 行, 走 .transient severity → enqueueToast(type: .error, duration: .long)
        //   operation: "recycle" 让 technicalDetail 包含具体操作 (recycle / restore / purge 等)
        let service = RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] err in
                self?.present(GalleryError.recycleBinFailed(operation: "recycle", underlying: err))
            }
        )
        service.recycle(photo)
        let capturedPhoto = photo
        let undo: () -> Void = { [weak self] in
            guard let self else { return }
            guard let modelContext = self.modelContext else { return }
            RecycleBinService(storage: .shared, modelContext: modelContext).restore(capturedPhoto)
        }
        undoManager.registerUndoOnly(description: Copy.undoDeleteOne, undo: undo)
        // V6.95.1: 显式参数标签 — enqueueToast 4 个参数全部命名, 避免类型推断歧义
        //   .info / .normal 是不同 enum case 但都在 model namespace 下, 位置参数推断有时失败
        enqueueToast(
            Copy.movedToRecycleBin(1, retentionDays: settings.trashRetentionDays),
            type: .info,
            duration: .normal,
            undoAction: undo
        )
    }

    /// ─── 启动时清理过期回收站项（V3.6 NEW）───
    func purgeExpiredTrashOnStartup() {
        let days = TrashRetentionDays(rawValue: settings.trashRetentionDays) ?? .defaultValue
        guard let modelContext else { return }
        let service = RecycleBinService(storage: .shared, modelContext: modelContext)
        service.purgeExpired(retentionDays: days.rawValue)
    }
}
